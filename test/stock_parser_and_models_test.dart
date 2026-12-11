import 'dart:ui';

import 'package:auto_dealer_manager/bloc/quotation_form/quotation_form_bloc.dart';
import 'package:auto_dealer_manager/bloc/quotation_form/quotation_form_event.dart';
import 'package:auto_dealer_manager/bloc/quotation_form/quotation_form_state.dart';
import 'package:auto_dealer_manager/bloc/stock/stock_bloc.dart';
import 'package:auto_dealer_manager/bloc/stock/stock_event.dart';
import 'package:auto_dealer_manager/bloc/stock/stock_state.dart';
import 'package:auto_dealer_manager/models/car_quotation.dart';
import 'package:auto_dealer_manager/models/stock_hierarchy.dart';
import 'package:auto_dealer_manager/models/stock_item.dart';
import 'package:auto_dealer_manager/repositories/quotation_repository.dart';
import 'package:auto_dealer_manager/repositories/stock_repository.dart';
import 'package:auto_dealer_manager/services/database_helper.dart';
import 'package:auto_dealer_manager/services/stock_excel_scanner_service.dart';
import 'package:auto_dealer_manager/services/stock_pdf_parser_service.dart';
import 'package:excel/excel.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:syncfusion_flutter_pdf/pdf.dart';

class _FakeQuotationRepository extends QuotationRepository {
  final List<CarQuotation> _store = [];
  int _nextId = 1;

  @override
  Future<CarQuotation> saveQuotation(CarQuotation quotation) async {
    if (quotation.id != null) {
      final idx = _store.indexWhere((q) => q.id == quotation.id);
      if (idx >= 0) {
        _store[idx] = quotation;
      } else {
        _store.add(quotation);
      }
      return quotation;
    }
    final saved = quotation.copyWith(id: _nextId++);
    _store.insert(0, saved);
    return saved;
  }

  @override
  Future<List<CarQuotation>> getAllQuotations() async => List.of(_store);

  @override
  Future<void> deleteQuotation(int id) async {
    _store.removeWhere((q) => q.id == id);
  }
}

class _FakeStockRepository extends StockRepository {
  List<StockItem> _items = [];
  DateTime? _lastUpdated;
  String? _sourceLabel;

  @override
  Future<void> replaceStock(
    List<StockItem> items,
    DateTime updatedAt, {
    String sourceLabel = 'Excel scanned',
  }) async {
    _items = List.of(items);
    _lastUpdated = updatedAt;
    _sourceLabel = sourceLabel;
  }

  @override
  Future<List<StockItem>> getAllStock() async => List.of(_items);

  @override
  Future<DateTime?> getLastUpdated() async => _lastUpdated;

  @override
  Future<String?> getSourceLabel() async => _sourceLabel;

  @override
  Future<void> clearStock() async {
    _items = [];
    _lastUpdated = null;
    _sourceLabel = null;
  }
}

class _StubStockExcelScannerService extends StockExcelScannerService {
  _StubStockExcelScannerService(this.outcomeToReturn);

  final StockScanOutcome? outcomeToReturn;

  @override
  Future<StockScanOutcome?> pickAndScanStockFile() async => outcomeToReturn;
}

