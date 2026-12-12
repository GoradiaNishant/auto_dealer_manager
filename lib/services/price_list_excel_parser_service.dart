import 'package:excel/excel.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';

import '../models/price_list_item.dart';

class PriceListExcelScanException implements Exception {
  const PriceListExcelScanException(this.message);

  final String message;

  @override
  String toString() => message;
}

class PriceListScanOutcome {
  const PriceListScanOutcome({
    required this.items,
    required this.fileNames,
  });

  final List<PriceListItem> items;
  final List<String> fileNames;
}

class PriceListExcelParserService {
  Future<PriceListScanOutcome?> pickAndParsePriceListFiles() async {
    final files = await FilePicker.pickFiles(
      dialogTitle: 'Select Dealership Price List Excel File(s)',
      type: FileType.custom,
      allowedExtensions: const ['xlsx'],
    );

    if (files.isEmpty) {
      return null;
    }

    final allItems = <PriceListItem>[];
    final parsedFiles = <String>[];

    for (final picked in files) {
      final bytes = await picked.readAsBytes();
      if (bytes.isEmpty) continue;

      final items = await parseBytes(
        bytes,
        sourceFile: picked.name,
      );
      if (items.isNotEmpty) {
        allItems.addAll(items);
        parsedFiles.add(picked.name);
      }
    }

    if (allItems.isEmpty) {
      throw const PriceListExcelScanException(
        'No valid price list rows were found in the selected Excel file(s). '
        'Ensure columns include Model, Variant, Fuel Type, and Ex Showroom Price.',
      );
    }

    return PriceListScanOutcome(
      items: allItems,
      fileNames: parsedFiles,
    );
  }

  Future<List<PriceListItem>> parseBytes(
    Uint8List bytes, {
    required String sourceFile,
  }) async {
    final rawMaps = await compute(
      _decodePriceListExcelInIsolate,
      <String, dynamic>{
        'bytes': bytes,
        'sourceFile': sourceFile,
      },
    );
    return rawMaps.map(PriceListItem.fromMap).toList();
  }
}

List<Map<String, dynamic>> _decodePriceListExcelInIsolate(
  Map<String, dynamic> payload,
) {
  final bytes = payload['bytes'] as Uint8List;
  final sourceFile = (payload['sourceFile'] ?? '').toString();
  final nowIso = DateTime.now().toIso8601String();

  final workbook = Excel.decodeBytes(bytes);
  final results = <Map<String, dynamic>>[];

  for (final entry in workbook.tables.entries) {
    final rows = entry.value.rows;
    if (rows.isEmpty) continue;

    final headerInfo = _locateHeaderRow(rows);
    if (headerInfo == null) continue;

    final effectiveDate = _extractEffectiveDate(rows, headerInfo.rowIndex);

    var activeModel = '';
    var activeSubModel = '';
    var activeFuel = '';
    var activeTransmission = '';

    for (var r = headerInfo.rowIndex + 1; r < rows.length; r++) {
      final row = rows[r];
      final rawModel = _cellString(row, headerInfo.modelCol);
      final rawVariant = _cellString(row, headerInfo.variantCol);
      final rawFuel = _cellString(row, headerInfo.fuelCol);

      if (_isFooterRow(rawModel, rawVariant)) {
        break;
      }

      if (rawModel.isNotEmpty) {
        activeModel = _cleanModelName(rawModel);
        activeSubModel = '';
      }

      final exShowroom = _cellNumber(row, headerInfo.exShowroomCol);

      // Section divider rows (e.g. "MANUAL", "AUTOMATIC", "CNG", "i20 N Line")
      // have no Ex-Showroom price. Use them to update active transmission/fuel/sub-model.
      if (exShowroom <= 0) {
        final sectionUpper = rawVariant.toUpperCase();
        if (sectionUpper.contains('MANUAL')) {
          activeTransmission = 'MANUAL';
        } else if (sectionUpper.contains('AUTOMATIC')) {
          activeTransmission = 'AUTOMATIC';
        } else if (sectionUpper == 'CNG') {
          activeFuel = 'CNG';
        } else if (sectionUpper == 'I20 N LINE') {
          activeSubModel = 'i20 N Line';
        }
        continue;
      }

      if (rawVariant.isEmpty || activeModel.isEmpty) {
        continue;
      }

      // Handle spreadsheets where a sub-model was placed in the Fuel Type column
      // (e.g., NEW VENUE R39 puts "Venue N Line" inside Fuel Type for N6/N10 trims).
      var rowModel = activeSubModel.isNotEmpty ? activeSubModel : activeModel;
      if (rawFuel.isNotEmpty) {
        final fuelUpper = rawFuel.toUpperCase();
        if (fuelUpper.contains('N LINE') || fuelUpper.contains('VENUE N LINE')) {
          activeSubModel = _cleanWhitespace(rawFuel);
          rowModel = activeSubModel;
          activeFuel = 'PETROL';
        } else {
          activeFuel = _normalizeFuel(rawFuel);
        }
      }

      final rowFuel = _resolveRowFuel(
        model: rowModel,
        variant: rawVariant,
        activeFuel: activeFuel,
      );
      if (activeFuel.isEmpty && rowFuel.isNotEmpty) {
        activeFuel = rowFuel;
      }

      final rowTransmission = _resolveTransmission(
        variant: rawVariant,
        activeTransmission: activeTransmission,
      );

      final insurance = _cellNumber(row, headerInfo.insuranceCol);
      final rto = _cellNumber(row, headerInfo.rtoCol);
      final mTax = _cellNumber(row, headerInfo.mTaxCol);
      final basicKit = _cellNumber(row, headerInfo.basicKitCol);
      final sot = _cellNumber(row, headerInfo.sotCol);
      final ew = _cellNumber(row, headerInfo.ewCol);
      final fastag = _cellNumber(row, headerInfo.fastagCol);
      final tcsAmount = _cellNumber(row, headerInfo.tcsCol);
      final tcsPercentage = tcsAmount > 0 ? 1.0 : 0.0;
      final onRoadColVal = _cellNumber(row, headerInfo.onRoadCol);
      final onRoadPrice = onRoadColVal > 0
          ? onRoadColVal
          : (exShowroom +
              insurance +
              rto +
              mTax +
              basicKit +
              sot +
              ew +
              fastag +
              tcsAmount);

      results.add(
        PriceListItem(
          sourceFile: sourceFile,
          effectiveDate: effectiveDate,
          model: rowModel,
          variant: _cleanWhitespace(rawVariant),
          fuelType: rowFuel,
          transmission: rowTransmission,
          exShowroom: exShowroom,
          insurance: insurance,
          rto: rto,
          mTax: mTax,
          basicKit: basicKit,
          sot: sot,
          ew: ew,
          fastag: fastag,
          tcsAmount: tcsAmount,
          tcsPercentage: tcsPercentage,
          onRoadPrice: onRoadPrice,
          updatedAt: nowIso,
        ).toMap(),
      );
    }
  }

  return results;
}

