import 'package:auto_dealer_manager/models/car_quotation.dart';
import 'package:auto_dealer_manager/models/price_list_item.dart';
import 'package:auto_dealer_manager/repositories/price_list_repository.dart';
import 'package:auto_dealer_manager/repositories/quotation_repository.dart';
import 'package:auto_dealer_manager/services/database_helper.dart';
import 'package:auto_dealer_manager/services/price_list_excel_parser_service.dart';
import 'package:auto_dealer_manager/services/price_matcher_service.dart';
import 'package:excel/excel.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

Uint8List _buildWorkbook(List<List<String>> rows) {
  final excel = Excel.createExcel();
  final sheetName = excel.getDefaultSheet()!;
  final sheet = excel[sheetName];
  for (var r = 0; r < rows.length; r++) {
    for (var c = 0; c < rows[r].length; c++) {
      final v = rows[r][c];
      if (v.isNotEmpty) {
        sheet
            .cell(CellIndex.indexByColumnRow(columnIndex: c, rowIndex: r))
            .value = TextCellValue(v);
      }
    }
  }
  return Uint8List.fromList(excel.encode()!);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('PriceListExcelParserService', () {
    test('parses 13-col and 12-col sheets, forward-fills Model/Fuel, handles quirks and footers',
        () async {
      final parser = PriceListExcelParserService();

      // 13-col sheet mimicking CRETA w.e.f with "DIESE" typo and N-Line section
      final cretaBytes = _buildWorkbook([
        ['PRICE w.e.f. 01/12/2026 (IND)'],
        [
          'Model',
          'Variant',
          'Fuel Type',
          'Ex Showroom Price',
          'Insurance',
          'RTO TAX',
          'M.TAX',
          'Basic Kit',
          'SOT',
          'EW',
          'Fastag',
          'TCS 1%',
          'ON ROAD PRICE (IND)',
        ],
        ['', 'Manual'],
        [
          'New Creta',
          '1.5 E MT',
          '',
          '10,95,700',
          '69170',
          '50959',
          '19591',
          '21990',
          '15699',
          '15929',
          '850',
          '10957',
          '13,00,845',
        ],
        [
          '',
          '1.5 E MT',
          'DIESE',
          '12,69,000',
          '77684',
          '58386',
          '24952',
          '21990',
          '15699',
          '21593',
          '850',
          '12690',
          '15,02,844',
        ],
        [
          'COLOURS',
          'Atlas WHITE',
        ],
      ]);

      final cretaItems =
          await parser.parseBytes(cretaBytes, sourceFile: 'CRETA.xlsx');
      expect(cretaItems.length, 2);
      expect(cretaItems[0].model, 'New Creta');
      expect(cretaItems[0].fuelType, 'PETROL');
      expect(cretaItems[0].tcsPercentage, 1.0);
      expect(cretaItems[0].fastag, 850);
      expect(cretaItems[0].effectiveDate, 'PRICE w.e.f. 01/12/2026 (IND)');

      expect(cretaItems[1].model, 'New Creta');
      expect(cretaItems[1].fuelType, 'DIESEL');
      expect(cretaItems[1].onRoadPrice, 1502844);

      // 12-col EXTER PE sheet with header typo & CNG section header
      final exterBytes = _buildWorkbook([
        [
          'Model',
          'Variant',
          'Fue l Typ e',
          'Ex Showroom Price',
          'Insurance',
          'RTO',
          'M.TAX',
          'Basic Kit',
          'SOT',
          'EW',
          'Fastag',
          'ON ROAD PRICE (IND)',
        ],
        ['EXTER PE', '1.2L PL MT HX 6', 'PETROL', '8,05,600', '54916', '46463', '17093', '16990', '6799', '10383', '850', '9,59,094'],
        ['', 'CNG'],
        ['', '1.2L MT HX 2 CNG', '', '7,04,400', '51311', '41317', '14949', '16990', '6799', '11563', '850', '8,48,179'],
        ['Notes :', 'Ignore footer'],
      ]);

      final exterItems =
          await parser.parseBytes(exterBytes, sourceFile: 'EXTER.xlsx');
      expect(exterItems.length, 2);
      expect(exterItems[0].tcsPercentage, 0.0);
      expect(exterItems[1].fuelType, 'CNG');
      expect(exterItems[1].onRoadPrice, 848179);
    });
  });

  group('PriceMatcherService', () {
    final catalog = [
      const PriceListItem(
        model: 'Alcazar Facelift',
        variant: 'Signature DCT 6S',
        fuelType: '1.5 TURBO DCT PETROL',
        exShowroom: 2116800,
        onRoadPrice: 2469811,
      ),
      const PriceListItem(
        model: 'Alcazar Facelift',
        variant: 'Executive 7S',
        fuelType: 'DIESEL',
        exShowroom: 1551800,
        onRoadPrice: 1839176,
      ),
      const PriceListItem(
        model: 'Alcazar Facelift',
        variant: 'Signature AT 6S',
        fuelType: 'DIESEL',
        exShowroom: 2116800,
        onRoadPrice: 2489009,
      ),
      const PriceListItem(
        model: 'AURA',
        variant: 'SX',
        fuelType: 'PETROL',
        exShowroom: 778700,
        onRoadPrice: 923226,
      ),
      const PriceListItem(
        model: 'AURA',
        variant: 'S CNG',
        fuelType: 'CNG',
        exShowroom: 790700,
        onRoadPrice: 939268,
      ),
      const PriceListItem(
        model: 'AURA',
        variant: 'SX CNG',
        fuelType: 'CNG',
        exShowroom: 868700,
        onRoadPrice: 1026863,
      ),
      const PriceListItem(
        model: 'BAYON',
        variant: 'HX10 iVT',
        fuelType: 'PETROL',
        exShowroom: 1799900,
        onRoadPrice: 2082149,
      ),
      const PriceListItem(
        model: 'New Creta',
        variant: '1.5 King AT',
        fuelType: 'DIESEL',
        exShowroom: 1983300,
        onRoadPrice: 2307331,
      ),
      const PriceListItem(
        model: 'Creta Summer Edition',
        variant: '1.5 SX MT Summer Edition',
        fuelType: 'PETROL',
        exShowroom: 1509400,
        onRoadPrice: 1766821,
      ),
    ];

    const matcher = PriceMatcherService();

    test('matches stock MODEL + VARIANT pairs accurately across naming formats',
        () {
      final alcazarSig = matcher.findBestMatch(
        stockModel: 'Alcazar D',
        stockVariant: 'Alcazar 1.5 AT Signature 6S',
        color: 'Titanium Black',
        newTrim: 'MFG-2026',
        catalog: catalog,
      );
      expect(alcazarSig.bestMatch?.variant, 'Signature AT 6S');
      expect(alcazarSig.bestMatch?.fuelType, 'DIESEL');
      expect(alcazarSig.isHighConfidence, isTrue);

      final alcazarExec = matcher.findBestMatch(
        stockModel: 'Alcazar D',
        stockVariant: 'Alcazar 1.5 MT Executive 7S',
        catalog: catalog,
      );
      expect(alcazarExec.bestMatch?.variant, 'Executive 7S');
      expect(alcazarExec.bestMatch?.fuelType, 'DIESEL');

      final auraCng = matcher.findBestMatch(
        stockModel: 'AURA CNG',
        stockVariant: 'AURA 1.2MT CNG S',
        catalog: catalog,
      );
      expect(auraCng.bestMatch?.variant, 'S CNG');
      expect(auraCng.bestMatch?.fuelType, 'CNG');

      final auraPetrol = matcher.findBestMatch(
        stockModel: 'AURA P',
        stockVariant: 'AURA 1.2MT Kappa SX',
        catalog: catalog,
      );
      expect(auraPetrol.bestMatch?.variant, 'SX');
      expect(auraPetrol.bestMatch?.fuelType, 'PETROL');

      final bayon = matcher.findBestMatch(
        stockModel: 'BAYON',
        stockVariant: 'Bayon 1.5 MPi iVT HX10',
        catalog: catalog,
      );
      expect(bayon.bestMatch?.variant, 'HX10 iVT');
    });

    test('variantsForCarModelQuery returns all Creta variants for Creta query',
        () {
      final variants = matcher.variantsForCarModelQuery('Creta', catalog);
      expect(variants.length, 2);
      expect(variants.any((v) => v.variant == '1.5 King AT'), isTrue);
      expect(
        variants.any((v) => v.variant == '1.5 SX MT Summer Edition'),
        isTrue,
      );
    });
  });

  group('SQLite v5 persistence & saved table format', () {
    test('persists fastag, extraRows, saved table format, and upserts price list items',
        () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.windows;
      sqfliteFfiInit();
      databaseFactory = databaseFactoryFfi;
      SharedPreferences.setMockInitialValues({});
      final dbHelper = DatabaseHelper.forTesting(path: inMemoryDatabasePath);
      final quoteRepo = QuotationRepository(
        databaseHelper: dbHelper,
        usePrefsStorage: false,
      );
      final priceRepo = PriceListRepository(
        databaseHelper: dbHelper,
        usePrefsStorage: false,
      );

      try {
        final savedQuote = await quoteRepo.saveQuotation(
          CarQuotation(
            carModel: 'New Creta',
            variant: '1.5 King AT',
            color: 'Atlas White',
            exShowroom: 1983300,
            insurance: 112780,
            rto: 88999,
            mTax: 38983,
            accessories: 21990,
            sot: 15699,
            extendedWarranty: 24897,
            fastag: 850,
            tcsPercentage: 1,
            extraRows: const [
              QuotationExtraRow(
                label: 'HSRP Charges',
                amount: 1500,
                isSubtraction: false,
                rowColor: 0xFFFFF59D,
              ),
              QuotationExtraRow(
                label: 'Exchange Bonus',
                amount: 20000,
                isSubtraction: true,
                rowColor: 0xFFC8E6C9,
              ),
            ],
            createdAt: DateTime(2026, 12, 12, 10, 0),
          ),
        );

        expect(savedQuote.onRoadPrice.round(), 2307331 + 1500 - 20000);

        final loadedQuotes = await quoteRepo.getAllQuotations();
        expect(loadedQuotes.length, 1);
        expect(loadedQuotes.first.carModel, 'New Creta');
        expect(loadedQuotes.first.variant, '1.5 King AT');
        expect(loadedQuotes.first.fastag, 850);
        expect(loadedQuotes.first.extraRows.length, 2);
        expect(loadedQuotes.first.extraRows.first.label, 'HSRP Charges');
        expect(loadedQuotes.first.extraRows.first.amount, 1500);
        expect(loadedQuotes.first.extraRows.first.isSubtraction, isFalse);
        expect(loadedQuotes.first.extraRows.first.rowColor, 0xFFFFF59D);
        expect(loadedQuotes.first.extraRows[1].label, 'Exchange Bonus');
        expect(loadedQuotes.first.extraRows[1].amount, 20000);
        expect(loadedQuotes.first.extraRows[1].isSubtraction, isTrue);
        expect(loadedQuotes.first.extraRows[1].rowColor, 0xFFC8E6C9);

        await quoteRepo.saveTableFormat(const [
          QuotationExtraRow(
            label: 'HSRP Charges',
            amount: 1500,
            isSubtraction: false,
            rowColor: 0xFFFFF59D,
          ),
          QuotationExtraRow(
            label: 'Exchange Bonus',
            amount: 20000,
            isSubtraction: true,
            rowColor: 0xFFC8E6C9,
          ),
        ]);
        final loadedFormat = await quoteRepo.getSavedTableFormat();
        expect(loadedFormat.length, 2);
        expect(loadedFormat.first.label, 'HSRP Charges');
        expect(loadedFormat.first.rowColor, 0xFFFFF59D);
        expect(loadedFormat[1].isSubtraction, isTrue);
        expect(loadedFormat[1].rowColor, 0xFFC8E6C9);

        await priceRepo.upsertPriceListItems([
          const PriceListItem(
            sourceFile: 'CRETA.xlsx',
            model: 'New Creta',
            variant: '1.5 E MT',
            fuelType: 'PETROL',
            exShowroom: 1095700,
            fastag: 850,
            onRoadPrice: 1300845,
          ),
        ]);
        final storedPrices = await priceRepo.getAllPriceListItems();
        expect(storedPrices.length, 1);
        expect(storedPrices.first.variant, '1.5 E MT');

        await dbHelper.close();
      } finally {
        debugDefaultTargetPlatformOverride = null;
      }
    });
  });
}
