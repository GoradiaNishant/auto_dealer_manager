import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../bloc/quotation_form/quotation_form_bloc.dart';
import '../bloc/quotation_form/quotation_form_event.dart';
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

  void _handleCreateQuotationFromStock(String carModel, String color) {
    context.read<QuotationFormBloc>().add(
          QuotationPrefillRequested(
            carModel: carModel,
            color: color,
          ),
        );
    setState(() {
      _currentIndex = 0;
    });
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
