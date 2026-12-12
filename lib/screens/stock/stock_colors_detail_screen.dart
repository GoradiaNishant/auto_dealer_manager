import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../bloc/stock/stock_bloc.dart';
import '../../bloc/stock/stock_state.dart';
import '../../models/stock_hierarchy.dart';
import '../../widgets/stock_unit_detail_card.dart';

class StockColorsDetailScreen extends StatefulWidget {
  const StockColorsDetailScreen({
    super.key,
    required this.modelName,
    required this.initialVariantGroup,
    required this.onCreateQuotation,
  });

  final String modelName;
  final VariantGroup initialVariantGroup;
  final void Function(
    String carModel,
    String color, {
    String? stockModel,
    String? stockVariant,
    String? newTrim,
  }) onCreateQuotation;

  @override
  State<StockColorsDetailScreen> createState() =>
      _StockColorsDetailScreenState();
}

class _StockColorsDetailScreenState extends State<StockColorsDetailScreen> {
  String? _selectedColorFilter;
  final Set<String> _collapsedColors = <String>{};

  VariantGroup _resolveVariant(StockState state) {
    if (state is StockLoaded) {
      for (final model in state.models) {
        if (model.modelName == widget.modelName) {
          for (final variant in model.variants) {
            if (variant.variantName == widget.initialVariantGroup.variantName) {
              return variant;
            }
          }
        }
      }
    }
    return widget.initialVariantGroup;
  }

  void _toggleColorExpanded(String colorName) {
    setState(() {
      if (_collapsedColors.contains(colorName)) {
        _collapsedColors.remove(colorName);
      } else {
        _collapsedColors.add(colorName);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return BlocBuilder<StockBloc, StockState>(
      builder: (context, state) {
        final variantGroup = _resolveVariant(state);
        final visibleColors = _selectedColorFilter == null
            ? variantGroup.colors
            : variantGroup.colors
                .where((c) => c.colorName == _selectedColorFilter)
                .toList();

        return Scaffold(
          appBar: AppBar(
            title: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  widget.modelName,
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                Text(
                  variantGroup.variantName,
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
          ),
          body: Column(
            children: [
              if (variantGroup.colors.length > 1)
                SizedBox(
                  height: 52,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 8,
                    ),
                    children: [
                      Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: FilterChip(
                          label: Text('All (${variantGroup.totalCount})'),
                          selected: _selectedColorFilter == null,
                          onSelected: (_) {
                            setState(() => _selectedColorFilter = null);
                          },
                        ),
                      ),
                      ...variantGroup.colors.map((colorGroup) {
                        final isSelected =
                            _selectedColorFilter == colorGroup.colorName;
                        return Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: FilterChip(
                            label: Text(
                              '${colorGroup.colorName} (${colorGroup.availableCount}/${colorGroup.totalCount})',
                            ),
                            selected: isSelected,
                            onSelected: (_) {
                              setState(() {
                                _selectedColorFilter = isSelected
                                    ? null
                                    : colorGroup.colorName;
                              });
                            },
                          ),
                        );
                      }),
                    ],
                  ),
                ),
              Expanded(
                child: CustomScrollView(
                  slivers: [
                    const SliverPadding(padding: EdgeInsets.only(top: 8)),
                    for (final colorGroup in visibleColors) ...[
                      SliverPadding(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        sliver: SliverToBoxAdapter(
                          child: _ColorSectionHeader(
                            colorGroup: colorGroup,
                            isExpanded: !_collapsedColors
                                .contains(colorGroup.colorName),
                            onToggle: () =>
                                _toggleColorExpanded(colorGroup.colorName),
                            onCreateQuotation: () => widget.onCreateQuotation(
                              '${widget.modelName} ${variantGroup.variantName}'
                                  .trim(),
                              colorGroup.colorName,
                              stockModel: widget.modelName,
                              stockVariant: variantGroup.variantName,
                              newTrim: colorGroup.units.isNotEmpty
                                  ? colorGroup.units.first.newTrim
                                  : '',
                            ),
                          ),
                        ),
                      ),
                      if (!_collapsedColors.contains(colorGroup.colorName))
                        SliverPadding(
                          padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
                          sliver: SliverList.builder(
                            itemCount: colorGroup.units.length,
                            itemBuilder: (context, unitIndex) {
                              final unit = colorGroup.units[unitIndex];
                              return StockUnitDetailCard(
                                unit: unit,
                                onCreateQuotation: () =>
                                    widget.onCreateQuotation(
                                  '${unit.model} ${unit.variant}'.trim(),
                                  unit.color,
                                  stockModel: unit.model,
                                  stockVariant: unit.variant,
                                  newTrim: unit.newTrim,
                                ),
                              );
                            },
                          ),
                        ),
                      const SliverPadding(padding: EdgeInsets.only(bottom: 10)),
                    ],
                    const SliverPadding(padding: EdgeInsets.only(bottom: 20)),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _ColorSectionHeader extends StatelessWidget {
  const _ColorSectionHeader({
    required this.colorGroup,
    required this.isExpanded,
    required this.onToggle,
    required this.onCreateQuotation,
  });

  final ColorGroup colorGroup;
  final bool isExpanded;
  final VoidCallback onToggle;
  final VoidCallback onCreateQuotation;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      elevation: 0,
      margin: EdgeInsets.zero,
      color: theme.colorScheme.surfaceContainerLow,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: theme.colorScheme.outlineVariant),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onToggle,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      colorGroup.colorName,
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: colorGroup.availableCount > 0
                          ? const Color(0xFFE6F4EA)
                          : const Color(0xFFFCE8E6),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      '${colorGroup.availableCount}/${colorGroup.totalCount} Free',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: colorGroup.availableCount > 0
                            ? const Color(0xFF137333)
                            : const Color(0xFFC5221F),
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Icon(
                    isExpanded ? Icons.expand_less : Icons.expand_more,
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ],
              ),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                onPressed: onCreateQuotation,
                style: OutlinedButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                ),
                icon: const Icon(Icons.request_quote, size: 16),
                label: const Text('Create Quotation'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
