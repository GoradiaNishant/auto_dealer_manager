import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'bloc/quotation_form/quotation_form_bloc.dart';
import 'bloc/quotation_history/quotation_history_bloc.dart';
import 'bloc/quotation_history/quotation_history_event.dart';
import 'bloc/stock/stock_bloc.dart';
import 'bloc/stock/stock_event.dart';
import 'repositories/quotation_repository.dart';
import 'repositories/stock_repository.dart';
import 'screens/main_shell_screen.dart';
import 'services/database_helper.dart';
import 'services/share_service.dart';
import 'services/stock_excel_scanner_service.dart';
import 'services/stock_pdf_parser_service.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  DatabaseHelper.ensureDatabaseFactoryInitialized();

  final quotationRepository = QuotationRepository();
  final stockRepository = StockRepository();
  final stockExcelScannerService = StockExcelScannerService();
  final shareService = ShareService();

  runApp(
    AutoDealerManagerApp(
      quotationRepository: quotationRepository,
      stockRepository: stockRepository,
      stockExcelScannerService: stockExcelScannerService,
      shareService: shareService,
    ),
  );
}

class AutoDealerManagerApp extends StatelessWidget {
  const AutoDealerManagerApp({
    super.key,
    required this.quotationRepository,
    required this.stockRepository,
    this.stockExcelScannerService,
    this.stockPdfParserService,
    this.shareService,
  });

  final QuotationRepository quotationRepository;
  final StockRepository stockRepository;
  final StockExcelScannerService? stockExcelScannerService;
  final StockPdfParserService? stockPdfParserService;
  final ShareService? shareService;

  @override
  Widget build(BuildContext context) {
    return MultiRepositoryProvider(
      providers: [
        RepositoryProvider<QuotationRepository>.value(
          value: quotationRepository,
        ),
        RepositoryProvider<StockRepository>.value(
          value: stockRepository,
        ),
      ],
      child: MultiBlocProvider(
        providers: [
          BlocProvider<QuotationFormBloc>(
            create: (_) => QuotationFormBloc(
              quotationRepository: quotationRepository,
            ),
          ),
          BlocProvider<QuotationHistoryBloc>(
            create: (_) => QuotationHistoryBloc(
              quotationRepository: quotationRepository,
            )..add(const LoadQuotationHistoryEvent()),
          ),
          BlocProvider<StockBloc>(
            create: (_) => StockBloc(
              stockRepository: stockRepository,
              excelScannerService: stockExcelScannerService,
              pdfParserService: stockPdfParserService,
            )..add(const LoadStockFromDbEvent()),
          ),
        ],
        child: MaterialApp(
          title: 'Auto Dealer Manager',
          debugShowCheckedModeBanner: false,
          theme: ThemeData(
            useMaterial3: true,
            colorScheme: ColorScheme.fromSeed(
              seedColor: const Color(0xFF0057B8),
            ),
          ),
          home: MainShellScreen(shareService: shareService),
        ),
      ),
    );
  }
}
