import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';

import '../../bloc/auth/auth_bloc.dart';
import '../../bloc/price_list/price_list_bloc.dart';
import '../../bloc/price_list/price_list_event.dart';
import '../../bloc/price_list/price_list_state.dart';
import '../../bloc/stock/stock_bloc.dart';
import '../../bloc/stock/stock_event.dart';
import '../../bloc/stock/stock_state.dart';
import '../../models/price_list_item.dart';
import '../../models/stock_hierarchy.dart';
import '../../models/stock_item.dart';
import '../../services/pdf_generator_service.dart';
import '../../services/price_matcher_service.dart';
import '../../widgets/admin_auth_dialog.dart';
import '../../widgets/stock_unit_detail_card.dart';

class StockModelsScreen extends StatefulWidget {
  const StockModelsScreen({
    super.key,
    required this.onCreateQuotation,
  });

  final void Function(
    String carModel,
    String color, {
    String? stockModel,
    String? stockVariant,
    String? newTrim,
  }) onCreateQuotation;

  @override
  State<StockModelsScreen> createState() => _StockModelsScreenState();
}

sealed class _HierarchyNode {
  const _HierarchyNode();
}

class _ModelNode extends _HierarchyNode {
  const _ModelNode(this.model, {required this.isExpanded});

  final ModelGroup model;
  final bool isExpanded;
}

class _VariantNode extends _HierarchyNode {
  const _VariantNode(
    this.modelName,
    this.variant, {
    required this.isExpanded,
  });

  final String modelName;
  final VariantGroup variant;
  final bool isExpanded;
}

class _ColorNode extends _HierarchyNode {
  const _ColorNode(
    this.modelName,
    this.variantName,
    this.color, {
    required this.isExpanded,
  });

  final String modelName;
  final String variantName;
  final ColorGroup color;
  final bool isExpanded;
}

class _RecordNode extends _HierarchyNode {
  const _RecordNode(this.unit);

  final StockItem unit;
}

class _StockModelsScreenState extends State<StockModelsScreen> {
  final TextEditingController _searchController = TextEditingController();
  final Set<String> _expandedModels = <String>{};
  final Set<String> _expandedVariants = <String>{};
  final Set<String> _expandedColors = <String>{};
  final PriceMatcherService _priceMatcher = const PriceMatcherService();

  int _cachedStockIdentity = -1;
  int _cachedPriceIdentity = -1;
  Map<String, PriceListItem> _cachedMappedPrices = const {};
  String? _lastShownStockSyncError;

