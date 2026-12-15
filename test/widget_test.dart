import 'package:auto_dealer_manager/main.dart';
import 'package:auto_dealer_manager/models/car_quotation.dart';
import 'package:auto_dealer_manager/models/price_list_item.dart';
import 'package:auto_dealer_manager/models/stock_item.dart';
import 'package:auto_dealer_manager/repositories/price_list_repository.dart';
import 'package:auto_dealer_manager/repositories/quotation_repository.dart';
import 'package:auto_dealer_manager/repositories/stock_repository.dart';
import 'package:auto_dealer_manager/screens/stock/stock_models_screen.dart';
import 'package:auto_dealer_manager/services/stock_excel_scanner_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class _InMemoryQuotationRepository extends QuotationRepository {
  List<QuotationExtraRow> _savedFormat = const [];

  @override
  Future<List<CarQuotation>> getAllQuotations() async => const [];

  @override
  Future<CarQuotation> saveQuotation(CarQuotation quotation) async =>
      quotation.copyWith(id: 1);

  @override
  Future<void> deleteQuotation(int id) async {}

  @override
  Future<List<QuotationExtraRow>> getSavedTableFormat() async =>
      List.of(_savedFormat);

  @override
  Future<void> saveTableFormat(List<QuotationExtraRow> rows) async {
    _savedFormat = List.of(rows);
  }
}

class _InMemoryPriceListRepository extends PriceListRepository {
  _InMemoryPriceListRepository([List<PriceListItem>? initial])
      : _items = List.of(initial ?? const []);

  List<PriceListItem> _items;
  DateTime? _updatedAt;

  @override
  Future<List<PriceListItem>> getAllPriceListItems() async => List.of(_items);

  @override
  Future<DateTime?> getLastUpdated() async => _updatedAt;

  @override
  Future<List<PriceListItem>> upsertPriceListItems(
    List<PriceListItem> newItems, {
    DateTime? updatedAt,
  }) async {
    _items = List.of(newItems);
    _updatedAt = updatedAt ?? DateTime.now();
    return List.of(_items);
  }

  @override
  Future<void> clearPriceList() async {
    _items = [];
    _updatedAt = null;
  }
}

class _InMemoryStockRepository extends StockRepository {
  List<StockItem> _items = [
    StockItem.normalized(
      serialNumber: '1',
      model: 'New Creta P',
      variant: 'Creta 1.5 SX',
      color: 'ATLAS WHITE',
      custName: '-',
      scName: '-',
      tlName: '-',
      customerLocation: '-',
      stockLocation: 'Panjrapole',
      newTrim: 'MFG-2026',
      status: 'Stock',
      stockAgeing: '14',
    ),
  ];
  DateTime? _updatedAt = DateTime(2026, 12, 11, 10, 30);

  @override
  Future<List<StockItem>> getAllStock() async => List.of(_items);

  @override
  Future<DateTime?> getLastUpdated() async => _updatedAt;

  @override
  Future<String?> getSourceLabel() async => 'Excel scanned';

  @override
  Future<void> replaceStock(
    List<StockItem> items,
    DateTime updatedAt, {
    String sourceLabel = 'Excel scanned',
  }) async {
    _items = List.of(items);
    _updatedAt = updatedAt;
  }

  @override
  Future<void> clearStock() async {
    _items = [];
    _updatedAt = null;
  }
}