class _PriceHeaderColumns {
  const _PriceHeaderColumns({
    required this.rowIndex,
    required this.modelCol,
    required this.variantCol,
    required this.fuelCol,
    required this.exShowroomCol,
    required this.insuranceCol,
    required this.rtoCol,
    required this.mTaxCol,
    required this.basicKitCol,
    required this.sotCol,
    required this.ewCol,
    required this.fastagCol,
    required this.tcsCol,
    required this.onRoadCol,
  });

  final int rowIndex;
  final int modelCol;
  final int variantCol;
  final int fuelCol;
  final int exShowroomCol;
  final int insuranceCol;
  final int rtoCol;
  final int mTaxCol;
  final int basicKitCol;
  final int sotCol;
  final int ewCol;
  final int fastagCol;
  final int tcsCol;
  final int onRoadCol;
}

_PriceHeaderColumns? _locateHeaderRow(List<List<Data?>> rows) {
  final limit = rows.length < 30 ? rows.length : 30;
  for (var r = 0; r < limit; r++) {
    final row = rows[r];
    var modelCol = -1;
    var variantCol = -1;
    var fuelCol = -1;
    var exShowroomCol = -1;
    var insuranceCol = -1;
    var rtoCol = -1;
    var mTaxCol = -1;
    var basicKitCol = -1;
    var sotCol = -1;
    var ewCol = -1;
    var fastagCol = -1;
    var tcsCol = -1;
    var onRoadCol = -1;

    for (var c = 0; c < row.length; c++) {
      final compact = _compactHeader(row[c]?.value?.toString() ?? '');
      if (compact.isEmpty) continue;

      if (modelCol == -1 && compact == 'model') {
        modelCol = c;
      } else if (variantCol == -1 && compact == 'variant') {
        variantCol = c;
      } else if (fuelCol == -1 && compact.contains('fueltype')) {
        fuelCol = c;
      } else if (exShowroomCol == -1 && compact.contains('exshowroom')) {
        exShowroomCol = c;
      } else if (insuranceCol == -1 && compact.contains('insurance')) {
        insuranceCol = c;
      } else if (rtoCol == -1 &&
          (compact.contains('rtotax') || compact == 'rto')) {
        rtoCol = c;
      } else if (mTaxCol == -1 &&
          (compact == 'mtax' ||
              compact == 'm.tax' ||
              compact.contains('m.tax'))) {
        mTaxCol = c;
      } else if (basicKitCol == -1 &&
          (compact.contains('basickit') || compact.contains('accessories'))) {
        basicKitCol = c;
      } else if (sotCol == -1 && compact == 'sot') {
        sotCol = c;
      } else if (ewCol == -1 &&
          (compact == 'ew' || compact.contains('extendedwarranty'))) {
        ewCol = c;
      } else if (fastagCol == -1 && compact.contains('fastag')) {
        fastagCol = c;
      } else if (tcsCol == -1 && compact.contains('tcs')) {
        tcsCol = c;
      } else if (onRoadCol == -1 && compact.contains('onroadprice')) {
        onRoadCol = c;
      }
    }

    if (variantCol != -1 && exShowroomCol != -1) {
      return _PriceHeaderColumns(
        rowIndex: r,
        modelCol: modelCol == -1 ? 0 : modelCol,
        variantCol: variantCol,
        fuelCol: fuelCol,
        exShowroomCol: exShowroomCol,
        insuranceCol: insuranceCol,
        rtoCol: rtoCol,
        mTaxCol: mTaxCol,
        basicKitCol: basicKitCol,
        sotCol: sotCol,
        ewCol: ewCol,
        fastagCol: fastagCol,
        tcsCol: tcsCol,
        onRoadCol: onRoadCol,
      );
    }
  }
  return null;
}

