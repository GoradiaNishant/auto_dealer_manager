import 'package:excel/excel.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:intl/intl.dart';

import '../models/stock_item.dart';
import 'stock_pdf_parser_service.dart';

class StockExcelScanException implements Exception {
  const StockExcelScanException(this.message);

  final String message;

  @override
  String toString() => message;
}

class StockScanOutcome {
  const StockScanOutcome({
    required this.items,
    required this.sourceLabel,
    required this.sheetCount,
  });

  final List<StockItem> items;
  final String sourceLabel;
  final int sheetCount;
}

enum _ExcelStockField {
  serialNumber,
  model,
  variant,
  color,
  custName,
  scName,
  tlName,
  customerLocation,
  stockMatchDate,
  stockMatchAgeing,
  status,
  stockAgeing,
  stockLocation,
  newTrim,
}

final StockExcelScannerService _isolateScanner = StockExcelScannerService();

List<StockItem> _scanExcelBytesInIsolate(Uint8List bytes) {
  return _isolateScanner.scanExcelBytes(bytes);
}

class StockExcelScannerService {
  StockExcelScannerService({StockPdfParserService? pdfParserService})
      : _pdfParserService = pdfParserService ?? StockPdfParserService();

  final StockPdfParserService _pdfParserService;

  static final DateFormat _dateFormatter = DateFormat('dd-MM-yyyy');

  static final Map<_ExcelStockField, List<String>> _headerAliases = {
    _ExcelStockField.serialNumber: [
      'slno',
      'sl.no.',
      'sl.no',
      'sl no',
      'srno',
      'sr.no.',
      'sr.no',
      'sr no',
      'sno',
      'serialnumber',
      'serialno',
      'serial',
    ],
    _ExcelStockField.model: ['model', 'modelname', 'carmodel', 'vehmodel'],
    _ExcelStockField.variant: ['variant', 'variantname', 'grade'],
    _ExcelStockField.color: [
      'colour',
      'color',
      'colourname',
      'colorname',
      'extcolor',
      'extcolour',
    ],
    _ExcelStockField.custName: [
      'custname',
      'cust name',
      'customername',
      'customer name',
      'customer',
    ],
    _ExcelStockField.scName: [
      'scname',
      'sc name',
      'salesconsultant',
      'dsename',
    ],
    _ExcelStockField.tlName: ['tlname', 'tl name', 'teamleader'],
    _ExcelStockField.customerLocation: [
      'customerlocation',
      'customer location',
      'custlocation',
      'branchlocation',
    ],
    _ExcelStockField.stockMatchDate: [
      'stockmatchdate',
      'stock match date',
      'matchdate',
      'allotmentdate',
    ],
    _ExcelStockField.stockMatchAgeing: [
      'stockmatchageing',
      'stock match ageing',
      'matchageing',
      'matchage',
    ],
    _ExcelStockField.status: ['status', 'stockstatus', 'vehstatus'],
    _ExcelStockField.stockAgeing: [
      'stockageing',
      'stock ageing',
      'ageing',
    ],
    _ExcelStockField.stockLocation: [
      'stocklocation',
      'stock location',
      'yardlocation',
      'stockyard',
    ],
    _ExcelStockField.newTrim: [
      'newtrim',
      'new trim',
      'locationnewtrim',
      'location new trim',
    ],
  };

