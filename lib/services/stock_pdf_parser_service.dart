import 'dart:ui';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:syncfusion_flutter_pdf/pdf.dart';

import '../models/stock_item.dart';

class StockPdfParseException implements Exception {
  const StockPdfParseException(this.message);

  final String message;

  @override
  String toString() => message;
}

enum StockColumn {
  srNo,
  model,
  variant,
  color,
  custName,
  scName,
  tlName,
  location,
  stockMatchDate,
  stockMatchAgeing,
  status,
  stockAgeing,
  yardLocation,
  newTrim,
}

@visibleForTesting
class PdfTextFragment {
  const PdfTextFragment({
    required this.text,
    required this.bounds,
  });

  final String text;
  final Rect bounds;
}

class _ColumnRange {
  const _ColumnRange({
    required this.column,
    required this.minX,
    required this.maxX,
  });

  final StockColumn column;
  final double minX;
  final double maxX;
}

StockPdfParserService _isolateParser = StockPdfParserService();

List<StockItem> _parseStockPdfBytesInIsolate(Uint8List bytes) {
  return _isolateParser.parseStockPdfBytes(bytes);
}

class StockPdfParserService {
  static const double yProximityThreshold = 4.0;

  static final Map<StockColumn, List<String>> _headerAliases = {
    StockColumn.srNo: [
      'srno',
      'sr.no.',
      'sr.no',
      'sr no',
      'sno',
      'slno',
      'sl.no.',
      'sl.no',
      'sl no',
      'sr#',
      'sr',
    ],
    StockColumn.model: ['model', 'modelname', 'carmodel', 'vehmodel'],
    StockColumn.variant: [
      'variant',
      'variantname',
      'grade',
    ],
    StockColumn.color: [
      'colour',
      'color',
      'colourname',
      'colorname',
      'extcolor',
      'extcolour',
      'exteriorcolor',
      'exteriorcolour',
    ],
    StockColumn.custName: [
      'custname',
      'cust name',
      'customername',
      'customer name',
      'customer',
      'partyname',
    ],
    StockColumn.scName: [
      'scname',
      'sc name',
      'salesconsultant',
      'dsename',
      'executivename',
    ],
    StockColumn.tlName: ['tlname', 'tl name', 'teamleader'],
    StockColumn.location: [
      'location',
      'stocklocation',
      'yard',
      'yardlocation',
    ],
    StockColumn.stockMatchDate: [
      'stockmatchdate',
      'stock match date',
      'matchdate',
      'allotmentdate',
    ],
    StockColumn.stockMatchAgeing: [
      'stockmatchageing',
      'stock match ageing',
      'matchageing',
      'matchage',
    ],
    StockColumn.status: [
      'status',
      'stockstatus',
      'vehstatus',
      'allotmentstatus',
    ],
    StockColumn.stockAgeing: [
      'stockageing',
      'stock ageing',
      'ageing',
      'age',
      'days',
    ],
    StockColumn.yardLocation: [
      'yardlocation',
      'stockyard',
      'stocklocation',
    ],
    StockColumn.newTrim: [
      'newtrim',
      'new trim',
    ],
  };

  /// Opens the native file picker restricted to `.pdf` and returns the parsed [StockItem]s.
  /// Returns `null` if the user cancels file selection.
  Future<List<StockItem>?> pickAndParseStockPdf() async {
    final picked = await FilePicker.pickFile(
      type: FileType.custom,
      allowedExtensions: const ['pdf'],
    );

    if (picked == null) {
      return null;
    }

    final bytes = await picked.readAsBytes();

    if (bytes.isEmpty) {
      throw const StockPdfParseException(
        'Selected PDF file is empty or could not be read.',
      );
    }

    return parseStockPdfBytesAsync(bytes);
  }

  /// Parses PDF bytes on a background isolate so large multi-page PDFs never
  /// block the UI thread or trigger an Android ANR.
  Future<List<StockItem>> parseStockPdfBytesAsync(Uint8List bytes) {
    return compute(_parseStockPdfBytesInIsolate, bytes);
  }

