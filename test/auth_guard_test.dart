import 'dart:async';

import 'package:auto_dealer_manager/bloc/auth/auth_bloc.dart';
import 'package:auto_dealer_manager/bloc/auth/auth_event.dart';
import 'package:auto_dealer_manager/bloc/stock/stock_bloc.dart';
import 'package:auto_dealer_manager/bloc/stock/stock_event.dart';
import 'package:auto_dealer_manager/bloc/stock/stock_state.dart';
import 'package:auto_dealer_manager/main.dart';
import 'package:auto_dealer_manager/models/car_quotation.dart';
import 'package:auto_dealer_manager/models/price_list_item.dart';
import 'package:auto_dealer_manager/models/stock_item.dart';
import 'package:auto_dealer_manager/repositories/price_list_repository.dart';
import 'package:auto_dealer_manager/repositories/quotation_repository.dart';
import 'package:auto_dealer_manager/repositories/stock_repository.dart';
import 'package:auto_dealer_manager/services/auth_service.dart';
import 'package:auto_dealer_manager/services/firebase_sync_service.dart';
import 'package:auto_dealer_manager/services/stock_excel_scanner_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeAuthService extends AuthService {
  _FakeAuthService({AuthUserInfo? initialUser})
      : _current = initialUser,
        super(available: true);

  AuthUserInfo? _current;
  final _controller = StreamController<AuthUserInfo?>.broadcast();
  bool nextSignInVerified = true;
  bool nextReloadVerified = true;
  int verificationEmailsSent = 0;

  @override
  bool get isAvailable => true;

  @override
  AuthUserInfo? get currentUser => _current;

  @override
  Stream<AuthUserInfo?> authStateChanges() => _controller.stream;

  @override
  Future<AuthUserInfo> signInWithEmailAndPassword({
    required String email,
    required String password,
  }) async {
    _current = AuthUserInfo(
      uid: 'uid-1',
      email: email.trim(),
      emailVerified: nextSignInVerified,
      isPasswordProvider: true,
    );
    _controller.add(_current);
    return _current!;
  }

  @override
  Future<AuthUserInfo?> reloadCurrentUser() async {
    if (_current == null) return null;
    _current = AuthUserInfo(
      uid: _current!.uid,
      email: _current!.email,
      emailVerified: nextReloadVerified,
      isPasswordProvider: _current!.isPasswordProvider,
    );
    _controller.add(_current);
    return _current;
  }

  @override
  Future<void> sendEmailVerification() async {
    verificationEmailsSent++;
  }

  @override
  Future<void> signOut() async {
    _current = null;
    _controller.add(null);
  }
}

class _InMemoryQuotationRepo extends QuotationRepository {
  @override
  Future<List<CarQuotation>> getAllQuotations() async => const [];

  @override
  Future<CarQuotation> saveQuotation(CarQuotation quotation) async =>
      quotation.copyWith(id: 1);

  @override
  Future<void> deleteQuotation(int id) async {}

  @override
  Future<List<QuotationExtraRow>> getSavedTableFormat() async => const [];

  @override
  Future<void> saveTableFormat(List<QuotationExtraRow> rows) async {}
}

class _InMemoryStockRepo extends StockRepository {
  @override
  bool get isFirebaseEnabled => false;

  @override
  Future<List<StockItem>> getAllStock() async => const [];

  @override
  Future<DateTime?> getLastUpdated() async => null;

  @override
  Future<String?> getSourceLabel() async => 'Excel scanned';
}

class _NoOpStockScannerService extends StockExcelScannerService {
  @override
  Future<StockScanOutcome?> pickAndScanStockFile() async => null;
}

class _SlowFailingFirebaseStockRepo extends StockRepository {
  List<StockItem> _items = const [];
  bool shouldSucceedOnNextPush = false;
  int pushCalls = 0;

  @override
  bool get isFirebaseEnabled => true;

  @override
  Future<List<StockItem>> getAllStock() async => _items;

  @override
  Future<DateTime?> getLastUpdated() async => null;

