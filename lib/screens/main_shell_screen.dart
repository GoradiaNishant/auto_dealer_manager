import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../bloc/price_list/price_list_bloc.dart';
import '../bloc/quotation_form/quotation_form_bloc.dart';
import '../bloc/quotation_form/quotation_form_event.dart';
import '../models/price_list_item.dart';
import '../services/pdf_generator_service.dart';
import '../services/price_matcher_service.dart';
import '../services/share_service.dart';
import 'quotation_form_screen.dart';
import 'stock/stock_models_screen.dart';

class MainShellScreen extends StatefulWidget {
  const MainShellScreen({
    super.key,
    this.shareService,
  });

  final ShareService? shareService;

  @override
  State<MainShellScreen> createState() => _MainShellScreenState();
}

class _MainShellScreenState extends State<MainShellScreen> {
  int _currentIndex = 0;
  final GlobalKey<NavigatorState> _stockNavigatorKey =
      GlobalKey<NavigatorState>();

  final PriceMatcherService _priceMatcher = const PriceMatcherService();

  Future<void> _handleCreateQuotationFromStock(
    String carModel,
    String color, {
    String? stockModel,
    String? stockVariant,
    String? newTrim,
  }) async {
    final priceCatalog = context.read<PriceListBloc>().state.items;
    PriceListItem? matchedPrice;

    if (priceCatalog.isNotEmpty) {
      final result = _priceMatcher.findBestMatch(
        stockModel: stockModel ?? carModel,
        stockVariant: stockVariant ?? carModel,
        color: color,
        newTrim: newTrim ?? '',
        catalog: priceCatalog,
      );

      if (result.bestMatch != null && result.isHighConfidence) {
        matchedPrice = result.bestMatch;
      } else if (result.candidates.isNotEmpty && mounted) {
        matchedPrice = await _pickCandidateSheet(
          carModel: carModel,
          candidates: result.candidates.map((c) => c.item).toList(),
        );
      }
    }

    if (!mounted) return;
    final resolvedModel =
        (stockModel != null && stockModel.trim().isNotEmpty)
            ? stockModel.trim()
            : (matchedPrice?.model ?? carModel);
    final resolvedVariant =
        (stockVariant != null && stockVariant.trim().isNotEmpty)
            ? stockVariant.trim()
            : (matchedPrice?.variant ?? '');

    context.read<QuotationFormBloc>().add(
          QuotationPrefillRequested(
            carModel: resolvedModel,
            variant: resolvedVariant,
            color: color,
            priceItem: matchedPrice,
          ),
        );
    setState(() {
      _currentIndex = 0;
    });

    if (matchedPrice != null) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              'Loaded price: ${matchedPrice.model} - ${matchedPrice.variant} (${matchedPrice.fuelType})',
            ),
          ),
        );
    }
  }

  Future<PriceListItem?> _pickCandidateSheet({
    required String carModel,
    required List<PriceListItem> candidates,
  }) async {
    return showModalBottomSheet<PriceListItem>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (sheetCtx) {
        final theme = Theme.of(sheetCtx);
        return SafeArea(
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.of(sheetCtx).size.height * 0.65,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Select Price List Variant',
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Multiple possible matches found for "$carModel":',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                const Divider(height: 1),
                Flexible(
                  child: ListView.separated(
                    shrinkWrap: true,
                    itemCount: candidates.length,
                    separatorBuilder: (_, _) => const Divider(height: 1),
                    itemBuilder: (_, idx) {
                      final item = candidates[idx];
                      return ListTile(
                        title: Text(
                          '${item.model} • ${item.variant}',
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                        subtitle: Text(
                          '${item.fuelType} • Ex: ${PdfGeneratorService.formatCurrency(item.exShowroom)}',
                        ),
                        trailing: Text(
                          PdfGeneratorService.formatCurrency(item.onRoadPrice),
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            color: theme.colorScheme.primary,
                          ),
                        ),
                        onTap: () => Navigator.of(sheetCtx).pop(item),
                      );
                    },
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.all(12),
                  child: OutlinedButton(
                    onPressed: () => Navigator.of(sheetCtx).pop(null),
                    child: const Text('Continue Without Price'),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        if (_currentIndex == 1 &&
            (_stockNavigatorKey.currentState?.canPop() ?? false)) {
          _stockNavigatorKey.currentState?.pop();
          return;
        }
        if (_currentIndex != 0) {
          setState(() => _currentIndex = 0);
        }
      },
      child: Scaffold(
        body: IndexedStack(
          index: _currentIndex,
          children: [
            QuotationFormScreen(shareService: widget.shareService),
            Navigator(
              key: _stockNavigatorKey,
              onGenerateRoute: (_) => MaterialPageRoute<void>(
                builder: (_) => StockModelsScreen(
                  onCreateQuotation: _handleCreateQuotationFromStock,
                ),
              ),
            ),
          ],
        ),
        bottomNavigationBar: NavigationBar(
          selectedIndex: _currentIndex,
          onDestinationSelected: (index) {
            if (index == _currentIndex && index == 1) {
              _stockNavigatorKey.currentState
                  ?.popUntil((route) => route.isFirst);
            } else {
              setState(() => _currentIndex = index);
            }
          },
          destinations: const [
            NavigationDestination(
              icon: Icon(Icons.request_quote_outlined),
              selectedIcon: Icon(Icons.request_quote),
              label: 'Quotation',
            ),
            NavigationDestination(
              icon: Icon(Icons.directions_car_outlined),
              selectedIcon: Icon(Icons.directions_car),
              label: 'Available Stock',
            ),
          ],
        ),
      ),
    );
  }
}