  /// Extracts stock rows from raw PDF bytes using `syncfusion_flutter_pdf`
  /// coordinate-based line & word extraction.
  List<StockItem> parseStockPdfBytes(Uint8List bytes) {
    if (bytes.isEmpty) {
      throw const StockPdfParseException('The selected PDF file is empty.');
    }

    PdfDocument? document;
    try {
      document = PdfDocument(inputBytes: bytes);
    } catch (error) {
      final lower = error.toString().toLowerCase();
      if (lower.contains('password') || lower.contains('encrypt')) {
        throw const StockPdfParseException(
          'This PDF is password-protected. Please remove the password and try again.',
        );
      }
      throw StockPdfParseException(
        'Unable to open the PDF ($error). The file may be malformed or corrupted.',
      );
    }

    try {
      final pageCount = document.pages.count;
      if (pageCount == 0) {
        throw const StockPdfParseException('The selected PDF has no pages.');
      }

      final extractor = PdfTextExtractor(document);
      final pagesFragments = <List<PdfTextFragment>>[];
      var totalFragments = 0;

      for (var pageIndex = 0; pageIndex < pageCount; pageIndex++) {
        final lines = extractor.extractTextLines(
          startPageIndex: pageIndex,
          endPageIndex: pageIndex,
        );
        final pageFragments = <PdfTextFragment>[];
        for (final line in lines) {
          if (line.wordCollection.isNotEmpty) {
            for (final word in line.wordCollection) {
              if (word.text.trim().isNotEmpty) {
                pageFragments.add(
                  PdfTextFragment(text: word.text, bounds: word.bounds),
                );
              }
            }
          } else if (line.text.trim().isNotEmpty) {
            pageFragments.add(
              PdfTextFragment(text: line.text, bounds: line.bounds),
            );
          }
        }
        totalFragments += pageFragments.length;
        pagesFragments.add(pageFragments);
      }

      if (totalFragments == 0) {
        throw const StockPdfParseException(
          'No selectable text was found in this PDF. It appears to be a scanned or image-only PDF.',
        );
      }

      final parseOutcome = _parsePagesFragmentsDetailed(pagesFragments);
      if (parseOutcome.items.isEmpty) {
        if (!parseOutcome.headerDetected) {
          final sample = _sampleFirstRows(pagesFragments);
          throw StockPdfParseException(
            'Could not find the stock table header (MODEL, VARIANT, COLOUR, STATUS columns). '
            '${sample.isNotEmpty ? 'Extracted text sample: "$sample"' : ''}',
          );
        }
        throw const StockPdfParseException(
          'Table header was detected, but no valid stock data rows were found.',
        );
      }
      return parseOutcome.items;
    } finally {
      document.dispose();
    }
  }

  String _sampleFirstRows(List<List<PdfTextFragment>> pagesFragments) {
    for (final page in pagesFragments) {
      if (page.isEmpty) continue;
      final rows = _groupFragmentsIntoRows(page);
      final preview = rows
          .take(3)
          .map((r) => r.map((f) => f.text.trim()).join(' '))
          .where((s) => s.isNotEmpty)
          .join(' | ');
      if (preview.isNotEmpty) {
        return preview.length > 140 ? '${preview.substring(0, 140)}...' : preview;
      }
    }
    return '';
  }

  @visibleForTesting
  List<StockItem> parsePagesFragments(List<List<PdfTextFragment>> pages) {
    return _parsePagesFragmentsDetailed(pages).items;
  }

