import 'package:auto_dealer_manager/main.dart';
import 'package:auto_dealer_manager/models/car_quotation.dart';
import 'package:auto_dealer_manager/models/stock_item.dart';
import 'package:auto_dealer_manager/repositories/quotation_repository.dart';
import 'package:auto_dealer_manager/repositories/stock_repository.dart';
import 'package:auto_dealer_manager/screens/stock/stock_models_screen.dart';
import 'package:auto_dealer_manager/services/stock_excel_scanner_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class _InMemoryQuotationRepository extends QuotationRepository {
  @override
  Future<List<CarQuotation>> getAllQuotations() async => const [];

  @override
  Future<CarQuotation> saveQuotation(CarQuotation quotation) async =>
      quotation.copyWith(id: 1);

  @override
  Future<void> deleteQuotation(int id) async {}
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
      await tester.pumpWidget(
        AutoDealerManagerApp(
          quotationRepository: _InMemoryQuotationRepository(),
          stockRepository: _InMemoryStockRepository(),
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
      await tester.scrollUntilVisible(
        find.text('Creta 1.5 SX'),
        150,
        scrollable: stockScrollable,
      );
      await tester.tap(find.text('Creta 1.5 SX'));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('ATLAS WHITE'),
        150,
        scrollable: stockScrollable,
      );
      expect(find.text('ATLAS WHITE'), findsOneWidget);

      // Expand Level 3 (COLOUR) -> shows Level 4 (ALL INFORMATION)
      await tester.tap(find.text('ATLAS WHITE'));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('Panjrapole'),
        150,
        scrollable: stockScrollable,
      );
      expect(find.text('Panjrapole'), findsOneWidget);
      expect(find.text('MFG-2026'), findsWidgets);

      // Tap Create Quotation -> switches back to Quotation tab with pre-filled details.
      await tester.scrollUntilVisible(
        find.text('Create Quotation').first,
        150,
        scrollable: stockScrollable,
      );
      await tester.tap(find.text('Create Quotation').first);
      await tester.pumpAndSettle();

      expect(find.text('Car Quotation'), findsOneWidget);
      expect(find.text('New Creta P Creta 1.5 SX'), findsWidgets);
      expect(find.text('Color: ATLAS WHITE'), findsOneWidget);
    },
  );

  testWidgets(
    'Quotation form fields use TextInputAction.next and last field uses done',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        AutoDealerManagerApp(
          quotationRepository: _InMemoryQuotationRepository(),
          stockRepository: _InMemoryStockRepository(),
          stockExcelScannerService: StockExcelScannerService(),
        ),
      );
      await tester.pumpAndSettle();

      final textFields =
          tester.widgetList<TextField>(find.byType(TextField)).toList();
      expect(textFields.length, 11);
      for (var i = 0; i < 10; i++) {
        expect(textFields[i].textInputAction, TextInputAction.next);
      }
      expect(textFields.last.textInputAction, TextInputAction.done);
    },
  );
}
