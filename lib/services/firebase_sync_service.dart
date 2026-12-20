import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';

import '../models/price_list_item.dart';
import '../models/stock_item.dart';

class FirebaseAuthRequiredException implements Exception {
  const FirebaseAuthRequiredException(this.message);

  final String message;

  @override
  String toString() => message;
}

class RemoteStockPayload {
  const RemoteStockPayload({
    required this.items,
    required this.lastUpdated,
    required this.sourceLabel,
    required this.hasRemoteData,
  });

  final List<StockItem> items;
  final DateTime? lastUpdated;
  final String sourceLabel;
  final bool hasRemoteData;
}

class RemotePriceListPayload {
  const RemotePriceListPayload({
    required this.items,
    required this.lastUpdated,
    required this.hasRemoteData,
  });

  final List<PriceListItem> items;
  final DateTime? lastUpdated;
  final bool hasRemoteData;
}

/// Manages Cloud Firestore storage and live change notifications for both
/// Stock Inventory (`stock_chunks`) and Price Lists (`price_list_sheets`).
class FirebaseSyncService {
  FirebaseSyncService({
    FirebaseFirestore? firestore,
    FirebaseAuth? firebaseAuth,
    bool? enabled,
    this.canWriteValidator,
    this.requestTimeout = const Duration(seconds: 15),
    this.writeTimeout = const Duration(seconds: 30),
  })  : _customFirestore = firestore,
        _customAuth = firebaseAuth,
        _explicitEnabled = enabled;

  static const String metadataCollection = 'app_metadata';
  static const String stockMetaDoc = 'stock_meta';
  static const String priceListMetaDoc = 'price_list_meta';
  static const String stockChunksCollection = 'stock_chunks';
  static const String priceSheetsCollection = 'price_list_sheets';

  static const int stockChunkSize = 50;
  static const int priceSheetChunkSize = 100;
  static const int chunkBatchOps = 2;
  static const int maxBatchOps = 400;

  final FirebaseFirestore? _customFirestore;
  final FirebaseAuth? _customAuth;
  final bool? _explicitEnabled;
  final bool Function()? canWriteValidator;
  final Duration requestTimeout;
  final Duration writeTimeout;

  bool get isEnabled {
    if (_explicitEnabled != null) return _explicitEnabled;
    if (_customFirestore != null) return true;
    return Firebase.apps.isNotEmpty;
  }

  FirebaseFirestore get _db => _customFirestore ?? FirebaseFirestore.instance;

  bool get canWriteDatabase {
    if (canWriteValidator != null) return canWriteValidator!();
    if (_customFirestore != null && _customAuth == null) return true;
    final auth = _customAuth ?? FirebaseAuth.instance;
    final user = auth.currentUser;
    if (user == null || !user.emailVerified) return false;
    return user.providerData.any((p) => p.providerId == 'password');
  }

  Future<void> _ensureVerifiedWriteAccess() async {
    if (canWriteValidator != null) {
      if (!canWriteValidator!()) {
        throw const FirebaseAuthRequiredException(
          'Only a Firebase Email & Password verified user can modify the database.',
        );
      }
      return;
    }
    if (_customFirestore != null && _customAuth == null) return;
    final auth = _customAuth ?? FirebaseAuth.instance;
    final user = auth.currentUser;
    if (user == null) {
      throw const FirebaseAuthRequiredException(
        'Sign in with a verified Firebase Email & Password account first.',
      );
    }
    if (!user.emailVerified) {
      await user.reload().timeout(requestTimeout);
    }
    final refreshed = auth.currentUser;
    final isPassword = refreshed != null &&
        refreshed.providerData.any((p) => p.providerId == 'password');
    if (refreshed == null || !refreshed.emailVerified || !isPassword) {
      throw const FirebaseAuthRequiredException(
        'Only a Firebase Email & Password verified user can modify the database.',
      );
    }
    // Force-refresh ID token so Firestore receives email_verified: true.
    await refreshed.getIdToken(true).timeout(requestTimeout);
  }