  _ParseOutcome _parsePagesFragmentsDetailed(List<List<PdfTextFragment>> pages) {
    final results = <StockItem>[];
    List<_ColumnRange>? activeColumnRanges;
    var headerDetected = false;

    for (final pageFragments in pages) {
      if (pageFragments.isEmpty) continue;

      final rows = _groupFragmentsIntoRows(pageFragments);
      if (rows.isEmpty) continue;

      var dataStartRowIndex = 0;
      final detectedHeader = _detectHeaderAndColumns(
        rows,
        maxRowsToScan: activeColumnRanges == null ? 45 : 20,
      );
      if (detectedHeader != null) {
        headerDetected = true;
        activeColumnRanges = detectedHeader.columns;
        dataStartRowIndex = detectedHeader.lastHeaderRowIndex + 1;
      }

      if (activeColumnRanges == null || activeColumnRanges.isEmpty) {
        continue;
      }

      for (var r = dataStartRowIndex; r < rows.length; r++) {
        final row = rows[r];
        if (!_rowHasModel(row, activeColumnRanges)) {
          continue;
        }

        final combinedRow = <PdfTextFragment>[...row];

        // Include an immediately preceding wrapped line if MODEL was vertically
        // centered inside a multi-line row (e.g., gap <= 8pt and no Sl no.).
        if (r > dataStartRowIndex &&
            !_rowHasModel(rows[r - 1], activeColumnRanges) &&
            !_rowStartsWithInteger(rows[r - 1]) &&
            !_looksLikeFooterOrSummary(rows[r - 1]) &&
            (row.first.bounds.top - _rowMaxBottom(rows[r - 1])).abs() <= 8.0) {
          // Only pull backward if rows[r-1] wasn't already closer to rows[r-2].
          final prevBelongsToEarlier = r - 2 >= dataStartRowIndex &&
              (rows[r - 1].first.bounds.top - _rowMaxBottom(rows[r - 2]))
                      .abs() <
                  (row.first.bounds.top - _rowMaxBottom(rows[r - 1])).abs();
          if (!prevBelongsToEarlier) {
            combinedRow.addAll(rows[r - 1]);
          }
        }

        // Merge wrapped continuation lines below this row (e.g., long VARIANT
        // or Cust Name wrapping across 2-3 lines inside the same table cell).
        var lastBottom = _rowMaxBottom(row);
        while (r + 1 < rows.length) {
          final nextRow = rows[r + 1];
          if (_rowHasModel(nextRow, activeColumnRanges) ||
              _rowStartsWithInteger(nextRow) ||
              _looksLikeFooterOrSummary(nextRow)) {
            break;
          }
          final gap = nextRow.first.bounds.top - lastBottom;
          if (gap > 14.0) {
            break;
          }
          combinedRow.addAll(nextRow);
          lastBottom = _rowMaxBottom(nextRow);
          r++;
        }

        final item = _parseRowToStockItem(combinedRow, activeColumnRanges);
        if (item != null) {
          results.add(item);
        }
      }
    }

    return _ParseOutcome(items: results, headerDetected: headerDetected);
  }

  List<List<PdfTextFragment>> _groupFragmentsIntoRows(
    List<PdfTextFragment> fragments,
  ) {
    final sorted = List<PdfTextFragment>.from(fragments)
      ..sort((a, b) {
        final yCompare = a.bounds.top.compareTo(b.bounds.top);
        if (yCompare != 0) return yCompare;
        return a.bounds.left.compareTo(b.bounds.left);
      });

    final rows = <List<PdfTextFragment>>[];
    final rowAnchorYs = <double>[];

    for (final fragment in sorted) {
      final topY = fragment.bounds.top;
      if (rows.isEmpty || (topY - rowAnchorYs.last).abs() > yProximityThreshold) {
        rows.add([fragment]);
        rowAnchorYs.add(topY);
      } else {
        rows.last.add(fragment);
      }
    }

    for (final row in rows) {
      row.sort((a, b) => a.bounds.left.compareTo(b.bounds.left));
    }

    return rows;
  }

  _DetectedHeader? _detectHeaderAndColumns(
    List<List<PdfTextFragment>> rows, {
    int maxRowsToScan = 45,
  }) {
    Map<StockColumn, Rect>? bestMatch;
    var bestLastRowIndex = -1;

    final scanLimit = rows.length < maxRowsToScan ? rows.length : maxRowsToScan;
    for (var start = 0; start < scanLimit; start++) {
      if (_rowStartsWithInteger(rows[start])) continue;

      for (var blockLen = 1; blockLen <= 6; blockLen++) {
        final end = start + blockLen - 1;
        if (end >= rows.length) break;

        if (blockLen > 1) {
          final prevRow = rows[end - 1];
          final currRow = rows[end];
          final yGap = currRow.first.bounds.top - _rowMaxBottom(prevRow);
          if (yGap > 18.0 || _rowStartsWithInteger(currRow)) {
            break;
          }
        }

        final matched = _matchColumnsFromHeaderBlock(
          rows.sublist(start, end + 1),
        );
        if (matched.length >= 4 &&
            matched.containsKey(StockColumn.model) &&
            (matched.containsKey(StockColumn.variant) ||
                matched.containsKey(StockColumn.color) ||
                matched.containsKey(StockColumn.status))) {
          if (bestMatch == null || matched.length > bestMatch.length) {
            bestMatch = matched;
            bestLastRowIndex = end;
          }
        }
      }

      if (bestMatch != null && bestMatch.length >= 14) {
        break;
      }
    }

    if (bestMatch == null) return null;
    return _DetectedHeader(
      columns: _buildColumnRanges(bestMatch),
      lastHeaderRowIndex: bestLastRowIndex,
    );
  }