  /// Opens the native file picker for Excel workbooks (`.xlsx` / `.xlsm`) or `.pdf`.
  /// Returns `null` if cancelled.
  Future<StockScanOutcome?> pickAndScanStockFile() async {
    final picked = await FilePicker.pickFile(
      type: FileType.custom,
      allowedExtensions: const ['xlsx', 'xlsm', 'xls', 'pdf'],
    );

    if (picked == null) {
      return null;
    }

    final ext = (picked.extension ?? '').toLowerCase();
    if (ext == 'xls') {
      throw const StockExcelScanException(
        'Legacy .xls binary Excel format is not supported. Please save the workbook as .xlsx in Excel and try again.',
      );
    }

    final bytes = await picked.readAsBytes();
    if (bytes.isEmpty) {
      throw const StockExcelScanException(
        'Selected file is empty or could not be read.',
      );
    }

    if (ext == 'pdf') {
      final items = await _pdfParserService.parseStockPdfBytesAsync(bytes);
      return StockScanOutcome(
        items: items,
        sourceLabel: 'PDF scanned (${picked.name})',
        sheetCount: 1,
      );
    }

    final items = await scanExcelBytesAsync(bytes);
    final sheets = items.map((e) => e.sheetName).where((s) => s.isNotEmpty).toSet();
    return StockScanOutcome(
      items: items,
      sourceLabel: 'Excel scanned (${picked.name})',
      sheetCount: sheets.isEmpty ? 1 : sheets.length,
    );
  }

  /// Decodes and scans an Excel `.xlsx` workbook on a background isolate
  /// so large multi-sheet files never trigger an Android ANR.
  Future<List<StockItem>> scanExcelBytesAsync(Uint8List bytes) {
    return compute(_scanExcelBytesInIsolate, bytes);
  }

  List<StockItem> scanExcelBytes(Uint8List bytes) {
    if (bytes.isEmpty) {
      throw const StockExcelScanException('The selected Excel file is empty.');
    }

    final Excel workbook;
    try {
      workbook = Excel.decodeBytes(bytes);
    } catch (error) {
      final lower = error.toString().toLowerCase();
      if (lower.contains('password') || lower.contains('encrypt')) {
        throw const StockExcelScanException(
          'This Excel file appears to be password-protected. Please remove the password and try again.',
        );
      }
      throw StockExcelScanException(
        'Unable to read the Excel workbook ($error). Verify it is a valid .xlsx file.',
      );
    }

    if (workbook.tables.isEmpty) {
      throw const StockExcelScanException(
        'The Excel workbook contains no sheets.',
      );
    }

    final allItems = <StockItem>[];
    var detectedSheetHeaders = 0;

    for (final entry in workbook.tables.entries) {
      final sheetName = entry.key;
      final sheet = entry.value;
      final rows = sheet.rows;
      if (rows.isEmpty) continue;

      final headerInfo = _detectHeaderRow(rows);
      if (headerInfo == null) {
        continue;
      }
      detectedSheetHeaders++;

      final cols = headerInfo.columnMap;
      for (var r = headerInfo.lastHeaderRowIndex + 1; r < rows.length; r++) {
        final row = rows[r];
        if (_isCompletelyEmptyRow(row)) continue;

        // Index cells explicitly by their true Excel columnIndex so sparse or
        // uneven rows can never shift values into the wrong column.
        final rowByCol = <int, Data>{};
        for (var i = 0; i < row.length; i++) {
          final cellObj = row[i];
          if (cellObj != null) {
            rowByCol[cellObj.columnIndex] = cellObj;
          }
        }

        String cell(_ExcelStockField field) {
          final colIdx = cols[field];
          if (colIdx == null) return '';
          return _cellToString(rowByCol[colIdx]?.value);
        }

        final model = StockItem.normalizeWhitespace(cell(_ExcelStockField.model));
        final variant =
            StockItem.normalizeWhitespace(cell(_ExcelStockField.variant));
        final color = StockItem.normalizeWhitespace(cell(_ExcelStockField.color));
        final status =
            StockItem.normalizeWhitespace(cell(_ExcelStockField.status));

        if (model.isEmpty || _isHeaderOrTotalRow(model, variant, color, status)) {
          continue;
        }

        final custName = cell(_ExcelStockField.custName);
        final customerLocation = cell(_ExcelStockField.customerLocation);
        final stockLocation = cell(_ExcelStockField.stockLocation);
        final stockAgeing = cell(_ExcelStockField.stockAgeing);
        final newTrim = cell(_ExcelStockField.newTrim);

        final hasContent = variant.isNotEmpty ||
            color.isNotEmpty ||
            status.isNotEmpty ||
            custName.isNotEmpty ||
            customerLocation.isNotEmpty ||
            stockLocation.isNotEmpty ||
            stockAgeing.isNotEmpty ||
            newTrim.isNotEmpty;
        if (!hasContent) continue;

        allItems.add(
          StockItem.normalized(
            serialNumber: cell(_ExcelStockField.serialNumber),
            model: model,
            variant: variant,
            color: color,
            custName: custName,
            scName: cell(_ExcelStockField.scName),
            tlName: cell(_ExcelStockField.tlName),
            customerLocation: customerLocation,
            stockMatchDate: cell(_ExcelStockField.stockMatchDate),
            stockMatchAgeing: cell(_ExcelStockField.stockMatchAgeing),
            status: status,
            stockAgeing: stockAgeing,
            stockLocation: stockLocation,
            newTrim: newTrim,
            sheetName: sheetName,
          ),
        );
      }
    }

    if (detectedSheetHeaders == 0) {
      throw const StockExcelScanException(
        'Could not find stock table headers (MODEL, VARIANT, COLOUR, STATUS) in any Excel sheet.',
      );
    }

    if (allItems.isEmpty) {
      throw const StockExcelScanException(
        'Headers were detected, but no stock records were found in the Excel sheets.',
      );
    }

    return allItems;
  }