void main() {
  testWidgets(
    'Stock Inventory expands MODEL -> VARIANT -> COLOUR -> ALL INFORMATION and pre-fills Quotation',
    (WidgetTester tester) async {
      final priceRepo = _InMemoryPriceListRepository([
        const PriceListItem(
          sourceFile: 'CRETA SE w.e.f-01-12-26.xlsx',
          model: 'Creta Summer Edition',
          variant: '1.5 SX MT Summer Edition',
          fuelType: 'PETROL',
          exShowroom: 1509400,
          insurance: 89496,
          rto: 68689,
          mTax: 29674,
          basicKit: 21990,
          sot: 15699,
          ew: 15929,
          fastag: 850,
          tcsAmount: 15094,
          tcsPercentage: 1,
          onRoadPrice: 1766821,
        ),
      ]);

      await tester.pumpWidget(
        AutoDealerManagerApp(
          quotationRepository: _InMemoryQuotationRepository(),
          stockRepository: _InMemoryStockRepository(),
          priceListRepository: priceRepo,
          stockExcelScannerService: StockExcelScannerService(),
        ),
      );
      await tester.pumpAndSettle();

      // Starts on Quotation tab.
      expect(find.text('Car Quotation'), findsOneWidget);

      // Switch to Available Stock tab.
      await tester.tap(find.text('Available Stock'));
      await tester.pumpAndSettle();

      expect(find.text('Stock Inventory'), findsOneWidget);
      expect(find.byType(FilterChip), findsNothing);
      expect(find.text('MODEL - 1 model'), findsOneWidget);
      expect(find.text('New Creta P'), findsOneWidget);

      // Expand Level 1 (MODEL) -> shows Level 2 (VARIANT)
      await tester.tap(find.text('New Creta P'));
      await tester.pumpAndSettle();
      expect(find.text('Creta 1.5 SX'), findsOneWidget);

      final stockScrollable = find
          .descendant(
            of: find.byType(StockModelsScreen),
            matching: find.byType(Scrollable),
          )
          .first;

      // Expand Level 2 (VARIANT) -> shows Level 3 (COLOUR)
      await tester.drag(stockScrollable, const Offset(0, -250));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Creta 1.5 SX'));
      await tester.pumpAndSettle();

      await tester.drag(stockScrollable, const Offset(0, -200));
      await tester.pumpAndSettle();
      expect(find.text('ATLAS WHITE'), findsOneWidget);

      // Expand Level 3 (COLOUR) -> shows Level 4 (ALL INFORMATION)
      await tester.tap(find.text('ATLAS WHITE'));
      await tester.pumpAndSettle();

      await tester.drag(stockScrollable, const Offset(0, -250));
      await tester.pumpAndSettle();
      expect(find.text('Panjrapole'), findsOneWidget);
      expect(find.text('MFG-2026'), findsWidgets);

      // Tap Create Quotation -> switches back to Quotation tab with pre-filled details.
      final createBtn = find.textContaining('Create Quotation').first;
      await tester.dragUntilVisible(
        createBtn,
        stockScrollable,
        const Offset(0, 150),
      );
      await tester.tap(createBtn);
      await tester.pumpAndSettle();

      expect(find.text('Car Quotation'), findsOneWidget);
      expect(find.text('Model'), findsOneWidget);
      expect(find.text('New Creta P'), findsWidgets);
      expect(find.text('Variant'), findsWidgets);
      expect(find.text('Creta 1.5 SX'), findsWidgets);
      expect(find.text('Color'), findsWidgets);
      expect(find.text('ATLAS WHITE'), findsWidgets);
      expect(find.text('1509400'), findsOneWidget);
      expect(find.text('850'), findsOneWidget);
    },
  );

  testWidgets(
    'Quotation form fields use TextInputAction.next and last field uses done',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        AutoDealerManagerApp(
          quotationRepository: _InMemoryQuotationRepository(),
          stockRepository: _InMemoryStockRepository(),
          priceListRepository: _InMemoryPriceListRepository(),
          stockExcelScannerService: StockExcelScannerService(),
        ),
      );
      await tester.pumpAndSettle();

      final textFields =
          tester.widgetList<TextField>(find.byType(TextField)).toList();
      expect(textFields.length, 13);
      for (var i = 0; i < 12; i++) {
        expect(textFields[i].textInputAction, TextInputAction.next);
      }
      expect(textFields.last.textInputAction, TextInputAction.done);
    },
  );

  testWidgets(
    'Typing Creta in Car Model loads Price List Variant dropdown and applies pricing',
    (WidgetTester tester) async {
      final priceRepo = _InMemoryPriceListRepository([
        const PriceListItem(
          model: 'New Creta',
          variant: '1.5 King AT',
          fuelType: 'DIESEL',
          exShowroom: 1983300,
          insurance: 112780,
          rto: 88999,
          mTax: 38983,
          basicKit: 21990,
          sot: 15699,
          ew: 24897,
          fastag: 850,
          tcsAmount: 19833,
          tcsPercentage: 1,
          onRoadPrice: 2307331,
        ),
        const PriceListItem(
          model: 'AURA',
          variant: 'S CNG',
          fuelType: 'CNG',
          exShowroom: 790700,
          fastag: 850,
          onRoadPrice: 939268,
        ),
      ]);

      await tester.pumpWidget(
        AutoDealerManagerApp(
          quotationRepository: _InMemoryQuotationRepository(),
          stockRepository: _InMemoryStockRepository(),
          priceListRepository: priceRepo,
          stockExcelScannerService: StockExcelScannerService(),
        ),
      );
      await tester.pumpAndSettle();

      await tester.enterText(
        find.widgetWithText(TextField, 'Car Model *'),
        'Creta',
      );
      await tester.pumpAndSettle();

      expect(find.text('Price List Variants (1)'), findsOneWidget);
      await tester.tap(find.byType(DropdownButtonFormField<PriceListItem>));
      await tester.pumpAndSettle();

      await tester.tap(
        find.textContaining('1.5 King AT').last,
      );
      await tester.pumpAndSettle();

      expect(find.text('1983300'), findsOneWidget);
      expect(find.text('850'), findsOneWidget);
    },
  );

  testWidgets(
    'Adding a custom row supports add/subtract toggle, row color, and persists across Reset',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        AutoDealerManagerApp(
          quotationRepository: _InMemoryQuotationRepository(),
          stockRepository: _InMemoryStockRepository(),
          priceListRepository: _InMemoryPriceListRepository(),
          stockExcelScannerService: StockExcelScannerService(),
        ),
      );
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.text('Add Row'));
      await tester.tap(find.text('Add Row'));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.widgetWithText(TextField, 'Row Label *'),
        'Exchange Bonus',
      );
      await tester.enterText(
        find.widgetWithText(TextField, 'Amount'),
        '15000',
      );
      await tester.tap(find.text('Subtract (-)'));
      await tester.tap(find.byTooltip('Yellow'));
      await tester.pumpAndSettle();

      await tester.tap(find.widgetWithText(FilledButton, 'Add Row'));
      await tester.pumpAndSettle();

      expect(find.text('Exchange Bonus'), findsWidgets);
      expect(find.text('- Rs. 15,000'), findsWidgets);
      expect(find.text('Subtract (-)'), findsOneWidget);

      await tester.tap(find.byTooltip('New / Reset Form'));
      await tester.pumpAndSettle();

      expect(find.text('Exchange Bonus'), findsWidgets);
      expect(find.text('- Rs. 15,000'), findsWidgets);

      // Flip inline from Subtract (-) to Add (+)
      await tester.ensureVisible(find.text('Subtract (-)'));
      await tester.tap(find.text('Subtract (-)'));
      await tester.pumpAndSettle();

      expect(find.text('Add (+)'), findsOneWidget);
      expect(find.text('- Rs. 15,000'), findsNothing);
    },
  );
}