  bool _rowStartsWithInteger(List<PdfTextFragment> row) {
    if (row.isEmpty) return false;
    final cleaned = row.first.text.trim().replaceAll(RegExp(r'\.+$'), '');
    if (cleaned.isEmpty) return false;
    return int.tryParse(cleaned) != null;
  }

  bool _rowHasModel(
    List<PdfTextFragment> row,
    List<_ColumnRange> columns,
  ) {
    for (final frag in row) {
      if (_findBestColumnForFragment(frag, columns) == StockColumn.model &&
          frag.text.trim().isNotEmpty) {
        return true;
      }
    }
    return false;
  }

  bool _looksLikeFooterOrSummary(List<PdfTextFragment> row) {
    final text = row.map((f) => f.text.trim()).join(' ').toLowerCase();
    return text.startsWith('page ') ||
        text.startsWith('total') ||
        text.startsWith('grand total') ||
        text.startsWith('sub total') ||
        text.startsWith('subtotal') ||
        text.startsWith('printed ');
  }

  double _rowMaxBottom(List<PdfTextFragment> row) {
    var maxBottom = row.first.bounds.bottom;
    for (final frag in row) {
      if (frag.bounds.bottom > maxBottom) {
        maxBottom = frag.bounds.bottom;
      }
    }
    return maxBottom;
  }

  Map<StockColumn, Rect> _matchColumnsFromHeaderBlock(
    List<List<PdfTextFragment>> headerRows,
  ) {
    final allFragments = <PdfTextFragment>[
      for (final row in headerRows) ...row,
    ]..sort((a, b) => a.bounds.left.compareTo(b.bounds.left));

    final columnClusters = <List<PdfTextFragment>>[];
    final clusterBoundsList = <Rect>[];
    for (final frag in allFragments) {
      var placed = false;
      for (var i = 0; i < columnClusters.length; i++) {
        if (_horizontalOverlap(clusterBoundsList[i], frag.bounds) > 0) {
          columnClusters[i].add(frag);
          clusterBoundsList[i] = _unionTwoBounds(
            clusterBoundsList[i],
            frag.bounds,
          );
          placed = true;
          break;
        }
      }
      if (!placed) {
        columnClusters.add([frag]);
        clusterBoundsList.add(frag.bounds);
      }
    }

    final sortedClusters = List<_ClusterWithBounds>.generate(
      columnClusters.length,
      (i) => _ClusterWithBounds(
        fragments: columnClusters[i],
        bounds: clusterBoundsList[i],
      ),
    )..sort((a, b) => a.bounds.left.compareTo(b.bounds.left));

    final matched = <StockColumn, Rect>{};
    var idx = 0;

    while (idx < sortedClusters.length) {
      StockColumn? bestColumn;
      Rect? bestBounds;
      var bestSpan = 1;

      final maxSpan = (sortedClusters.length - idx).clamp(1, 4);
      for (var span = maxSpan; span >= 1; span--) {
        final slice = sortedClusters.sublist(idx, idx + span);
        if (!_areClusterBoundsHorizontallyClose(slice, maxGap: 9.0)) continue;

        final combinedFragments = <PdfTextFragment>[
          for (final cluster in slice) ...cluster.fragments,
        ]..sort((a, b) {
            if ((a.bounds.top - b.bounds.top).abs() > yProximityThreshold) {
              return a.bounds.top.compareTo(b.bounds.top);
            }
            return a.bounds.left.compareTo(b.bounds.left);
          });

        final phrase = combinedFragments.map((f) => f.text.trim()).join(' ');
        final col = _matchHeaderPhrase(phrase);
        if (col != null) {
          // A "Location" column appearing after STATUS/Stock Ageing (or as a
          // second Location column) belongs to stockLocation, not customerLocation.
          final statusLeft = matched[StockColumn.status]?.left ??
              matched[StockColumn.stockAgeing]?.left;
          final isAfterStatus =
              statusLeft != null && combinedFragments.first.bounds.left > statusLeft;
          final resolvedCol = (col == StockColumn.location &&
                  (matched.containsKey(StockColumn.location) || isAfterStatus))
              ? StockColumn.yardLocation
              : col;
          if (!matched.containsKey(resolvedCol)) {
            bestColumn = resolvedCol;
            bestBounds = _unionBounds(combinedFragments);
            bestSpan = span;
            break;
          }
        }
      }

      if (bestColumn != null && bestBounds != null) {
        matched[bestColumn] = bestBounds;
        idx += bestSpan;
      } else {
        idx += 1;
      }
    }

    return matched;
  }

