import 'package:equatable/equatable.dart';
import 'stock_item.dart';

class ColorGroup extends Equatable {
  const ColorGroup({
    required this.colorName,
    required this.totalCount,
    required this.statusCounts,
    required this.units,
  });

  final String colorName;
  final int totalCount;
  final Map<String, int> statusCounts;
  final List<StockItem> units;

  int get availableCount =>
      units.where((u) => u.isAvailable).length;

  @override
  List<Object?> get props => [colorName, totalCount, statusCounts, units];
}

class VariantGroup extends Equatable {
  const VariantGroup({
    required this.variantName,
    required this.totalCount,
    required this.statusCounts,
    required this.colors,
  });

  final String variantName;
  final int totalCount;
  final Map<String, int> statusCounts;
  final List<ColorGroup> colors;

  int get availableCount =>
      colors.fold<int>(0, (sum, c) => sum + c.availableCount);

  @override
  List<Object?> get props => [variantName, totalCount, statusCounts, colors];
}

class ModelGroup extends Equatable {
  const ModelGroup({
    required this.modelName,
    required this.totalCount,
    required this.statusCounts,
    required this.variants,
  });

  final String modelName;
  final int totalCount;
  final Map<String, int> statusCounts;
  final List<VariantGroup> variants;

  int get availableCount =>
      variants.fold<int>(0, (sum, v) => sum + v.availableCount);

  @override
  List<Object?> get props => [modelName, totalCount, statusCounts, variants];
}

class StockHierarchyResult extends Equatable {
  const StockHierarchyResult({
    required this.models,
    required this.totalModels,
    required this.totalVariants,
    required this.totalRecords,
    required this.statusCounts,
  });

  final List<ModelGroup> models;
  final int totalModels;
  final int totalVariants;
  final int totalRecords;
  final Map<String, int> statusCounts;

  @override
  List<Object?> get props => [
        models,
        totalModels,
        totalVariants,
        totalRecords,
        statusCounts,
      ];
}

class StockHierarchy {
  const StockHierarchy._();

  static List<ModelGroup> build(List<StockItem> items) {
    return buildResult(items).models;
  }

  static StockHierarchyResult buildResult(List<StockItem> items) {
    final modelMap = <String, Map<String, Map<String, List<StockItem>>>>{};
    final globalStatusCounts = <String, int>{};

    for (final item in items) {
      final modelKey = StockItem.normalizeWhitespace(item.model);
      final variantKey = item.displayVariant;
      final colorKey = item.displayColor;

      modelMap
          .putIfAbsent(modelKey, () => {})
          .putIfAbsent(variantKey, () => {})
          .putIfAbsent(colorKey, () => [])
          .add(item);

      _incrementStatusCount(globalStatusCounts, item.statusLabel);
    }

    var totalVariants = 0;

    final models = modelMap.entries.map((modelEntry) {
      final modelStatusCounts = <String, int>{};

      final variants = modelEntry.value.entries.map((variantEntry) {
        final variantStatusCounts = <String, int>{};

        final colors = variantEntry.value.entries.map((colorEntry) {
          final units = List<StockItem>.from(colorEntry.value)
            ..sort((a, b) {
              final ageingCompare =
                  b.stockAgeingDays.compareTo(a.stockAgeingDays);
              if (ageingCompare != 0) return ageingCompare;
              final srA = int.tryParse(a.serialNumber) ?? 0;
              final srB = int.tryParse(b.serialNumber) ?? 0;
              return srA.compareTo(srB);
            });

          final colorStatusCounts = <String, int>{};
          for (final unit in units) {
            _incrementStatusCount(colorStatusCounts, unit.statusLabel);
            _incrementStatusCount(variantStatusCounts, unit.statusLabel);
            _incrementStatusCount(modelStatusCounts, unit.statusLabel);
          }

          return ColorGroup(
            colorName: colorEntry.key,
            totalCount: units.length,
            statusCounts: Map.unmodifiable(_sortStatusCounts(colorStatusCounts)),
            units: List.unmodifiable(units),
          );
        }).toList()
          ..sort((a, b) {
            final countCmp = b.totalCount.compareTo(a.totalCount);
            if (countCmp != 0) return countCmp;
            return a.colorName.compareTo(b.colorName);
          });

        final variantTotal =
            colors.fold<int>(0, (sum, c) => sum + c.totalCount);

        return VariantGroup(
          variantName: variantEntry.key,
          totalCount: variantTotal,
          statusCounts: Map.unmodifiable(_sortStatusCounts(variantStatusCounts)),
          colors: List.unmodifiable(colors),
        );
      }).toList()
        ..sort((a, b) {
          final countCmp = b.totalCount.compareTo(a.totalCount);
          if (countCmp != 0) return countCmp;
          return a.variantName.compareTo(b.variantName);
        });

      totalVariants += variants.length;
      final modelTotal =
          variants.fold<int>(0, (sum, v) => sum + v.totalCount);

      return ModelGroup(
        modelName: modelEntry.key,
        totalCount: modelTotal,
        statusCounts: Map.unmodifiable(_sortStatusCounts(modelStatusCounts)),
        variants: List.unmodifiable(variants),
      );
    }).toList()
      ..sort((a, b) {
        final countCmp = b.totalCount.compareTo(a.totalCount);
        if (countCmp != 0) return countCmp;
        return a.modelName.compareTo(b.modelName);
      });

    return StockHierarchyResult(
      models: List.unmodifiable(models),
      totalModels: models.length,
      totalVariants: totalVariants,
      totalRecords: items.length,
      statusCounts: Map.unmodifiable(_sortStatusCounts(globalStatusCounts)),
    );
  }

  static void _incrementStatusCount(Map<String, int> map, String status) {
    map[status] = (map[status] ?? 0) + 1;
  }

  static Map<String, int> _sortStatusCounts(Map<String, int> counts) {
    const preferredOrder = [
      'Stock',
      'Stock Match',
      'Allotted',
      'Workshop',
      'TD Car',
    ];
    final entries = counts.entries.toList()
      ..sort((a, b) {
        final idxA = preferredOrder.indexWhere(
          (s) => s.toLowerCase() == a.key.toLowerCase(),
        );
        final idxB = preferredOrder.indexWhere(
          (s) => s.toLowerCase() == b.key.toLowerCase(),
        );
        if (idxA != -1 && idxB != -1) return idxA.compareTo(idxB);
        if (idxA != -1) return -1;
        if (idxB != -1) return 1;
        return a.key.compareTo(b.key);
      });
    return Map<String, int>.fromEntries(entries);
  }
}