  Map<String, PriceListItem> _resolveMappedPrices(
    List<ModelGroup> models,
    List<PriceListItem> catalog,
  ) {
    final stockId = identityHashCode(models);
    final priceId = identityHashCode(catalog);
    if (stockId == _cachedStockIdentity && priceId == _cachedPriceIdentity) {
      return _cachedMappedPrices;
    }

    _cachedStockIdentity = stockId;
    _cachedPriceIdentity = priceId;
    if (catalog.isEmpty || models.isEmpty) {
      _cachedMappedPrices = const {};
      return _cachedMappedPrices;
    }

    final pairs = <({String model, String variant, String newTrim})>[];
    for (final m in models) {
      for (final v in m.variants) {
        String sampleTrim = '';
        if (v.colors.isNotEmpty && v.colors.first.units.isNotEmpty) {
          sampleTrim = v.colors.first.units.first.newTrim;
        }
        pairs.add((
          model: m.modelName,
          variant: v.variantName,
          newTrim: sampleTrim,
        ));
      }
    }
    _cachedMappedPrices = _priceMatcher.mapStockVariants(
      pairs: pairs,
      catalog: catalog,
    );
    return _cachedMappedPrices;
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  String _variantKey(String modelName, String variantName) =>
      '$modelName\u0000$variantName';

  String _colorKey(String modelName, String variantName, String colorName) =>
      '$modelName\u0000$variantName\u0000$colorName';

  void _toggleModel(String modelName) {
    setState(() {
      if (_expandedModels.contains(modelName)) {
        _expandedModels.remove(modelName);
      } else {
        _expandedModels.add(modelName);
      }
    });
  }

  void _toggleVariant(String modelName, String variantName) {
    final key = _variantKey(modelName, variantName);
    setState(() {
      if (_expandedVariants.contains(key)) {
        _expandedVariants.remove(key);
      } else {
        _expandedVariants.add(key);
      }
    });
  }

  void _toggleColor(String modelName, String variantName, String colorName) {
    final key = _colorKey(modelName, variantName, colorName);
    setState(() {
      if (_expandedColors.contains(key)) {
        _expandedColors.remove(key);
      } else {
        _expandedColors.add(key);
      }
    });
  }

  void _collapseAll() {
    setState(() {
      _expandedModels.clear();
      _expandedVariants.clear();
      _expandedColors.clear();
    });
  }

  List<_HierarchyNode> _buildVisibleNodes(List<ModelGroup> models) {
    final nodes = <_HierarchyNode>[];
    for (final model in models) {
      final modelExpanded = _expandedModels.contains(model.modelName);
      nodes.add(_ModelNode(model, isExpanded: modelExpanded));

      if (!modelExpanded) continue;
      for (final variant in model.variants) {
        final vKey = _variantKey(model.modelName, variant.variantName);
        final variantExpanded = _expandedVariants.contains(vKey);
        nodes.add(
          _VariantNode(model.modelName, variant, isExpanded: variantExpanded),
        );

        if (!variantExpanded) continue;
        for (final color in variant.colors) {
          final cKey = _colorKey(
            model.modelName,
            variant.variantName,
            color.colorName,
          );
          final colorExpanded = _expandedColors.contains(cKey);
          nodes.add(
            _ColorNode(
              model.modelName,
              variant.variantName,
              color,
              isExpanded: colorExpanded,
            ),
          );

          if (!colorExpanded) continue;
          for (final unit in color.units) {
            nodes.add(_RecordNode(unit));
          }
        }
      }
    }
    return nodes;
  }

  Future<bool> _ensureVerifiedDatabaseAccess(BuildContext context) async {
    final authState = context.read<AuthBloc>().state;
    if (!authState.isAvailable) {
      return true;
    }
    if (authState.canWriteDatabase) return true;
    final unlocked = await showAdminAuthDialog(context);
    return unlocked &&
        context.mounted &&
        context.read<AuthBloc>().state.canWriteDatabase;
  }

  Future<void> _onUploadStockPressed(BuildContext context) async {
    if (!await _ensureVerifiedDatabaseAccess(context) || !context.mounted) {
      return;
    }
    context.read<StockBloc>().add(const UploadStockFileEvent());
  }

  Future<void> _onUploadPriceListsPressed(BuildContext context) async {
    if (!await _ensureVerifiedDatabaseAccess(context) || !context.mounted) {
      return;
    }
    context.read<PriceListBloc>().add(const UploadPriceListFilesEvent());
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dateFmt = DateFormat('dd MMM yyyy, hh:mm a');
    final authState = context.watch<AuthBloc>().state;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Stock Inventory'),
        actions: [
          if (authState.isAvailable)
            IconButton(
              tooltip: authState.canWriteDatabase
                  ? 'Verified: ${authState.user!.email}'
                  : (authState.isSignedInButUnverified
                      ? 'Verify email (${authState.user!.email})'
                      : 'Sign in to edit database'),
              onPressed: () => showAdminAuthDialog(context),
              icon: Icon(
                authState.canWriteDatabase
                    ? Icons.verified_user
                    : (authState.isSignedInButUnverified
                        ? Icons.mark_email_unread_outlined
                        : Icons.lock_outline),
                color: authState.canWriteDatabase
                    ? const Color(0xFF137333)
                    : (authState.isSignedInButUnverified
                        ? const Color(0xFFB06000)
                        : null),
              ),
            ),
          Padding(
            padding: const EdgeInsets.only(right: 4),
            child: BlocBuilder<StockBloc, StockState>(
              builder: (context, state) {
                final isBusy = state is StockLoading;
                return FilledButton.tonalIcon(
                  onPressed: isBusy ? null : () => _onUploadStockPressed(context),
                  icon: const Icon(Icons.table_chart_outlined, size: 18),
                  label: const Text('Scan Excel'),
                );
              },
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(right: 2),
            child: BlocBuilder<PriceListBloc, PriceListState>(
              builder: (context, priceState) {
                return IconButton(
                  tooltip: 'Upload Price List Excel(s)',
                  onPressed: priceState.isLoading
                      ? null
                      : () => _onUploadPriceListsPressed(context),
                  icon: Badge(
                    isLabelVisible: priceState.items.isNotEmpty,
                    label: Text('${priceState.totalModels}'),
                    child: const Icon(Icons.price_change_outlined),
                  ),
                );
              },
            ),
          ),
          BlocBuilder<StockBloc, StockState>(
            builder: (context, state) {
              return BlocBuilder<PriceListBloc, PriceListState>(
                builder: (context, priceState) {
                  final hasStock = state is StockLoaded && state.allTotalUnits > 0;
                  final hasPrices = priceState.items.isNotEmpty;
                  if (!hasStock && !hasPrices) {
                    return const SizedBox(width: 8);
                  }
                  return PopupMenuButton<String>(
                    onSelected: (value) async {
                      if (value == 'collapse') {
                        _collapseAll();
                      } else if (value == 'sync_firebase') {
                        context
                            .read<StockBloc>()
                            .add(const SyncStockWithFirebaseEvent());
                        context
                            .read<PriceListBloc>()
                            .add(const SyncPriceListWithFirebaseEvent());
                      } else if (value == 'upload_prices') {
                        await _onUploadPriceListsPressed(context);
                      } else if (value == 'clear_prices') {
                        if (!await _ensureVerifiedDatabaseAccess(context) ||
                            !context.mounted) {
                          return;
                        }
                        context
                            .read<PriceListBloc>()
                            .add(const ClearPriceListEvent());
                      } else if (value == 'clear') {
                        if (!await _ensureVerifiedDatabaseAccess(context) ||
                            !context.mounted) {
                          return;
                        }
                        _searchController.clear();
                        _collapseAll();
                        context.read<StockBloc>().add(const ClearStockEvent());
                      }
                    },
                    itemBuilder: (_) => [
                      const PopupMenuItem(
                        value: 'sync_firebase',
                        child: Row(
                          children: [
                            Icon(Icons.cloud_sync_outlined, size: 18),
                            SizedBox(width: 8),
                            Text('Sync with Firebase'),
                          ],
                        ),
                      ),
                      const PopupMenuItem(
                        value: 'upload_prices',
                        child: Row(
                          children: [
                            Icon(Icons.price_change_outlined, size: 18),
                            SizedBox(width: 8),
                            Text('Upload Price Lists (.xlsx)'),
                          ],
                        ),
                      ),
                      if (hasStock)
                        const PopupMenuItem(
                          value: 'collapse',
                          child: Row(
                            children: [
                              Icon(Icons.unfold_less, size: 18),
                              SizedBox(width: 8),
                              Text('Collapse All'),
                            ],
                          ),
                        ),
                      if (hasPrices)
                        const PopupMenuItem(
                          value: 'clear_prices',
                          child: Row(
                            children: [
                              Icon(Icons.money_off_outlined, size: 18),
                              SizedBox(width: 8),
                              Text('Clear Price Lists'),
                            ],
                          ),
                        ),
                      if (hasStock)
                        const PopupMenuItem(
                          value: 'clear',
                          child: Row(
                            children: [
                              Icon(Icons.delete_outline, size: 18),
                              SizedBox(width: 8),
                              Text('Clear Stock Data'),
                            ],
                          ),
                        ),
                    ],
                  );
                },
              );
            },
          ),
        ],
      ),
      body: BlocListener<PriceListBloc, PriceListState>(
        listener: (context, priceState) {
          final msg = priceState.errorMessage ?? priceState.statusMessage;
          if (msg != null && msg.isNotEmpty) {
            ScaffoldMessenger.of(context)
              ..hideCurrentSnackBar()
              ..showSnackBar(
                SnackBar(
                  content: Text(msg),
                  backgroundColor: priceState.errorMessage != null
                      ? theme.colorScheme.error
                      : null,
                ),
              );
            context
                .read<PriceListBloc>()
                .add(const ClearPriceListBannerEvent());
          }
        },
        child: BlocConsumer<StockBloc, StockState>(
        listener: (context, state) {
          if (state is StockLoaded &&
              state.searchQuery.isEmpty &&
              _searchController.text.isNotEmpty) {
            _searchController.clear();
          }
          if (state is StockLoaded &&
              state.firebaseSyncError != null &&
              state.firebaseSyncError != _lastShownStockSyncError) {
            _lastShownStockSyncError = state.firebaseSyncError;
            ScaffoldMessenger.of(context)
              ..hideCurrentSnackBar()
              ..showSnackBar(
                SnackBar(
                  content: Text(state.firebaseSyncError!),
                  backgroundColor: theme.colorScheme.error,
                ),
              );
          } else if (state is StockLoaded && state.firebaseSyncError == null) {
            _lastShownStockSyncError = null;
          }
        },
        builder: (context, state) {
          if (state is StockInitial || state is StockLoading) {
            final msg = state is StockLoading
                ? state.message
                : 'Loading stock inventory...';
            return Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const CircularProgressIndicator(),
                  if (msg != null) ...[
                    const SizedBox(height: 14),
                    Text(msg, style: theme.textTheme.bodyMedium),
                  ],
                ],
              ),
            );
          }

          if (state is StockError) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.error_outline,
                      size: 64,
                      color: theme.colorScheme.error,
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'Stock Scan Failed',
                      style: theme.textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      state.message,
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 20),
                    Wrap(
                      spacing: 12,
                      runSpacing: 8,
                      alignment: WrapAlignment.center,
                      children: [
                        FilledButton.icon(
                          onPressed: () => _onUploadStockPressed(context),
                          icon: const Icon(Icons.upload_file),
                          label: const Text('Scan Another File'),
                        ),
                        OutlinedButton(
                          onPressed: () {
                            context
                                .read<StockBloc>()
                                .add(const LoadStockFromDbEvent());
                          },
                          child: const Text('Restore Saved Stock'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            );
          }

          final loaded = state as StockLoaded;

          if (loaded.allTotalUnits == 0) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(28),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.table_view_outlined,
                      size: 72,
                      color: theme.colorScheme.primary.withValues(alpha: 0.7),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'No Stock Inventory Scanned',
                      style: theme.textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Scan your dealership Excel workbook (.xlsx) to browse the strict MODEL → VARIANT → COLOUR → ALL INFORMATION hierarchy.',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 20),
                    FilledButton.icon(
                      onPressed: () => _onUploadStockPressed(context),
                      icon: const Icon(Icons.table_chart_outlined),
                      label: const Text('Scan Excel Workbook'),
                    ),
                    if (loaded.firebaseSyncError != null) ...[
                      const SizedBox(height: 16),
                      _FirebaseSyncErrorBanner(
                        errorMessage: loaded.firebaseSyncError!,
                        onRetry: () async {
                          if (!await _ensureVerifiedDatabaseAccess(context) ||
                              !context.mounted) {
                            return;
                          }
                          context
                              .read<StockBloc>()
                              .add(const SyncStockWithFirebaseEvent());
                        },
                      ),
                    ],
                  ],
                ),
              ),
            );
          }

          final priceState = context.watch<PriceListBloc>().state;
          final mappedPrices = _resolveMappedPrices(
            loaded.models,
            priceState.items,
          );
          final visibleNodes = _buildVisibleNodes(loaded.models);

          return ListView.builder(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
            // +1 for the top summary/filter header item.
            itemCount: visibleNodes.length + 1,
            itemBuilder: (context, index) {
              if (index == 0) {
                return _InventoryHeaderSection(
                  loaded: loaded,
                  priceState: priceState,
                  mappedVariantCount: mappedPrices.length,
                  onUploadPriceLists: () => _onUploadPriceListsPressed(context),
                  onRetryFirebaseSync: () async {
                    if (!await _ensureVerifiedDatabaseAccess(context) ||
                        !context.mounted) {
                      return;
                    }
                    final stockBloc = context.read<StockBloc>();
                    final priceBloc = context.read<PriceListBloc>();
                    if (loaded.allTotalUnits > 0) {
                      stockBloc.add(const PushStockToFirebaseEvent());
                    } else {
                      stockBloc.add(const SyncStockWithFirebaseEvent());
                    }
                    if (priceState.items.isNotEmpty &&
                        !priceState.isFirebaseSynced) {
                      priceBloc.add(const PushPriceListToFirebaseEvent());
                    } else if (priceState.items.isEmpty) {
                      priceBloc.add(const SyncPriceListWithFirebaseEvent());
                    }
                  },
                  dateFmt: dateFmt,
                  searchController: _searchController,
                  onSearchChanged: (value) {
                    setState(() {});
                    context.read<StockBloc>().add(SearchStockEvent(value));
                  },
                  onClearSearch: () {
                    _searchController.clear();
                    setState(() {});
                    context.read<StockBloc>().add(const SearchStockEvent(''));
                  },
                  onStatusChanged: (status) {
                    context
                        .read<StockBloc>()
                        .add(FilterStockByStatusEvent(status));
                  },
                  onLocationChanged: (location) {
                    context
                        .read<StockBloc>()
                        .add(FilterStockByLocationEvent(location));
                  },
                  onClearAllFilters: () {
                    _searchController.clear();
                    setState(() {});
                    context
                        .read<StockBloc>()
                        .add(const ClearStockFiltersEvent());
                  },
                );
              }

              final node = visibleNodes[index - 1];
              return switch (node) {
                _ModelNode() => _ModelExpansionCard(
                    modelGroup: node.model,
                    isExpanded: node.isExpanded,
                    onTap: () => _toggleModel(node.model.modelName),
                  ),
                _VariantNode() => _VariantExpansionCard(
                    variantGroup: node.variant,
                    isExpanded: node.isExpanded,
                    mappedPrice: mappedPrices[PriceMatcherService.stockUnitKey(
                      node.modelName,
                      node.variant.variantName,
                    )],
                    hasPriceCatalog: priceState.items.isNotEmpty,
                    onTap: () => _toggleVariant(
                      node.modelName,
                      node.variant.variantName,
                    ),
                  ),
                _ColorNode() => _ColorExpansionCard(
                    colorGroup: node.color,
                    isExpanded: node.isExpanded,
                    mappedPrice: mappedPrices[PriceMatcherService.stockUnitKey(
                      node.modelName,
                      node.variantName,
                    )],
                    onTap: () => _toggleColor(
                      node.modelName,
                      node.variantName,
                      node.color.colorName,
                    ),
                    onCreateQuotation: () => widget.onCreateQuotation(
                      '${node.modelName} ${node.variantName}'.trim(),
                      node.color.colorName,
                      stockModel: node.modelName,
                      stockVariant: node.variantName,
                      newTrim: node.color.units.isNotEmpty
                          ? node.color.units.first.newTrim
                          : '',
                    ),
                  ),
                _RecordNode() => Padding(
                    padding: const EdgeInsets.only(left: 36),
                    child: StockUnitDetailCard(
                      unit: node.unit,
                      onCreateQuotation: () => widget.onCreateQuotation(
                        '${node.unit.model} ${node.unit.variant}'.trim(),
                        node.unit.color,
                        stockModel: node.unit.model,
                        stockVariant: node.unit.variant,
                        newTrim: node.unit.newTrim,
                      ),
                    ),
                  ),
              };
            },
          );
        },
      ),
      ),
    );
  }
}