String _extractEffectiveDate(List<List<Data?>> rows, int headerRow) {
  for (var r = headerRow - 1; r >= 0; r--) {
    for (final cell in rows[r]) {
      final text = _cleanWhitespace(cell?.value?.toString() ?? '');
      if (text.toUpperCase().contains('W.E.F')) {
        return text;
      }
    }
  }
  return '';
}

String _compactHeader(String raw) {
  return raw.toLowerCase().replaceAll(RegExp(r'\s+'), '').trim();
}

String _cleanWhitespace(String raw) {
  return raw.replaceAll(RegExp(r'\s+'), ' ').trim();
}

String _cleanModelName(String raw) {
  var cleaned = _cleanWhitespace(raw);
  // Fix known typo in CRETA LOUNGE sheet ("Creta Launge Edition").
  cleaned = cleaned.replaceAll(
    RegExp(r'\bLaunge\b', caseSensitive: false),
    'Lounge',
  );
  return cleaned;
}

String _normalizeFuel(String raw) {
  final upper = _cleanWhitespace(raw).toUpperCase();
  if (upper == 'DIESE' || upper.contains('DIESEL')) return 'DIESEL';
  if (upper.contains('CNG')) return 'CNG';
  if (upper == 'EV' || upper.contains('ELECTRIC')) return 'EV';
  if (upper.contains('PETROL') || upper.contains('TURBO')) return upper;
  return upper;
}

String _resolveRowFuel({
  required String model,
  required String variant,
  required String activeFuel,
}) {
  final upperVariant = variant.toUpperCase();
  final upperModel = model.toUpperCase();
  if (upperVariant.contains('CNG')) return 'CNG';
  if (upperVariant.contains('CRDI')) return 'DIESEL';
  if (upperModel.contains('ELECTRIC') || upperModel.endsWith(' EV')) {
    return 'EV';
  }
  if (activeFuel.isNotEmpty) return activeFuel;
  return 'PETROL';
}

String _resolveTransmission({
  required String variant,
  required String activeTransmission,
}) {
  final upper = variant.toUpperCase();
  if (RegExp(r'\bDCT\b').hasMatch(upper)) return 'DCT';
  if (RegExp(r'\bIVT\b').hasMatch(upper)) return 'IVT';
  if (RegExp(r'\bAMT\b').hasMatch(upper)) return 'AMT';
  if (RegExp(r'\bAT\b').hasMatch(upper)) return 'AT';
  if (RegExp(r'\bMT\b').hasMatch(upper)) return 'MT';
  return activeTransmission;
}

bool _isFooterRow(String rawModel, String rawVariant) {
  final first = rawModel.toLowerCase();
  final second = rawVariant.toLowerCase();
  if (first.startsWith('colour') ||
      first.startsWith('color') ||
      first.startsWith('notes') ||
      first.startsWith('please mail')) {
    return true;
  }
  if (second.startsWith('colour') || second.startsWith('color')) {
    return true;
  }
  if (RegExp(r'^\d+$').hasMatch(rawModel) && rawVariant.length > 20) {
    return true;
  }
  return false;
}

String _cellString(List<Data?> row, int col) {
  if (col < 0 || col >= row.length) return '';
  final raw = row[col]?.value?.toString() ?? '';
  return _cleanWhitespace(raw);
}

double _cellNumber(List<Data?> row, int col) {
  if (col < 0 || col >= row.length) return 0;
  final cellValue = row[col]?.value;
  if (cellValue == null) return 0;
  if (cellValue is IntCellValue) return cellValue.value.toDouble();
  if (cellValue is DoubleCellValue) return cellValue.value;

  final text = cellValue.toString().replaceAll(',', '').trim();
  if (text.isEmpty || text == '-') return 0;
  return double.tryParse(text) ?? 0;
}