  @override
  Future<String?> getSourceLabel() async => 'Excel scanned';

  @override
  Future<void> saveStockLocally(
    List<StockItem> items,
    DateTime updatedAt, {
    String sourceLabel = 'Excel scanned',
  }) async {
    _items = List.of(items);
  }

  @override
  Future<bool> pushStockToFirebase(
    List<StockItem> items,
    DateTime updatedAt, {
    String sourceLabel = 'Excel scanned',
  }) async {
    pushCalls++;
    await Future<void>.delayed(const Duration(milliseconds: 20));
    if (shouldSucceedOnNextPush) {
      lastSyncedToCloud = true;
      lastSyncError = null;
      return true;
    }
    lastSyncedToCloud = false;
    lastSyncError =
        'Firebase sync timed out. Ensure Cloud Firestore database (default) is created.';
    return false;
  }

  @override
  Future<StockSyncResult> syncStockFromFirebase() async {
    return StockSyncResult(
      items: _items,
      lastUpdated: null,
      sourceLabel: 'Excel scanned',
      syncedFromCloud: false,
      syncError: lastSyncError,
    );
  }
}

class _FixedStockScanner extends StockExcelScannerService {
  @override
  Future<StockScanOutcome?> pickAndScanStockFile() async {
    return StockScanOutcome(
      items: [
        StockItem.normalized(
          serialNumber: '1',
          model: 'New Creta P',
          variant: 'Creta 1.5 SX',
          color: 'ATLAS WHITE',
          status: 'Stock',
          stockLocation: 'Panjrapole',
        ),
      ],
      sourceLabel: 'Excel scanned (stock.xlsx)',
      sheetCount: 1,
    );
  }
}

class _InMemoryPriceRepo extends PriceListRepository {
  @override
  bool get isFirebaseEnabled => false;

  @override
  Future<List<PriceListItem>> getAllPriceListItems() async => const [];

  @override
  Future<DateTime?> getLastUpdated() async => null;
}