  StockColumn? _matchHeaderPhrase(String rawPhrase) {
    final normalizedSpace = rawPhrase
        .toLowerCase()
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    final compact = normalizedSpace.replaceAll(RegExp(r'[^a-z0-9]'), '');
    if (compact.isEmpty) return null;

    if (compact == 'locationnewtrim' || normalizedSpace == 'location new trim') {
      return StockColumn.newTrim;
    }

    const orderedColumns = [
      StockColumn.newTrim,
      StockColumn.yardLocation,
      StockColumn.stockMatchAgeing,
      StockColumn.stockMatchDate,
      StockColumn.stockAgeing,
      StockColumn.srNo,
      StockColumn.custName,
      StockColumn.scName,
      StockColumn.tlName,
      StockColumn.model,
      StockColumn.variant,
      StockColumn.color,
      StockColumn.location,
      StockColumn.status,
    ];

    for (final column in orderedColumns) {
      final aliases = _headerAliases[column]!;
      for (final alias in aliases) {
        final compactAlias = alias.replaceAll(RegExp(r'[^a-z0-9]'), '');
        if (normalizedSpace == alias || compact == compactAlias) {
          return column;
        }
      }
    }
    return null;
  }

  List<_ColumnRange> _buildColumnRanges(Map<StockColumn, Rect> detected) {
    final sortedEntries = detected.entries.toList()
      ..sort((a, b) => a.value.left.compareTo(b.value.left));

    final ranges = <_ColumnRange>[];
    for (var i = 0; i < sortedEntries.length; i++) {
      final current = sortedEntries[i];
      final double minX;
      if (i == 0) {
        minX = double.negativeInfinity;
      } else {
        final prev = sortedEntries[i - 1].value;
        minX = _columnBoundaryX(prev, current.value);
      }

      final double maxX;
      if (i == sortedEntries.length - 1) {
        maxX = double.infinity;
      } else {
        final next = sortedEntries[i + 1].value;
        maxX = _columnBoundaryX(current.value, next);
      }

      ranges.add(
        _ColumnRange(
          column: current.key,
          minX: minX,
          maxX: maxX,
        ),
      );
    }
    return ranges;
  }

  double _columnBoundaryX(Rect leftHeader, Rect rightHeader) {
    if (leftHeader.right > rightHeader.left) {
      return (leftHeader.center.dx + rightHeader.center.dx) / 2;
    }
    final midpoint = (leftHeader.right + rightHeader.left) / 2;
    final rightEdgeBuffer = rightHeader.left - 1.5;
    return rightEdgeBuffer > midpoint ? rightEdgeBuffer : midpoint;
  }

  StockItem? _parseRowToStockItem(
    List<PdfTextFragment> row,
    List<_ColumnRange> columns,
  ) {
    final cellFragments = <StockColumn, List<PdfTextFragment>>{};

    for (final fragment in row) {
      final column = _findBestColumnForFragment(fragment, columns);
      if (column != null) {
        cellFragments.putIfAbsent(column, () => []).add(fragment);
      }
    }

    String valueOf(StockColumn column) {
      final frags = cellFragments[column];
      if (frags == null || frags.isEmpty) return '';
      frags.sort((a, b) {
        if ((a.bounds.top - b.bounds.top).abs() > yProximityThreshold) {
          return a.bounds.top.compareTo(b.bounds.top);
        }
        return a.bounds.left.compareTo(b.bounds.left);
      });
      return frags.map((f) => f.text.trim()).join(' ').trim();
    }

    final rawSrNo = valueOf(StockColumn.srNo);
    final model = valueOf(StockColumn.model);
    final variant = valueOf(StockColumn.variant);
    final color = valueOf(StockColumn.color);
    final status = valueOf(StockColumn.status);
    final location = valueOf(StockColumn.location);
    final stockAgeing = valueOf(StockColumn.stockAgeing);
    final yardLocation = valueOf(StockColumn.yardLocation);
    final newTrim = valueOf(StockColumn.newTrim);

    // Filter out repeated page headers, footers, totals, and non-data rows.
    if (model.isEmpty || _isHeaderOrSummaryValue(model, variant, color, status)) {
      return null;
    }

    final hasVehicleDetail = variant.isNotEmpty ||
        color.isNotEmpty ||
        status.isNotEmpty ||
        location.isNotEmpty ||
        stockAgeing.isNotEmpty ||
        yardLocation.isNotEmpty ||
        newTrim.isNotEmpty;
    if (!hasVehicleDetail) {
      return null;
    }

    return StockItem.normalized(
      serialNumber: rawSrNo,
      model: model,
      variant: variant,
      color: color,
      custName: valueOf(StockColumn.custName),
      scName: valueOf(StockColumn.scName),
      tlName: valueOf(StockColumn.tlName),
      customerLocation: location,
      stockMatchDate: valueOf(StockColumn.stockMatchDate),
      stockMatchAgeing: valueOf(StockColumn.stockMatchAgeing),
      status: status,
      stockAgeing: stockAgeing,
      stockLocation: yardLocation,
      newTrim: newTrim,
    );
  }

