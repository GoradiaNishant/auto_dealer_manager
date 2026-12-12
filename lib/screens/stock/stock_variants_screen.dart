import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../bloc/stock/stock_bloc.dart';
import '../../bloc/stock/stock_state.dart';
import '../../models/stock_hierarchy.dart';
import 'stock_colors_detail_screen.dart';

class StockVariantsScreen extends StatelessWidget {
  const StockVariantsScreen({
    super.key,
    required this.initialModelGroup,
    required this.onCreateQuotation,
  });

  final ModelGroup initialModelGroup;
  final void Function(
    String carModel,
    String color, {
    String? stockModel,
    String? stockVariant,
    String? newTrim,
  }) onCreateQuotation;

  ModelGroup _resolveCurrentModel(StockState state) {
    if (state is StockLoaded) {
      for (final model in state.models) {
        if (model.modelName == initialModelGroup.modelName) {
          return model;
        }
      }
    }
    return initialModelGroup;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return BlocBuilder<StockBloc, StockState>(
      builder: (context, state) {
        final modelGroup = _resolveCurrentModel(state);

        return Scaffold(
          appBar: AppBar(
            title: Text(modelGroup.modelName),
          ),
          body: Column(
            children: [
              Container(
                width: double.infinity,
                margin: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: theme.colorScheme.secondaryContainer.withValues(
                    alpha: 0.6,
                  ),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  '${modelGroup.variants.length} Variants  •  ${modelGroup.totalCount} Total Units  •  ${modelGroup.availableCount} Free',
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: theme.colorScheme.onSecondaryContainer,
                  ),
                ),
              ),
              Expanded(
                child: ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
                  itemCount: modelGroup.variants.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 10),
                  itemBuilder: (context, index) {
                    final variant = modelGroup.variants[index];
                    return Card(
                      elevation: 0,
                      margin: EdgeInsets.zero,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                        side: BorderSide(
                          color: theme.colorScheme.outlineVariant,
                        ),
                      ),
                      child: ListTile(
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 8,
                        ),
                        title: Text(
                          variant.variantName,
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        subtitle: Padding(
                          padding: const EdgeInsets.only(top: 4),
                          child: Text(
                            '${variant.colors.length} color(s) available',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                _VariantBadge(
                                  label: '${variant.totalCount} Total',
                                  bg: theme.colorScheme.surfaceContainerHighest,
                                  fg: theme.colorScheme.onSurface,
                                ),
                                const SizedBox(height: 4),
                                _VariantBadge(
                                  label: '${variant.availableCount} Free',
                                  bg: variant.availableCount > 0
                                      ? const Color(0xFFE6F4EA)
                                      : const Color(0xFFFCE8E6),
                                  fg: variant.availableCount > 0
                                      ? const Color(0xFF137333)
                                      : const Color(0xFFC5221F),
                                ),
                              ],
                            ),
                            const SizedBox(width: 6),
                            const Icon(Icons.chevron_right),
                          ],
                        ),
                        onTap: () {
                          Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) => StockColorsDetailScreen(
                                modelName: modelGroup.modelName,
                                initialVariantGroup: variant,
                                onCreateQuotation: onCreateQuotation,
                              ),
                            ),
                          );
                        },
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _VariantBadge extends StatelessWidget {
  const _VariantBadge({
    required this.label,
    required this.bg,
    required this.fg,
  });

  final String label;
  final Color bg;
  final Color fg;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: fg,
          fontSize: 11.5,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}