void main() {
  group('Verified Email/Password Auth guard', () {
    test('FirebaseSyncService rejects writes when not a verified password user',
        () async {
      final unverifiedSync = FirebaseSyncService(
        enabled: true,
        canWriteValidator: () => false,
      );

      await expectLater(
        () => unverifiedSync.pushStock(
          items: const [],
          updatedAt: DateTime(2026),
          sourceLabel: 'Test',
        ),
        throwsA(isA<FirebaseAuthRequiredException>()),
      );
      await expectLater(
        () => unverifiedSync.clearStock(),
        throwsA(isA<FirebaseAuthRequiredException>()),
      );
      await expectLater(
        () => unverifiedSync.pushPriceListUpsert(
          newItems: const [
            PriceListItem(model: 'CRETA', variant: 'E', exShowroom: 1000000),
          ],
          totalCatalogCount: 1,
          updatedAt: DateTime(2026),
        ),
        throwsA(isA<FirebaseAuthRequiredException>()),
      );
      await expectLater(
        () => unverifiedSync.clearPriceList(),
        throwsA(isA<FirebaseAuthRequiredException>()),
      );
    });

    test('AuthBloc requires both password provider and verified email',
        () async {
      final fakeAuth = _FakeAuthService()..nextSignInVerified = false;
      final bloc = AuthBloc(authService: fakeAuth);
      bloc.add(const AuthInitRequested());
      await Future<void>.delayed(Duration.zero);
      expect(bloc.state.isAvailable, isTrue);
      expect(bloc.state.canWriteDatabase, isFalse);

      bloc.add(
        const AuthSignInRequested(
          email: 'dealer@example.com',
          password: 'secret',
        ),
      );
      await Future<void>.delayed(Duration.zero);
      expect(bloc.state.isSignedIn, isTrue);
      expect(bloc.state.isSignedInButUnverified, isTrue);
      expect(bloc.state.canWriteDatabase, isFalse);

      fakeAuth.nextReloadVerified = true;
      bloc.add(const AuthRefreshUserRequested());
      await Future<void>.delayed(Duration.zero);
      expect(bloc.state.canWriteDatabase, isTrue);

      await bloc.close();
    });
  });

  group('Stock UI Auth gating', () {
    testWidgets(
      'Prompts Email & Password Sign In when unauthenticated user taps Scan Excel and unlocks after verified sign-in',
      (WidgetTester tester) async {
        final fakeAuth = _FakeAuthService();

        await tester.pumpWidget(
          AutoDealerManagerApp(
            quotationRepository: _InMemoryQuotationRepo(),
            stockRepository: _InMemoryStockRepo(),
            priceListRepository: _InMemoryPriceRepo(),
            authService: fakeAuth,
            stockExcelScannerService: _NoOpStockScannerService(),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.text('Available Stock'));
        await tester.pumpAndSettle();

        // Tapping Scan Excel without auth opens the Admin Database Access dialog.
        await tester.tap(find.text('Scan Excel'));
        await tester.pumpAndSettle();

        expect(find.text('Admin Database Access'), findsOneWidget);
        expect(find.text('Sign In'), findsOneWidget);

        // First test unverified user sign-in stays locked and prompts verification.
        fakeAuth.nextSignInVerified = false;
        await tester.enterText(
          find.widgetWithText(TextField, 'Email *'),
          'admin@gallops.com',
        );
        await tester.enterText(
          find.widgetWithText(TextField, 'Password *'),
          'password123',
        );
        await tester.tap(find.widgetWithText(FilledButton, 'Sign In'));
        await tester.pumpAndSettle();

        expect(find.text('I Have Verified (Refresh)'), findsOneWidget);
        expect(find.text('Resend Verification Email'), findsOneWidget);

        // Now simulate user clicking email link and tapping refresh -> unlocks and closes dialog!
        fakeAuth.nextReloadVerified = true;
        await tester.tap(find.text('I Have Verified (Refresh)'));
        await tester.pumpAndSettle();

        expect(find.text('Admin Database Access'), findsNothing);
        expect(fakeAuth.currentUser?.isVerifiedPasswordUser, isTrue);
      },
    );
  });

  group('Non-blocking Excel upload with Firebase failure', () {
    test('StockBloc shows uploaded items immediately even when Firebase push fails',
        () async {
      final repo = _SlowFailingFirebaseStockRepo();
      final bloc = StockBloc(
        stockRepository: repo,
        excelScannerService: _FixedStockScanner(),
      );

      final emitted = <StockState>[];
      final sub = bloc.stream.listen(emitted.add);

      bloc.add(const UploadStockFileEvent());
      await expectLater(
        bloc.stream,
        emitsThrough(
          isA<StockLoaded>()
              .having((s) => s.totalUnits, 'totalUnits', 1)
              .having((s) => s.isSyncingToFirebase, 'isSyncingToFirebase', isFalse)
              .having((s) => s.isFirebaseSynced, 'isFirebaseSynced', isFalse)
              .having(
                (s) => s.firebaseSyncError,
                'firebaseSyncError',
                contains('Firebase sync timed out'),
              ),
        ),
      );

      final loadedStates = emitted.whereType<StockLoaded>().toList();
      expect(loadedStates.first.totalUnits, 1);
      expect(loadedStates.first.isSyncingToFirebase, isTrue);
      expect(loadedStates.first.isFirebaseSynced, isFalse);

      // Retrying push uploads local scanned items without wiping them.
      repo.shouldSucceedOnNextPush = true;
      bloc.add(const PushStockToFirebaseEvent());
      await expectLater(
        bloc.stream,
        emitsThrough(
          isA<StockLoaded>()
              .having((s) => s.totalUnits, 'totalUnits', 1)
              .having((s) => s.isSyncingToFirebase, 'isSyncingToFirebase', isFalse)
              .having((s) => s.isFirebaseSynced, 'isFirebaseSynced', isTrue)
              .having((s) => s.firebaseSyncError, 'firebaseSyncError', isNull),
        ),
      );
      expect(repo.pushCalls, 2);

      await sub.cancel();
      await bloc.close();
    });
  });
}