  static String formatFirebaseError(Object error) {
    if (error is FirebaseAuthRequiredException) {
      return error.message;
    }
    if (error is TimeoutException) {
      return 'Firebase sync timed out. Ensure Cloud Firestore database '
          '(default) is created in Firebase Console for automanager-cd129 and check your connection.';
    }
    if (error is FirebaseException) {
      if (error.code == 'permission-denied') {
        return 'Firestore permission-denied: sign in with a verified email/password account and ensure firestore.rules are deployed to automanager-cd129.';
      }
      if (error.code == 'not-found') {
        return 'Cloud Firestore database (default) was not found in '
            'automanager-cd129. Create it in Firebase Console.';
      }
      if (error.code == 'unavailable') {
        return 'Firebase is currently offline or unreachable.';
      }
      return 'Firestore [${error.code}]: ${error.message ?? error.code}';
    }
    return error.toString();
  }

  Future<void> pushStock({
    required List<StockItem> items,
    required DateTime updatedAt,
    required String sourceLabel,
  }) async {
    if (!isEnabled) return;
    await _ensureVerifiedWriteAccess();

    final existingChunks = await _db
        .collection(stockChunksCollection)
        .get()
        .timeout(requestTimeout);
    final chunkDocs = <Map<String, dynamic>>[];

    for (var i = 0; i < items.length; i += stockChunkSize) {
      final end = (i + stockChunkSize < items.length)
          ? i + stockChunkSize
          : items.length;
      chunkDocs.add({
        'chunkIndex': chunkDocs.length,
        'items': items
            .sublist(i, end)
            .map((e) => e.toMap()..remove('id'))
            .toList(),
      });
    }

    final chunkWriteOps = <_BatchOp>[];
    final newIds = <String>{};
    for (var idx = 0; idx < chunkDocs.length; idx++) {
      final docId = 'chunk_${idx.toString().padLeft(4, '0')}';
      newIds.add(docId);
      chunkWriteOps.add(
        _BatchSet(
          _db.collection(stockChunksCollection).doc(docId),
          chunkDocs[idx],
        ),
      );
    }

    // Write stock chunks in small batches first so large workbooks never
    // exceed single-batch limits or stall before app_metadata is updated.
    await _commitChunkedBatch(chunkWriteOps, batchSize: chunkBatchOps);

    final safeSourceLabel = sourceLabel.length > 250
        ? sourceLabel.substring(0, 250)
        : sourceLabel;
    final finalizeOps = <_BatchOp>[
      for (final existing in existingChunks.docs)
        if (!newIds.contains(existing.id)) _BatchDelete(existing.reference),
      _BatchSet(
        _db.collection(metadataCollection).doc(stockMetaDoc),
        {
          'lastUpdatedIso': updatedAt.toIso8601String(),
          'sourceLabel': safeSourceLabel,
          'totalUnits': items.length,
          'chunkCount': chunkDocs.length,
        },
      ),
    ];

    await _commitChunkedBatch(finalizeOps);
  }

  Future<RemoteStockPayload> fetchStock() async {
    if (!isEnabled) {
      return const RemoteStockPayload(
        items: [],
        lastUpdated: null,
        sourceLabel: 'Excel scanned',
        hasRemoteData: false,
      );
    }

    final metaSnap = await _db
        .collection(metadataCollection)
        .doc(stockMetaDoc)
        .get()
        .timeout(requestTimeout);
    if (!metaSnap.exists) {
      return const RemoteStockPayload(
        items: [],
        lastUpdated: null,
        sourceLabel: 'Excel scanned',
        hasRemoteData: false,
      );
    }

    final metaData = metaSnap.data() ?? const <String, dynamic>{};
    final lastUpdated =
        DateTime.tryParse((metaData['lastUpdatedIso'] ?? '').toString());
    final sourceLabel =
        (metaData['sourceLabel'] ?? 'Firebase synced').toString();

    final chunksSnap = await _db
        .collection(stockChunksCollection)
        .orderBy('chunkIndex')
        .get()
        .timeout(requestTimeout);

    final items = <StockItem>[];
    for (final doc in chunksSnap.docs) {
      final rawItems = doc.data()['items'];
      if (rawItems is! List) continue;
      for (final entry in rawItems) {
        if (entry is Map) {
          items.add(StockItem.fromMap(Map<String, dynamic>.from(entry)));
        }
      }
    }

    return RemoteStockPayload(
      items: items,
      lastUpdated: lastUpdated,
      sourceLabel: sourceLabel,
      hasRemoteData: true,
    );
  }