  _ExcelHeaderMatch? _detectHeaderRow(List<List<Data?>> rows) {
    final limit = rows.length < 30 ? rows.length : 30;
    _ExcelHeaderMatch? best;

    for (var r = 0; r < limit; r++) {
      final row = rows[r];
      if (_isCompletelyEmptyRow(row)) continue;

      final singleMatch = _matchHeaderColumnsFromRows([row], lastRowIndex: r);
      if (singleMatch != null) {
        if (best == null ||
            singleMatch.columnMap.length > best.columnMap.length) {
          best = singleMatch;
        }
      }

      // Also check a 2-row merged/split header (e.g., row r + row r+1).
      if (r + 1 < limit && !_isCompletelyEmptyRow(rows[r + 1])) {
        final twoRowMatch = _matchHeaderColumnsFromRows(
          [row, rows[r + 1]],
          lastRowIndex: r + 1,
        );
        if (twoRowMatch != null &&
            (best == null ||
                twoRowMatch.columnMap.length > best.columnMap.length)) {
          best = twoRowMatch;
        }
      }

      if (best != null && best.columnMap.length >= 14) {
        break;
      }
    }

    return best;
  }

  _ExcelHeaderMatch? _matchHeaderColumnsFromRows(
    List<List<Data?>> headerRows, {
    required int lastRowIndex,
  }) {
    final columnTexts = <int, List<String>>{};
    for (final row in headerRows) {
      for (var i = 0; i < row.length; i++) {
        final cellObj = row[i];
        if (cellObj == null) continue;
        final text = _cellToString(cellObj.value);
        if (text.isNotEmpty) {
          columnTexts.putIfAbsent(cellObj.columnIndex, () => []).add(text);
        }
      }
    }

    if (columnTexts.isEmpty) return null;

    final sortedCols = columnTexts.keys.toList()..sort();
    final matched = <_ExcelStockField, int>{};
    final locationCols = <int>[];

    // Pass 1: Match all unambiguous header columns first.
    for (final colIdx in sortedCols) {
      final combined = columnTexts[colIdx]!.join(' ');
      final normalizedSpace = combined
          .toLowerCase()
          .replaceAll(RegExp(r'\s+'), ' ')
          .trim();
      final compact = normalizedSpace.replaceAll(RegExp(r'[^a-z0-9]'), '');
      if (compact.isEmpty) continue;

      if (normalizedSpace == 'location' || compact == 'location') {
        locationCols.add(colIdx);
        continue;
      }

      final field = _matchExactAlias(normalizedSpace, compact);
      if (field != null && !matched.containsKey(field)) {
        matched[field] = colIdx;
      }
    }

    // Pass 2: Assign "Location" columns strictly by position so Customer
    // Location (before STATUS) and Stock Location (after STATUS) never mix.
    final statusBoundaryCol =
        matched[_ExcelStockField.status] ?? matched[_ExcelStockField.stockAgeing];
    for (final locCol in locationCols) {
      if (statusBoundaryCol != null && locCol > statusBoundaryCol) {
        matched.putIfAbsent(_ExcelStockField.stockLocation, () => locCol);
      } else if (!matched.containsKey(_ExcelStockField.customerLocation)) {
        matched[_ExcelStockField.customerLocation] = locCol;
      } else {
        matched.putIfAbsent(_ExcelStockField.stockLocation, () => locCol);
      }
    }

    final hasCoreColumns = matched.containsKey(_ExcelStockField.model) &&
        (matched.containsKey(_ExcelStockField.variant) ||
            matched.containsKey(_ExcelStockField.color) ||
            matched.containsKey(_ExcelStockField.status));

    if (!hasCoreColumns || matched.length < 3) {
      return null;
    }

    return _ExcelHeaderMatch(
      headerRowIndex: lastRowIndex,
      lastHeaderRowIndex: lastRowIndex,
      columnMap: matched,
    );
  }

