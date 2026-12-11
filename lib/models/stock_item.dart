import 'package:equatable/equatable.dart';

class StockItem extends Equatable {
  const StockItem({
    this.id,
    this.serialNumber = '',
    required this.model,
    required this.variant,
    required this.color,
    this.custName = '',
    this.scName = '',
    this.tlName = '',
    this.customerLocation = '',
    this.stockMatchDate = '',
    this.stockMatchAgeing = '',
    this.status = '',
    this.stockAgeing = '',
    this.stockLocation = '',
    this.newTrim = '',
    this.sheetName = '',
  });

  final int? id;
  final String serialNumber;
  final String model;
  final String variant;
  final String color;
  final String custName;
  final String scName;
  final String tlName;
  final String customerLocation;
  final String stockMatchDate;
  final String stockMatchAgeing;
  final String status;
  final String stockAgeing;
  final String stockLocation;
  final String newTrim;
  final String sheetName;

  static String normalizeWhitespace(String value) {
    return value.trim().replaceAll(RegExp(r'\s+'), ' ');
  }

  /// Normalizes whitespace for matching model, variant, and colour names
  /// while preserving original values and casing without merging distinct names.
  factory StockItem.normalized({
    int? id,
    String serialNumber = '',
    required String model,
    required String variant,
    required String color,
    String custName = '',
    String scName = '',
    String tlName = '',
    String customerLocation = '',
    String stockMatchDate = '',
    String stockMatchAgeing = '',
    String status = '',
    String stockAgeing = '',
    String stockLocation = '',
    String newTrim = '',
    String sheetName = '',
  }) {
    return StockItem(
      id: id,
      serialNumber: serialNumber.trim(),
      model: normalizeWhitespace(model),
      variant: normalizeWhitespace(variant),
      color: normalizeWhitespace(color),
      custName: custName.trim(),
      scName: scName.trim(),
      tlName: tlName.trim(),
      customerLocation: customerLocation.trim(),
      stockMatchDate: stockMatchDate.trim(),
      stockMatchAgeing: stockMatchAgeing.trim(),
      status: normalizeWhitespace(status),
      stockAgeing: stockAgeing.trim(),
      stockLocation: stockLocation.trim(),
      newTrim: newTrim.trim(),
      sheetName: sheetName.trim(),
    );
  }

  String get statusLabel => status.isEmpty ? 'Unspecified' : status;

  String get displayVariant =>
      variant.isEmpty ? '(Unspecified Variant)' : variant;

  String get displayColor => color.isEmpty ? '(Unspecified Colour)' : color;

  static bool isMeaningfulLocation(String loc) {
    final trimmed = loc.trim();
    return trimmed.isNotEmpty && trimmed != '-' && trimmed != '--';
  }

  static bool _isBlankOrDash(String value) {
    final trimmed = value.trim();
    return trimmed.isEmpty ||
        trimmed == '-' ||
        trimmed == '--' ||
        trimmed.toLowerCase() == 'na' ||
        trimmed.toLowerCase() == 'n/a';
  }

  bool get hasCustomer => !_isBlankOrDash(custName);

  bool get isAvailable {
    final normalizedStatus = status.trim().toLowerCase();
    if (normalizedStatus.isNotEmpty) {
      const allocatedKeywords = [
        'allot',
        'match',
        'book',
        'alloc',
        'sold',
        'bill',
        'retail',
        'hold',
        'block',
        'deliver',
        'reserved',
        'workshop',
        'damage',
        'td',
        'demo',
      ];
      for (final keyword in allocatedKeywords) {
        if (normalizedStatus.contains(keyword)) {
          return false;
        }
      }
      const freeKeywords = [
        'stock',
        'free',
        'avail',
        'unallot',
        'unalloc',
        'open',
      ];
      for (final keyword in freeKeywords) {
        if (normalizedStatus.contains(keyword)) {
          return !hasCustomer;
        }
      }
    }
    return !hasCustomer;
  }

  int get stockAgeingDays {
    final match = RegExp(r'-?\d+').firstMatch(stockAgeing);
    if (match == null) return 0;
    return int.tryParse(match.group(0)!) ?? 0;
  }

  bool matchesSearch(String query) {
    final q = normalizeWhitespace(query).toLowerCase();
    if (q.isEmpty) return true;
    return model.toLowerCase().contains(q) ||
        variant.toLowerCase().contains(q) ||
        color.toLowerCase().contains(q);
  }

  bool matchesFilters({
    String searchQuery = '',
    String? statusFilter,
    String? locationFilter,
  }) {
    if (!matchesSearch(searchQuery)) return false;

    if (statusFilter != null && statusFilter.isNotEmpty) {
      if (statusLabel.toLowerCase() != statusFilter.toLowerCase()) {
        return false;
      }
    }

    if (locationFilter != null && locationFilter.isNotEmpty) {
      final target = locationFilter.toLowerCase();
      final matchesCustomerLoc =
          customerLocation.trim().toLowerCase() == target;
      final matchesStockLoc = stockLocation.trim().toLowerCase() == target;
      if (!matchesCustomerLoc && !matchesStockLoc) {
        return false;
      }
    }

    return true;
  }

  Map<String, dynamic> toMap() {
    return {
      if (id != null) 'id': id,
      'serial_number': serialNumber,
      'model': model,
      'variant': variant,
      'color': color,
      'cust_name': custName,
      'sc_name': scName,
      'tl_name': tlName,
      'customer_location': customerLocation,
      'stock_match_date': stockMatchDate,
      'stock_match_ageing': stockMatchAgeing,
      'status': status,
      'stock_ageing': stockAgeing,
      'stock_location': stockLocation,
      'new_trim': newTrim,
      'sheet_name': sheetName,
    };
  }

  factory StockItem.fromMap(Map<String, dynamic> map) {
    return StockItem.normalized(
      id: map['id'] as int?,
      serialNumber: (map['serial_number'] ?? '').toString(),
      model: (map['model'] ?? '').toString(),
      variant: (map['variant'] ?? '').toString(),
      color: (map['color'] ?? '').toString(),
      custName: (map['cust_name'] ?? '').toString(),
      scName: (map['sc_name'] ?? '').toString(),
      tlName: (map['tl_name'] ?? '').toString(),
      customerLocation: (map['customer_location'] ?? '').toString(),
      stockMatchDate: (map['stock_match_date'] ?? '').toString(),
      stockMatchAgeing: (map['stock_match_ageing'] ?? '').toString(),
      status: (map['status'] ?? '').toString(),
      stockAgeing: (map['stock_ageing'] ?? '').toString(),
      stockLocation: (map['stock_location'] ?? '').toString(),
      newTrim: (map['new_trim'] ?? '').toString(),
      sheetName: (map['sheet_name'] ?? '').toString(),
    );
  }

  @override
  List<Object?> get props => [
        id,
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
        sheetName,
      ];
}