  Future<void> clearStock() async {
    if (!isEnabled) return;
    await _ensureVerifiedWriteAccess();

    final existingChunks = await _db
        .collection(stockChunksCollection)
        .get()
        .timeout(requestTimeout);
    final ops = <_BatchOp>[
      for (final doc in existingChunks.docs) _BatchDelete(doc.reference),
      _BatchSet(
        _db.collection(metadataCollection).doc(stockMetaDoc),
        {
          'lastUpdatedIso': DateTime.now().toIso8601String(),
          'sourceLabel': 'Cleared',
          'totalUnits': 0,
          'chunkCount': 0,
        },
      ),
    ];

    await _commitChunkedBatch(ops);
  }

  Stream<String?> watchStockRevision() {
    if (!isEnabled) return const Stream.empty();
    return _db
        .collection(metadataCollection)
        .doc(stockMetaDoc)
        .snapshots()
        .map((snap) {
      if (!snap.exists) return null;
      final data = snap.data();
      if (data == null) return null;
      return '${data['lastUpdatedIso'] ?? ''}_${data['totalUnits'] ?? 0}';
    }).distinct();
  }

  Future<void> pushPriceListUpsert({
    required List<PriceListItem> newItems,
    required int totalCatalogCount,
    required DateTime updatedAt,
  }) async {
    if (!isEnabled || newItems.isEmpty) return;
    await _ensureVerifiedWriteAccess();

    final grouped = <String, List<PriceListItem>>{};
    final incomingModels = <String>{};
    final incomingFiles = <String>{};

    for (final item in newItems) {
      final fileKey = item.sourceFile.trim().isNotEmpty
          ? item.sourceFile.trim()
          : item.model.trim();
      grouped.putIfAbsent(fileKey, () => []).add(item);
      if (item.sourceFile.trim().isNotEmpty) {
        incomingFiles.add(item.sourceFile.trim());
      }
      if (item.model.trim().isNotEmpty) {
        incomingModels.add(item.model.trim().toLowerCase());
      }
    }

    final existingSnap = await _db
        .collection(priceSheetsCollection)
        .get()
        .timeout(requestTimeout);

    final sheetWriteOps = <_BatchOp>[];
    final newDocIds = <String>{};

    for (final entry in grouped.entries) {
      final sheetItems = entry.value;
      final baseId = _sanitizeDocId(entry.key);
      final sheetModels = sheetItems
          .map((e) => e.model.trim().toLowerCase())
          .where((m) => m.isNotEmpty)
          .toSet()
          .toList();

      for (var i = 0; i < sheetItems.length; i += priceSheetChunkSize) {
        final end = (i + priceSheetChunkSize < sheetItems.length)
            ? i + priceSheetChunkSize
            : sheetItems.length;
        final partIdx = i ~/ priceSheetChunkSize;
        final docId = partIdx == 0 ? baseId : '${baseId}_part$partIdx';
        newDocIds.add(docId);
        sheetWriteOps.add(
          _BatchSet(
            _db.collection(priceSheetsCollection).doc(docId),
            {
              'docId': docId,
              'sourceFile': sheetItems.first.sourceFile,
              'primaryModel': sheetItems.first.model,
              'models': sheetModels,
              'effectiveDate': sheetItems.first.effectiveDate,
              'updatedAtIso': updatedAt.toIso8601String(),
              'items': sheetItems
                  .sublist(i, end)
                  .map((e) => e.copyWith(clearId: true).toMap())
                  .toList(),
            },
          ),
        );
      }
    }

    await _commitChunkedBatch(sheetWriteOps, batchSize: chunkBatchOps);

    // Remove older sheets that came from the same sourceFile or model names
    // without colliding with any newly written document ID.
    final deleteOps = <_BatchOp>[];
    final deletedIds = <String>{};
    for (final doc in existingSnap.docs) {
      if (newDocIds.contains(doc.id)) continue;
      final data = doc.data();
      final docFile = (data['sourceFile'] ?? '').toString().trim();
      final docModelsRaw = data['models'];
      final docModels = docModelsRaw is List
          ? docModelsRaw.map((e) => e.toString().toLowerCase()).toSet()
          : <String>{};
      final overlapsFile =
          docFile.isNotEmpty && incomingFiles.contains(docFile);
      final overlapsModel = docModels.intersection(incomingModels).isNotEmpty;
      if (overlapsFile || overlapsModel) {
        deletedIds.add(doc.id);
        deleteOps.add(_BatchDelete(doc.reference));
      }
    }

    final remainingIds = existingSnap.docs.map((d) => d.id).toSet()
      ..removeAll(deletedIds)
      ..addAll(newDocIds);

    final finalizeOps = <_BatchOp>[
      ...deleteOps,
      _BatchSet(
        _db.collection(metadataCollection).doc(priceListMetaDoc),
        {
          'lastUpdatedIso': updatedAt.toIso8601String(),
          'totalVariants': totalCatalogCount,
          'sheetCount': remainingIds.length,
        },
      ),
    ];

    await _commitChunkedBatch(finalizeOps);
  }