  _ExcelStockField? _matchExactAlias(String normalizedSpace, String compact) {
    for (final entry in _headerAliases.entries) {
      for (final alias in entry.value) {
        final compactAlias = alias.replaceAll(RegExp(r'[^a-z0-9]'), '');
        if (normalizedSpace == alias || compact == compactAlias) {
          return entry.key;
        }
      }
    }
    return null;
  }

  bool _isCompletelyEmptyRow(List<Data?> row) {
    for (final cell in row) {
      if (cell == null) continue;
      if (_cellToString(cell.value).isNotEmpty) {
        return false;
      }
    }
    return true;
  }

  bool _isHeaderOrTotalRow(
    String model,
    String variant,
    String color,
    String status,
  ) {
    final lowerModel = model.toLowerCase();
    if (lowerModel == 'model' &&
        (variant.toLowerCase() == 'variant' ||
            color.toLowerCase() == 'colour' ||
            color.toLowerCase() == 'color' ||
            status.toLowerCase() == 'status')) {
      return true;
    }

    const totalKeywords = {
      'total',
      'grand total',
      'sub total',
      'subtotal',
    };
    if ((totalKeywords.contains(lowerModel) ||
            lowerModel.startsWith('total ') ||
            lowerModel.startsWith('grand total')) &&
        variant.isEmpty &&
        color.isEmpty) {
      return true;
    }

    return false;
  }

  String _cellToString(CellValue? value) {
    if (value == null) return '';
    return switch (value) {
      TextCellValue() => value.value.toString().trim(),
      IntCellValue() => value.value.toString(),
      DoubleCellValue() => value.value == value.value.roundToDouble()
          ? value.value.toInt().toString()
          : value.value.toString(),
      BoolCellValue() => value.value.toString(),
      DateCellValue() => _dateFormatter.format(value.asDateTimeLocal()),
      DateTimeCellValue() => _dateFormatter.format(value.asDateTimeLocal()),
      TimeCellValue() => value.toString(),
      FormulaCellValue() => value.formula.trim(),
    };
  }
}

class _ExcelHeaderMatch {
  const _ExcelHeaderMatch({
    required this.headerRowIndex,
    required this.lastHeaderRowIndex,
    required this.columnMap,
  });

  final int headerRowIndex;
  final int lastHeaderRowIndex;
  final Map<_ExcelStockField, int> columnMap;
}