  bool _isHeaderOrSummaryValue(
    String model,
    String variant,
    String color,
    String status,
  ) {
    final lowerModel = model.trim().toLowerCase();
    const ignoredModels = {
      'model',
      'model name',
      'total',
      'grand total',
      'sub total',
      'subtotal',
      'summary',
      'page',
    };
    if (ignoredModels.contains(lowerModel) ||
        lowerModel.startsWith('total ') ||
        lowerModel.startsWith('page ')) {
      return true;
    }
    final lowerVariant = variant.trim().toLowerCase();
    final lowerColor = color.trim().toLowerCase();
    final lowerStatus = status.trim().toLowerCase();
    if (lowerModel == 'model' &&
        (lowerVariant == 'variant' ||
            lowerColor == 'colour' ||
            lowerColor == 'color' ||
            lowerStatus == 'status')) {
      return true;
    }
    return false;
  }

  StockColumn? _findBestColumnForFragment(
    PdfTextFragment fragment,
    List<_ColumnRange> columns,
  ) {
    final left = fragment.bounds.left;
    final right = fragment.bounds.right;
    final centerX = fragment.bounds.center.dx;

    StockColumn? bestColumn;
    var bestOverlap = -1.0;

    for (final col in columns) {
      final overlapLeft = left > col.minX ? left : col.minX;
      final overlapRight = right < col.maxX ? right : col.maxX;
      final overlap = overlapRight - overlapLeft;

      if (overlap > bestOverlap) {
        bestOverlap = overlap;
        bestColumn = col.column;
      }
    }

    if (bestColumn != null && bestOverlap > 0) {
      return bestColumn;
    }

    for (final col in columns) {
      if (centerX >= col.minX && centerX < col.maxX) {
        return col.column;
      }
    }

    return null;
  }

  bool _areClusterBoundsHorizontallyClose(
    List<_ClusterWithBounds> clusters, {
    required double maxGap,
  }) {
    for (var i = 0; i < clusters.length - 1; i++) {
      final gap = clusters[i + 1].bounds.left - clusters[i].bounds.right;
      if (gap > maxGap) return false;
    }
    return true;
  }

  Rect _unionTwoBounds(Rect a, Rect b) {
    return Rect.fromLTRB(
      a.left < b.left ? a.left : b.left,
      a.top < b.top ? a.top : b.top,
      a.right > b.right ? a.right : b.right,
      a.bottom > b.bottom ? a.bottom : b.bottom,
    );
  }

  Rect _unionBounds(List<PdfTextFragment> fragments) {
    var left = fragments.first.bounds.left;
    var top = fragments.first.bounds.top;
    var right = fragments.first.bounds.right;
    var bottom = fragments.first.bounds.bottom;

    for (var i = 1; i < fragments.length; i++) {
      final b = fragments[i].bounds;
      if (b.left < left) left = b.left;
      if (b.top < top) top = b.top;
      if (b.right > right) right = b.right;
      if (b.bottom > bottom) bottom = b.bottom;
    }
    return Rect.fromLTRB(left, top, right, bottom);
  }

  double _horizontalOverlap(Rect a, Rect b) {
    final left = a.left > b.left ? a.left : b.left;
    final right = a.right < b.right ? a.right : b.right;
    return (right - left).clamp(0.0, double.infinity);
  }
}

class _ClusterWithBounds {
  const _ClusterWithBounds({
    required this.fragments,
    required this.bounds,
  });

  final List<PdfTextFragment> fragments;
  final Rect bounds;
}

class _DetectedHeader {
  const _DetectedHeader({
    required this.columns,
    required this.lastHeaderRowIndex,
  });

  final List<_ColumnRange> columns;
  final int lastHeaderRowIndex;
}

class _ParseOutcome {
  const _ParseOutcome({
    required this.items,
    required this.headerDetected,
  });

  final List<StockItem> items;
  final bool headerDetected;
}