class _InventoryHeaderSection extends StatelessWidget {
  const _InventoryHeaderSection({
    required this.loaded,
    required this.priceState,
    required this.mappedVariantCount,
    required this.onUploadPriceLists,
    required this.onRetryFirebaseSync,
    required this.dateFmt,
    required this.searchController,
    required this.onSearchChanged,
    required this.onClearSearch,
    required this.onStatusChanged,
    required this.onLocationChanged,
    required this.onClearAllFilters,
  });

  final StockLoaded loaded;
  final PriceListState priceState;
  final int mappedVariantCount;
  final VoidCallback onUploadPriceLists;
  final VoidCallback onRetryFirebaseSync;
  final DateFormat dateFmt;
  final TextEditingController searchController;
  final ValueChanged<String> onSearchChanged;
  final VoidCallback onClearSearch;
  final ValueChanged<String?> onStatusChanged;
  final ValueChanged<String?> onLocationChanged;
  final VoidCallback onClearAllFilters;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: theme.colorScheme.primaryContainer,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.check_circle_outline,
                    size: 14,
                    color: theme.colorScheme.onPrimaryContainer,
                  ),
                  const SizedBox(width: 5),
                  Text(
                    loaded.sourceLabel,
                    style: theme.textTheme.labelMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: theme.colorScheme.onPrimaryContainer,
                    ),
                  ),
                ],
              ),
            ),
            if (loaded.isSyncingToFirebase) ...[
              const SizedBox(width: 6),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: theme.colorScheme.secondaryContainer,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SizedBox(
                      width: 11,
                      height: 11,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: theme.colorScheme.onSecondaryContainer,
                      ),
                    ),
                    const SizedBox(width: 5),
                    Text(
                      'Syncing...',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: theme.colorScheme.onSecondaryContainer,
                      ),
                    ),
                  ],
                ),
              ),
            ] else if (loaded.isFirebaseSynced ||
                loaded.firebaseSyncError != null) ...[
              const SizedBox(width: 6),
              Tooltip(
                message: loaded.firebaseSyncError ?? 'Synced with Firebase',
                child: InkWell(
                  borderRadius: BorderRadius.circular(20),
                  onTap: onRetryFirebaseSync,
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: loaded.firebaseSyncError != null
                          ? const Color(0xFFFCE8E6)
                          : const Color(0xFFE6F4EA),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          loaded.firebaseSyncError != null
                              ? Icons.cloud_off_outlined
                              : Icons.cloud_done_outlined,
                          size: 13,
                          color: loaded.firebaseSyncError != null
                              ? const Color(0xFFC5221F)
                              : const Color(0xFF137333),
                        ),
                        const SizedBox(width: 4),
                        Text(
                          loaded.firebaseSyncError != null
                              ? 'Local Only'
                              : 'Firebase',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: loaded.firebaseSyncError != null
                                ? const Color(0xFFC5221F)
                                : const Color(0xFF137333),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
            const Spacer(),
            if (loaded.lastUpdated != null)
              Text(
                dateFmt.format(loaded.lastUpdated!),
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
          ],
        ),
        if (loaded.firebaseSyncError != null) ...[
          const SizedBox(height: 10),
          _FirebaseSyncErrorBanner(
            errorMessage: loaded.firebaseSyncError!,
            onRetry: loaded.isSyncingToFirebase ? null : onRetryFirebaseSync,
          ),
        ],
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: _KpiTile(
                value: loaded.totalModels.toString(),
                label: 'Models',
                accentColor: theme.colorScheme.primary,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _KpiTile(
                value: loaded.totalVariants.toString(),
                label: 'Variants',
                accentColor: theme.colorScheme.secondary,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _KpiTile(
                value: loaded.totalUnits.toString(),
                label: 'Records',
                accentColor: theme.colorScheme.tertiary,
              ),
            ),
          ],
        ),
        if (loaded.firebaseSyncError != null) ...[
          const SizedBox(height: 10),
          _FirebaseSyncErrorBanner(
            errorMessage: loaded.firebaseSyncError!,
            onRetry: loaded.isSyncingToFirebase ? null : onRetryFirebaseSync,
          ),
        ],
        const SizedBox(height: 12),
        _PriceListMappingCard(
          priceState: priceState,
          mappedVariantCount: mappedVariantCount,
          totalVisibleVariants: loaded.totalVariants,
          onUploadPriceLists: onUploadPriceLists,
        ),
        const SizedBox(height: 12),
        TextField(
          controller: searchController,
          decoration: InputDecoration(
            hintText: 'Search by model, variant, or colour...',
            prefixIcon: const Icon(Icons.search),
            suffixIcon: searchController.text.isNotEmpty
                ? IconButton(
                    icon: const Icon(Icons.clear),
                    onPressed: onClearSearch,
                  )
                : null,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
            ),
            isDense: true,
          ),
          onChanged: onSearchChanged,
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: DropdownButtonFormField<String?>(
                initialValue: loaded.availableStatuses.contains(loaded.selectedStatus)
                    ? loaded.selectedStatus
                    : null,
                isExpanded: true,
                decoration: InputDecoration(
                  labelText: 'Status',
                  isDense: true,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                items: [
                  const DropdownMenuItem<String?>(
                    value: null,
                    child: Text('All Statuses'),
                  ),
                  ...loaded.availableStatuses.map(
                    (s) => DropdownMenuItem<String?>(
                      value: s,
                      child: Text(
                        '$s (${loaded.statusCounts[s] ?? 0})',
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ),
                ],
                onChanged: onStatusChanged,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: DropdownButtonFormField<String?>(
                initialValue:
                    loaded.availableLocations.contains(loaded.selectedLocation)
                        ? loaded.selectedLocation
                        : null,
                isExpanded: true,
                decoration: InputDecoration(
                  labelText: 'Location',
                  isDense: true,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                items: [
                  const DropdownMenuItem<String?>(
                    value: null,
                    child: Text('All Locations'),
                  ),
                  ...loaded.availableLocations.map(
                    (loc) => DropdownMenuItem<String?>(
                      value: loc,
                      child: Text(loc, overflow: TextOverflow.ellipsis),
                    ),
                  ),
                ],
                onChanged: onLocationChanged,
              ),
            ),
          ],
        ),
        if (loaded.hasActiveFilters) ...[
          const SizedBox(height: 6),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton.icon(
              onPressed: onClearAllFilters,
              icon: const Icon(Icons.filter_alt_off, size: 16),
              label: Text(
                'Clear Filters (${loaded.totalUnits}/${loaded.allTotalUnits})',
              ),
            ),
          ),
        ],
        const SizedBox(height: 10),
        Row(
          children: [
            Text(
              'MODEL - ${loaded.totalModels} ${loaded.totalModels == 1 ? 'model' : 'models'}',
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w800,
                letterSpacing: 0.4,
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        if (loaded.models.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 36),
            child: Column(
              children: [
                Icon(
                  Icons.search_off,
                  size: 52,
                  color: theme.colorScheme.outline,
                ),
                const SizedBox(height: 8),
                Text(
                  'No matching stock records found',
                  style: theme.textTheme.titleMedium,
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class _PriceListMappingCard extends StatelessWidget {
  const _PriceListMappingCard({
    required this.priceState,
    required this.mappedVariantCount,
    required this.totalVisibleVariants,
    required this.onUploadPriceLists,
  });

  final PriceListState priceState;
  final int mappedVariantCount;
  final int totalVisibleVariants;
  final VoidCallback onUploadPriceLists;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final hasPrices = priceState.items.isNotEmpty;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: hasPrices
            ? const Color(0xFFE6F4EA).withValues(alpha: 0.7)
            : theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.55),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: hasPrices
              ? const Color(0xFF137333).withValues(alpha: 0.35)
              : theme.colorScheme.outlineVariant,
        ),
      ),
      child: Row(
        children: [
          Icon(
            hasPrices ? Icons.price_check : Icons.price_change_outlined,
            size: 20,
            color: hasPrices
                ? const Color(0xFF137333)
                : theme.colorScheme.onSurfaceVariant,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  hasPrices
                      ? '${priceState.totalModels} Price Models (${priceState.totalVariants} variants)'
                      : 'No Price List Uploaded',
                  style: theme.textTheme.labelLarge?.copyWith(
                    fontWeight: FontWeight.bold,
                    color: hasPrices
                        ? const Color(0xFF137333)
                        : theme.colorScheme.onSurface,
                  ),
                ),
                Text(
                  hasPrices
                      ? '$mappedVariantCount/$totalVisibleVariants stock variants mapped for auto-quotation'
                      : 'Upload price list .xlsx file(s) to auto-map prices to stock variants',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          FilledButton.tonalIcon(
            onPressed: priceState.isLoading ? null : onUploadPriceLists,
            style: FilledButton.styleFrom(
              visualDensity: VisualDensity.compact,
            ),
            icon: priceState.isLoading
                ? const SizedBox(
                    width: 14,
                    height: 14,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.upload_file, size: 16),
            label: Text(hasPrices ? 'Update' : 'Upload'),
          ),
        ],
      ),
    );
  }
}

class _KpiTile extends StatelessWidget {
  const _KpiTile({
    required this.value,
    required this.label,
    required this.accentColor,
  });

  final String value;
  final String label;
  final Color accentColor;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      decoration: BoxDecoration(
        color: accentColor.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: accentColor.withValues(alpha: 0.25)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            value,
            style: theme.textTheme.headlineSmall?.copyWith(
              fontWeight: FontWeight.w800,
              color: accentColor,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: theme.textTheme.bodySmall?.copyWith(
              fontWeight: FontWeight.w600,
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}

class _ModelExpansionCard extends StatelessWidget {
  const _ModelExpansionCard({
    required this.modelGroup,
    required this.isExpanded,
    required this.onTap,
  });

  final ModelGroup modelGroup;
  final bool isExpanded;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      elevation: 0,
      margin: const EdgeInsets.only(bottom: 8),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(
          color: isExpanded
              ? theme.colorScheme.primary
              : theme.colorScheme.outlineVariant,
          width: isExpanded ? 1.4 : 1,
        ),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      modelGroup.modelName,
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  _RecordCountPill(
                    label: '${modelGroup.totalCount} records',
                    bg: theme.colorScheme.primaryContainer,
                    fg: theme.colorScheme.onPrimaryContainer,
                  ),
                  const SizedBox(width: 6),
                  Icon(
                    isExpanded ? Icons.expand_less : Icons.expand_more,
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                isExpanded
                    ? '${modelGroup.variants.length} variants'
                    : 'Expand to see variants → colours → complete records',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              if (modelGroup.statusCounts.isNotEmpty) ...[
                const SizedBox(height: 8),
                _StatusBreakdownRow(statusCounts: modelGroup.statusCounts),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _VariantExpansionCard extends StatelessWidget {
  const _VariantExpansionCard({
    required this.variantGroup,
    required this.isExpanded,
    required this.onTap,
    this.mappedPrice,
    this.hasPriceCatalog = false,
  });

  final VariantGroup variantGroup;
  final bool isExpanded;
  final VoidCallback onTap;
  final PriceListItem? mappedPrice;
  final bool hasPriceCatalog;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(left: 14, bottom: 8),
      child: Card(
        elevation: 0,
        margin: EdgeInsets.zero,
        color: theme.colorScheme.surfaceContainerLow,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(
            color: isExpanded
                ? theme.colorScheme.secondary
                : theme.colorScheme.outlineVariant,
          ),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(
                      Icons.subdirectory_arrow_right,
                      size: 16,
                      color: theme.colorScheme.secondary,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        variantGroup.variantName,
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    _RecordCountPill(
                      label: '${variantGroup.totalCount}',
                      bg: theme.colorScheme.secondaryContainer,
                      fg: theme.colorScheme.onSecondaryContainer,
                    ),
                    const SizedBox(width: 4),
                    Icon(
                      isExpanded ? Icons.expand_less : Icons.expand_more,
                      size: 20,
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  '${variantGroup.colors.length} ${variantGroup.colors.length == 1 ? 'colour' : 'colours'}',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                if (mappedPrice != null) ...[
                  const SizedBox(height: 6),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: const Color(0xFFE6F4EA),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      '${mappedPrice!.model} • ${mappedPrice!.variant} (${mappedPrice!.fuelType}) • Ex: ${PdfGeneratorService.formatCurrency(mappedPrice!.exShowroom)} | On-Road: ${PdfGeneratorService.formatCurrency(mappedPrice!.onRoadPrice)}',
                      style: const TextStyle(
                        color: Color(0xFF137333),
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ] else if (hasPriceCatalog) ...[
                  const SizedBox(height: 4),
                  Text(
                    'No exact price match — select variant manually when creating quotation',
                    style: theme.textTheme.bodySmall?.copyWith(
                      fontSize: 11,
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
                if (variantGroup.statusCounts.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  _StatusBreakdownRow(statusCounts: variantGroup.statusCounts),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ColorExpansionCard extends StatelessWidget {
  const _ColorExpansionCard({
    required this.colorGroup,
    required this.isExpanded,
    required this.onTap,
    required this.onCreateQuotation,
    this.mappedPrice,
  });

  final ColorGroup colorGroup;
  final bool isExpanded;
  final VoidCallback onTap;
  final VoidCallback onCreateQuotation;
  final PriceListItem? mappedPrice;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(left: 26, bottom: 8),
      child: Card(
        elevation: 0,
        margin: EdgeInsets.zero,
        color: theme.colorScheme.surfaceContainerLowest,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(
            color: isExpanded
                ? theme.colorScheme.tertiary
                : theme.colorScheme.outlineVariant,
          ),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(
                      Icons.palette_outlined,
                      size: 16,
                      color: theme.colorScheme.tertiary,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        colorGroup.colorName,
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    _RecordCountPill(
                      label: '${colorGroup.totalCount}',
                      bg: theme.colorScheme.tertiaryContainer,
                      fg: theme.colorScheme.onTertiaryContainer,
                    ),
                    const SizedBox(width: 4),
                    Icon(
                      isExpanded ? Icons.expand_less : Icons.expand_more,
                      size: 20,
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ],
                ),
                if (colorGroup.statusCounts.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  _StatusBreakdownRow(statusCounts: colorGroup.statusCounts),
                ],
                const SizedBox(height: 6),
                Align(
                  alignment: Alignment.centerLeft,
                  child: OutlinedButton.icon(
                    onPressed: onCreateQuotation,
                    style: OutlinedButton.styleFrom(
                      visualDensity: VisualDensity.compact,
                    ),
                    icon: const Icon(Icons.request_quote, size: 15),
                    label: Text(
                      mappedPrice != null
                          ? 'Create Quotation (${PdfGeneratorService.formatCurrency(mappedPrice!.onRoadPrice)})'
                          : 'Create Quotation',
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _RecordCountPill extends StatelessWidget {
  const _RecordCountPill({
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
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: fg,
          fontSize: 12,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class _StatusBreakdownRow extends StatelessWidget {
  const _StatusBreakdownRow({required this.statusCounts});

  final Map<String, int> statusCounts;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 6,
      runSpacing: 4,
      children: statusCounts.entries.map((entry) {
        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
          decoration: BoxDecoration(
            color: StockUnitDetailCard.statusBgColor(entry.key),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Text(
            '${entry.key}: ${entry.value}',
            style: TextStyle(
              color: StockUnitDetailCard.statusTextColor(entry.key),
              fontSize: 11,
              fontWeight: FontWeight.w600,
            ),
          ),
        );
      }).toList(),
    );
  }
}

class _FirebaseSyncErrorBanner extends StatelessWidget {
  const _FirebaseSyncErrorBanner({
    required this.errorMessage,
    required this.onRetry,
  });

  final String errorMessage;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      margin: EdgeInsets.zero,
      color: theme.colorScheme.errorContainer,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(
          color: theme.colorScheme.error.withValues(alpha: 0.35),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        child: Row(
          children: [
            Icon(
              Icons.cloud_off_outlined,
              color: theme.colorScheme.onErrorContainer,
              size: 20,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                'Firebase sync failed (saved locally): $errorMessage',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onErrorContainer,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
            const SizedBox(width: 8),
            FilledButton.tonal(
              onPressed: onRetry,
              child: const Text('Retry Sync'),
            ),
          ],
        ),
      ),
    );
  }
}