  Future<RemotePriceListPayload> fetchPriceList() async {
    if (!isEnabled) {
      return const RemotePriceListPayload(
        items: [],
        lastUpdated: null,
        hasRemoteData: false,
      );
    }

    final metaSnap = await _db
        .collection(metadataCollection)
        .doc(priceListMetaDoc)
        .get()
        .timeout(requestTimeout);
    if (!metaSnap.exists) {
      return const RemotePriceListPayload(
        items: [],
        lastUpdated: null,
        hasRemoteData: false,
      );
    }

    final metaData = metaSnap.data() ?? const <String, dynamic>{};
    final lastUpdated =
        DateTime.tryParse((metaData['lastUpdatedIso'] ?? '').toString());

    final sheetsSnap = await _db
        .collection(priceSheetsCollection)
        .get()
        .timeout(requestTimeout);
    final items = <PriceListItem>[];
    for (final doc in sheetsSnap.docs) {
      final rawItems = doc.data()['items'];
      if (rawItems is! List) continue;
      for (final entry in rawItems) {
        if (entry is Map) {
          items.add(PriceListItem.fromMap(Map<String, dynamic>.from(entry)));
        }
      }
    }

    items.sort((a, b) => a.model.toLowerCase().compareTo(b.model.toLowerCase()));

    return RemotePriceListPayload(
      items: items,
      lastUpdated: lastUpdated,
      hasRemoteData: true,
    );
  }

  Future<void> clearPriceList() async {
    if (!isEnabled) return;
    await _ensureVerifiedWriteAccess();

    final sheetsSnap = await _db
        .collection(priceSheetsCollection)
        .get()
        .timeout(requestTimeout);
    final ops = <_BatchOp>[
      for (final doc in sheetsSnap.docs) _BatchDelete(doc.reference),
      _BatchSet(
        _db.collection(metadataCollection).doc(priceListMetaDoc),
        {
          'lastUpdatedIso': DateTime.now().toIso8601String(),
          'totalVariants': 0,
          'sheetCount': 0,
        },
      ),
    ];

    await _commitChunkedBatch(ops);
  }

  Stream<String?> watchPriceListRevision() {
    if (!isEnabled) return const Stream.empty();
    return _db
        .collection(metadataCollection)
        .doc(priceListMetaDoc)
        .snapshots()
        .map((snap) {
      if (!snap.exists) return null;
      final data = snap.data();
      if (data == null) return null;
      return '${data['lastUpdatedIso'] ?? ''}_${data['totalVariants'] ?? 0}';
    }).distinct();
  }

  Future<void> _commitChunkedBatch(
    List<_BatchOp> ops, {
    int batchSize = maxBatchOps,
  }) async {
    for (var i = 0; i < ops.length; i += batchSize) {
      final end = (i + batchSize < ops.length) ? i + batchSize : ops.length;
      final batch = _db.batch();
      for (final op in ops.sublist(i, end)) {
        switch (op) {
          case _BatchSet():
            batch.set(op.ref, op.data);
          case _BatchDelete():
            batch.delete(op.ref);
        }
      }
      await batch.commit().timeout(writeTimeout);
    }
  }

  static String _sanitizeDocId(String raw) {
    final cleaned = raw
        .trim()
        .replaceAll(RegExp(r'[^a-zA-Z0-9]+'), '_')
        .replaceAll(RegExp(r'^_+|_+$'), '');
    if (cleaned.isEmpty) return 'price_sheet';
    return cleaned.length > 200 ? cleaned.substring(0, 200) : cleaned;
  }
}

sealed class _BatchOp {
  const _BatchOp();
}

class _BatchSet extends _BatchOp {
  const _BatchSet(this.ref, this.data);

  final DocumentReference<Map<String, dynamic>> ref;
  final Map<String, dynamic> data;
}

class _BatchDelete extends _BatchOp {
  const _BatchDelete(this.ref);

  final DocumentReference<Map<String, dynamic>> ref;
}