void main() {
  group('CarQuotation', () {
    test('calculates tcsAmount, onRoadPrice, and finalPrice accurately', () {
      final q = CarQuotation(
        carModel: 'EXTER HX6 Dual Cng',
        color: 'White',
        exShowroom: 1000000,
        insurance: 45000,
        rto: 80000,
        mTax: 5000,
        accessories: 15000,
        sot: 12000,
        extendedWarranty: 18000,
        tcsPercentage: 1,
        discount: 25000,
        createdAt: DateTime(2026, 12, 11),
      );

      expect(q.tcsAmount, 10000);
      expect(q.onRoadPrice, 1185000);
      expect(q.finalPrice, 1160000);

      final roundTrip = CarQuotation.fromMap(q.toMap());
      expect(roundTrip, q);
    });

    test('clamps finalPrice to zero when discount exceeds onRoadPrice', () {
      final q = CarQuotation(
        carModel: 'CRETA',
        color: 'Black',
        exShowroom: 100000,
        discount: 500000,
        createdAt: DateTime(2026, 12, 11),
      );
      expect(q.finalPrice, 0);
    });
  });

  group('StockItem & StockHierarchy', () {
    test('preserves original values, normalizes whitespace, and tracks statuses', () {
      final freeItem = StockItem.normalized(
        serialNumber: '1',
        model: '  New   Creta P  ',
        variant: '  Creta 1.5  SX(O) ',
        color: '  ATLAS   WHITE ',
        custName: '-',
        status: 'Stock',
        stockAgeing: '195',
        customerLocation: '-',
        stockLocation: 'Panjrapole',
      );
      final tdCarItem = StockItem.normalized(
        serialNumber: '2',
        model: 'AURA CNG',
        variant: 'AURA 1.2MT CNG S',
        color: 'Starry Night',
        custName: '-',
        status: 'TD Car',
        stockAgeing: '40',
        customerLocation: 'YMCA',
        stockLocation: 'Showroom',
      );

      expect(freeItem.model, 'New Creta P');
      expect(freeItem.variant, 'Creta 1.5 SX(O)');
      expect(freeItem.color, 'ATLAS WHITE');
      expect(freeItem.isAvailable, isTrue);
      expect(freeItem.stockAgeingDays, 195);
      expect(tdCarItem.status, 'TD Car');
      expect(tdCarItem.isAvailable, isFalse);
      expect(
        tdCarItem.matchesFilters(locationFilter: 'Showroom'),
        isTrue,
      );
      expect(
        tdCarItem.matchesFilters(locationFilter: 'YMCA'),
        isTrue,
      );
    });

    test('builds strict MODEL -> VARIANT -> COLOUR hierarchy with status counts and preserves duplicates', () {
      final items = [
        StockItem.normalized(
          serialNumber: '1',
          model: 'New Creta P',
          variant: 'Creta SX',
          color: 'ATLAS WHITE',
          status: 'Allotted',
          custName: 'Aman',
          stockAgeing: '10',
        ),
        StockItem.normalized(
          serialNumber: '2',
          model: 'New Creta P',
          variant: 'Creta SX',
          color: 'ATLAS WHITE',
          status: 'Stock',
          custName: '-',
          stockAgeing: '60',
        ),
        // Exact duplicate characteristics except serial number (must NOT be removed)
        StockItem.normalized(
          serialNumber: '3',
          model: 'New Creta P',
          variant: 'Creta SX',
          color: 'ATLAS WHITE',
          status: 'Stock',
          custName: '-',
          stockAgeing: '60',
        ),
        StockItem.normalized(
          serialNumber: '4',
          model: 'AURA CNG',
          variant: 'AURA S',
          color: 'White',
          status: 'TD Car',
          stockAgeing: '25',
        ),
      ];

      final result = StockHierarchy.buildResult(items);
      expect(result.totalModels, 2);
      expect(result.totalVariants, 2);
      expect(result.totalRecords, 4);
      expect(result.statusCounts['Stock'], 2);
      expect(result.statusCounts['Allotted'], 1);
      expect(result.statusCounts['TD Car'], 1);

      expect(result.models.first.modelName, 'New Creta P');
      expect(result.models.first.totalCount, 3);
      expect(result.models.first.statusCounts['Stock'], 2);
      expect(result.models.first.statusCounts['Allotted'], 1);

      final units = result.models.first.variants.first.colors.first.units;
      expect(units.length, 3);
      expect(units.first.serialNumber, '2'); // 60 days before 10 days
      expect(units.last.serialNumber, '1');
    });
  });

  group('StockExcelScannerService', () {
    test('scans multiple sheets, preserves duplicate Location headers and all statuses', () async {
      final excel = Excel.createExcel();
      final sheet1 = excel['Sheet1'];
      excel.setDefaultSheet('Sheet1');

      // Title row before headers
      sheet1.appendRow([TextCellValue('DEALERSHIP STOCK REPORT')]);
      sheet1.appendRow([
        TextCellValue('Sl no.'),
        TextCellValue('MODEL'),
        TextCellValue('VARIANT'),
        TextCellValue('COLOUR'),
        TextCellValue('Cust Name'),
        TextCellValue('SC Name'),
        TextCellValue('TL Name'),
        TextCellValue('Location'),
        TextCellValue('Stock Match Date'),
        TextCellValue('Stock Match\nAgeing'),
        TextCellValue('STATUS'),
        TextCellValue('Stock Ageing'),
        TextCellValue('Location'),
        TextCellValue('New Trim'),
      ]);
      // Completely empty row should be ignored
      sheet1.appendRow([null, null, null]);
      sheet1.appendRow([
        IntCellValue(1),
        TextCellValue('New Creta P'),
        TextCellValue('Creta 1.5 SX'),
        TextCellValue('ATLAS WHITE'),
        TextCellValue('-'),
        TextCellValue('-'),
        TextCellValue('-'),
        TextCellValue('-'),
        null,
        null,
        TextCellValue('Stock'),
        IntCellValue(195),
        TextCellValue('Panjrapole'),
        TextCellValue('MFG-2026'),
      ]);
      sheet1.appendRow([
        IntCellValue(2),
        TextCellValue('AURA CNG'),
        TextCellValue('AURA 1.2MT CNG S'),
        TextCellValue('Starry Night'),
        TextCellValue('RAVIN RATHOD'),
        TextCellValue('RAHUL GOLA'),
        TextCellValue('AKSHAY VADHIYA'),
        TextCellValue('VASTRAL'),
        DateCellValue(year: 2026, month: 12, day: 10),
        IntCellValue(4),
        TextCellValue('Stock Match'),
        IntCellValue(57),
        TextCellValue('Stockyard New'),
        TextCellValue('Summer Addition'),
      ]);

      // Second sheet with another status ("TD Car")
      final sheet2 = excel['Sheet2'];
      sheet2.appendRow([
        TextCellValue('Sl no.'),
        TextCellValue('MODEL'),
        TextCellValue('VARIANT'),
        TextCellValue('COLOUR'),
        TextCellValue('Cust Name'),
        TextCellValue('SC Name'),
        TextCellValue('TL Name'),
        TextCellValue('Location'),
        TextCellValue('Stock Match Date'),
        TextCellValue('Stock Match Ageing'),
        TextCellValue('STATUS'),
        TextCellValue('Stock Ageing'),
        TextCellValue('Location'),
        TextCellValue('New Trim'),
      ]);
      sheet2.appendRow([
        IntCellValue(3),
        TextCellValue('BAYON'),
        TextCellValue('Bayon HX10'),
        TextCellValue('Titanium Black'),
        TextCellValue('-'),
        TextCellValue('-'),
        TextCellValue('-'),
        TextCellValue('YMCA'),
        null,
        null,
        TextCellValue('TD Car'),
        IntCellValue(44),
        TextCellValue('Showroom'),
        TextCellValue('MFG-2026'),
      ]);

      // Summary sheet with no stock headers should be skipped gracefully
      final summarySheet = excel['Summary'];
      summarySheet.appendRow([TextCellValue('Overview'), IntCellValue(3)]);

      final bytes = Uint8List.fromList(excel.encode()!);
      final scanner = StockExcelScannerService();
      final items = await scanner.scanExcelBytesAsync(bytes);

      expect(items.length, 3);

      expect(items[0].serialNumber, '1');
      expect(items[0].model, 'New Creta P');
      expect(items[0].customerLocation, '-');
      expect(items[0].stockLocation, 'Panjrapole');
      expect(items[0].status, 'Stock');
      expect(items[0].newTrim, 'MFG-2026');
      expect(items[0].sheetName, 'Sheet1');

      expect(items[1].serialNumber, '2');
      expect(items[1].customerLocation, 'VASTRAL');
      expect(items[1].stockLocation, 'Stockyard New');
      expect(items[1].stockMatchDate, '10-12-2026');
      expect(items[1].stockMatchAgeing, '4');
      expect(items[1].status, 'Stock Match');

      expect(items[2].serialNumber, '3');
      expect(items[2].model, 'BAYON');
      expect(items[2].customerLocation, 'YMCA');
      expect(items[2].stockLocation, 'Showroom');
      expect(items[2].status, 'TD Car');
      expect(items[2].sheetName, 'Sheet2');
    });

    test('never mixes Location columns when Customer Location is omitted before STATUS', () async {
      final excel = Excel.createExcel();
      final sheet = excel['Sheet1'];
      excel.setDefaultSheet('Sheet1');

      sheet.appendRow([
        TextCellValue('Sl no.'),
        TextCellValue('MODEL'),
        TextCellValue('VARIANT'),
        TextCellValue('COLOUR'),
        TextCellValue('STATUS'),
        TextCellValue('Stock Ageing'),
        TextCellValue('Location'), // Only second Location (after STATUS)
        TextCellValue('New Trim'),
      ]);
      sheet.appendRow([
        IntCellValue(1),
        TextCellValue('EXTER CNG'),
        TextCellValue('EXTER SX'),
        TextCellValue('ATLAS WHITE'),
        TextCellValue('Stock'),
        IntCellValue(35),
        TextCellValue('Panjrapole'),
        TextCellValue('MFG-2026'),
      ]);

      final bytes = Uint8List.fromList(excel.encode()!);
      final scanner = StockExcelScannerService();
      final items = await scanner.scanExcelBytesAsync(bytes);

      expect(items.length, 1);
      expect(items.first.customerLocation, '');
      expect(items.first.stockLocation, 'Panjrapole');
      expect(items.first.newTrim, 'MFG-2026');
    });

    test('throws StockExcelScanException on empty or invalid bytes', () {
      final scanner = StockExcelScannerService();
      expect(
        () => scanner.scanExcelBytes(Uint8List(0)),
        throwsA(isA<StockExcelScanException>()),
      );
      expect(
        () => scanner.scanExcelBytes(Uint8List.fromList([1, 2, 3, 4])),
        throwsA(isA<StockExcelScanException>()),
      );
    });
  });

  group('StockPdfParserService (legacy PDF fallback)', () {
    test('parses 14-column dealership PDF with two Location columns and New Trim', () async {
      final doc = PdfDocument();
      doc.pageSettings.orientation = PdfPageOrientation.landscape;
      final page = doc.pages.add();
      final grid = PdfGrid();
      grid.columns.add(count: 14);
      final headerRow = grid.headers.add(1)[0];
      const headers = [
        'Sl no.',
        'MODEL',
        'VARIANT',
        'COLOUR',
        'Cust Name',
        'SC Name',
        'TL Name',
        'Location',
        'Stock Match Date',
        'Stock Match Ageing',
        'STATUS',
        'Stock Ageing',
        'Location',
        'New Trim',
      ];
      for (var i = 0; i < headers.length; i++) {
        headerRow.cells[i].value = headers[i];
      }

      final r1 = grid.rows.add();
      const v1 = [
        '1',
        'Alcazar D',
        'Alcazar 1.5 AT Signature 6S',
        'Titanium Black',
        '-',
        '-',
        '-',
        '-',
        '',
        '',
        'Stock',
        '195',
        'Panjrapole',
        'MFG-2026',
      ];
      for (var i = 0; i < v1.length; i++) {
        r1.cells[i].value = v1[i];
      }

      grid.draw(page: page, bounds: const Rect.fromLTWH(0, 0, 760, 260));
      final bytes = Uint8List.fromList(await doc.save());
      doc.dispose();

      final parser = StockPdfParserService();
      final parsed = await parser.parseStockPdfBytesAsync(bytes);
      expect(parsed.length, 1);
      expect(parsed[0].serialNumber, '1');
      expect(parsed[0].model, 'Alcazar D');
      expect(parsed[0].variant, 'Alcazar 1.5 AT Signature 6S');
      expect(parsed[0].stockLocation, 'Panjrapole');
      expect(parsed[0].newTrim, 'MFG-2026');
    });
  });

  group('BLoCs', () {
    test('QuotationFormBloc stores edited history as a separate entry', () async {
      final repo = _FakeQuotationRepository();
      final bloc = QuotationFormBloc(quotationRepository: repo);

      bloc.add(const QuotationSubmitRequested());
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(bloc.state.status, QuotationFormStatus.failure);

      bloc.add(const QuotationCarModelChanged('EXTER HX6'));
      bloc.add(const QuotationColorChanged('White'));
      bloc.add(const QuotationExShowroomChanged('800000'));
      bloc.add(const QuotationInsuranceChanged('30000'));
      bloc.add(const QuotationDiscountChanged('10000'));
      bloc.add(const QuotationSubmitRequested());
      await Future<void>.delayed(const Duration(milliseconds: 20));

      expect(bloc.state.status, QuotationFormStatus.saved);
      expect(bloc.state.savedQuotation?.finalPrice, 820000);
      expect((await repo.getAllQuotations()).length, 1);

      final original = bloc.state.savedQuotation!;
      bloc.add(QuotationLoadExistingRequested(original));
      bloc.add(const QuotationColorChanged('Black'));
      bloc.add(const QuotationSubmitRequested());
      await Future<void>.delayed(const Duration(milliseconds: 20));

      final history = await repo.getAllQuotations();
      expect(history.length, 2);
      expect(history.first.id, isNot(original.id));
      expect(history.first.color, 'Black');
      expect(history.last.color, 'White');

      await bloc.close();
    });

    test('StockBloc scans Excel, searches, filters by status and location, and clears stock', () async {
      final repo = _FakeStockRepository();
      final sampleItems = [
        StockItem.normalized(
          serialNumber: '1',
          model: 'New Creta P',
          variant: 'Creta SX',
          color: 'ATLAS WHITE',
          status: 'Stock',
          customerLocation: '-',
          stockLocation: 'Panjrapole',
          stockAgeing: '15',
        ),
        StockItem.normalized(
          serialNumber: '2',
          model: 'AURA CNG',
          variant: 'AURA S',
          color: 'Starry Night',
          custName: 'Suresh',
          status: 'Stock Match',
          customerLocation: 'VASTRAL',
          stockLocation: 'Stockyard New',
          stockAgeing: '5',
        ),
      ];

      final bloc = StockBloc(
        stockRepository: repo,
        excelScannerService: _StubStockExcelScannerService(
          StockScanOutcome(
            items: sampleItems,
            sourceLabel: 'Excel scanned (stock.xlsx)',
            sheetCount: 2,
          ),
        ),
      );

      bloc.add(const UploadStockFileEvent());
      await Future<void>.delayed(const Duration(milliseconds: 20));

      expect(bloc.state, isA<StockLoaded>());
      final loaded = bloc.state as StockLoaded;
      expect(loaded.totalModels, 2);
      expect(loaded.totalVariants, 2);
      expect(loaded.totalUnits, 2);
      expect(loaded.statusCounts['Stock'], 1);
      expect(loaded.statusCounts['Stock Match'], 1);

      bloc.add(const FilterStockByStatusEvent('Stock Match'));
      await Future<void>.delayed(const Duration(milliseconds: 20));
      final byStatus = bloc.state as StockLoaded;
      expect(byStatus.totalUnits, 1);
      expect(byStatus.models.first.modelName, 'AURA CNG');

      bloc.add(const FilterStockByLocationEvent('Panjrapole'));
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect((bloc.state as StockLoaded).totalUnits, 0);

      bloc.add(const ClearStockFiltersEvent());
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect((bloc.state as StockLoaded).totalUnits, 2);

      bloc.add(const SearchStockEvent('Creta'));
      await Future<void>.delayed(const Duration(milliseconds: 20));
      final searched = bloc.state as StockLoaded;
      expect(searched.totalUnits, 1);
      expect(searched.models.first.modelName, 'New Creta P');

      bloc.add(const ClearStockEvent());
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect((bloc.state as StockLoaded).totalUnits, 0);

      await bloc.close();
    });
  });

  group('SQLite DatabaseHelper (FFI on desktop)', () {
    test('persists quotations (max 100) and all stock fields', () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.windows;
      SharedPreferences.setMockInitialValues({});
      final dbHelper = DatabaseHelper.forTesting();
      final quotationRepo = QuotationRepository(databaseHelper: dbHelper);
      final stockRepo = StockRepository(databaseHelper: dbHelper);

      try {
        final saved = await quotationRepo.saveQuotation(
          CarQuotation(
            carModel: 'EXTER HX6',
            color: 'White',
            exShowroom: 850000,
            createdAt: DateTime(2026, 12, 11),
          ),
        );
        expect(saved.id, isNotNull);

        final updatedAt = DateTime(2026, 12, 11, 21, 0);
        await stockRepo.replaceStock(
          [
            StockItem.normalized(
              serialNumber: '1',
              model: 'New Creta P',
              variant: 'SX',
              color: 'Black',
              customerLocation: 'VASTRAL',
              stockLocation: 'Panjrapole',
              newTrim: 'MFG-2026',
              status: 'Stock',
              stockAgeing: '12',
              sheetName: 'Sheet1',
            ),
          ],
          updatedAt,
          sourceLabel: 'Excel scanned',
        );
        final stock = await stockRepo.getAllStock();
        expect(stock.length, 1);
        expect(stock.first.serialNumber, '1');
        expect(stock.first.model, 'New Creta P');
        expect(stock.first.customerLocation, 'VASTRAL');
        expect(stock.first.stockLocation, 'Panjrapole');
        expect(stock.first.newTrim, 'MFG-2026');
        expect(await stockRepo.getLastUpdated(), updatedAt);

        for (var i = 1; i <= 105; i++) {
          await quotationRepo.saveQuotation(
            CarQuotation(
              carModel: 'MODEL $i',
              color: 'White',
              exShowroom: 500000 + i.toDouble(),
              createdAt: DateTime(2026, 12, 11).add(Duration(minutes: i)),
            ),
          );
        }
        final cappedHistory = await quotationRepo.getAllQuotations();
        expect(cappedHistory.length, 100);
        expect(cappedHistory.first.carModel, 'MODEL 105');
        expect(cappedHistory.last.carModel, 'MODEL 6');
      } finally {
        await dbHelper.close();
        debugDefaultTargetPlatformOverride = null;
      }
    });

    test('Web SharedPreferences fallback stores quotations (max 100) and stock without SQLite', () async {
      SharedPreferences.setMockInitialValues({});
      final webQuotationRepo = QuotationRepository(usePrefsStorage: true);
      final webStockRepo = StockRepository(usePrefsStorage: true);

      for (var i = 1; i <= 102; i++) {
        await webQuotationRepo.saveQuotation(
          CarQuotation(
            carModel: 'WEB CAR $i',
            color: 'White',
            exShowroom: 600000 + i.toDouble(),
            createdAt: DateTime(2026, 12, 11).add(Duration(minutes: i)),
          ),
        );
      }

      final webHistory = await webQuotationRepo.getAllQuotations();
      expect(webHistory.length, 100);
      expect(webHistory.first.carModel, 'WEB CAR 102');
      expect(webHistory.last.carModel, 'WEB CAR 3');

      final updatedAt = DateTime(2026, 12, 11, 22, 50);
      await webStockRepo.replaceStock(
        [
          StockItem.normalized(
            serialNumber: '1',
            model: 'New Creta P',
            variant: 'SX',
            color: 'ATLAS WHITE',
            status: 'Stock',
            stockLocation: 'Panjrapole',
          ),
        ],
        updatedAt,
      );
      final webStock = await webStockRepo.getAllStock();
      expect(webStock.length, 1);
      expect(webStock.first.model, 'New Creta P');
      expect(await webStockRepo.getLastUpdated(), updatedAt);
    });
  });
}
