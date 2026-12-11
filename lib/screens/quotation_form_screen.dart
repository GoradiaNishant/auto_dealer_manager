import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../bloc/quotation_form/quotation_form_bloc.dart';
import '../bloc/quotation_form/quotation_form_event.dart';
import '../bloc/quotation_form/quotation_form_state.dart';
import '../bloc/quotation_history/quotation_history_bloc.dart';
import '../bloc/quotation_history/quotation_history_event.dart';
import '../models/car_quotation.dart';
import '../services/pdf_generator_service.dart';
import '../services/share_service.dart';
import '../widgets/quotation_preview_table.dart';
import 'quotation_history_screen.dart';

class QuotationFormScreen extends StatefulWidget {
  const QuotationFormScreen({
    super.key,
    this._shareService,
  });

  final ShareService? _shareService;

  @override
  State<QuotationFormScreen> createState() => _QuotationFormScreenState();
}

class _QuotationFormScreenState extends State<QuotationFormScreen> {
  final _previewBoundaryKey = GlobalKey();
  late final ShareService _shareService;

  late final TextEditingController _carModelCtrl;
  late final TextEditingController _colorCtrl;
  late final TextEditingController _exShowroomCtrl;
  late final TextEditingController _insuranceCtrl;
  late final TextEditingController _rtoCtrl;
  late final TextEditingController _mTaxCtrl;
  late final TextEditingController _accessoriesCtrl;
  late final TextEditingController _sotCtrl;
  late final TextEditingController _extWarrantyCtrl;
  late final TextEditingController _tcsPercentCtrl;
  late final TextEditingController _discountCtrl;

  late final FocusNode _carModelFocus;
  late final FocusNode _colorFocus;
  late final FocusNode _exShowroomFocus;
  late final FocusNode _insuranceFocus;
  late final FocusNode _rtoFocus;
  late final FocusNode _mTaxFocus;
  late final FocusNode _accessoriesFocus;
  late final FocusNode _sotFocus;
  late final FocusNode _extWarrantyFocus;
  late final FocusNode _tcsPercentFocus;
  late final FocusNode _discountFocus;

  int _lastSyncedVersion = -1;

  @override
  void initState() {
    super.initState();
    _shareService = widget._shareService ?? ShareService();
    _carModelCtrl = TextEditingController();
    _colorCtrl = TextEditingController();
    _exShowroomCtrl = TextEditingController();
    _insuranceCtrl = TextEditingController();
    _rtoCtrl = TextEditingController();
    _mTaxCtrl = TextEditingController();
    _accessoriesCtrl = TextEditingController();
    _sotCtrl = TextEditingController();
    _extWarrantyCtrl = TextEditingController();
    _tcsPercentCtrl = TextEditingController();
    _discountCtrl = TextEditingController();

    _carModelFocus = FocusNode();
    _colorFocus = FocusNode();
    _exShowroomFocus = FocusNode();
    _insuranceFocus = FocusNode();
    _rtoFocus = FocusNode();
    _mTaxFocus = FocusNode();
    _accessoriesFocus = FocusNode();
    _sotFocus = FocusNode();
    _extWarrantyFocus = FocusNode();
    _tcsPercentFocus = FocusNode();
    _discountFocus = FocusNode();

    final initialState = context.read<QuotationFormBloc>().state;
    _syncControllers(initialState);
  }

  @override
  void dispose() {
    _carModelCtrl.dispose();
    _colorCtrl.dispose();
    _exShowroomCtrl.dispose();
    _insuranceCtrl.dispose();
    _rtoCtrl.dispose();
    _mTaxCtrl.dispose();
    _accessoriesCtrl.dispose();
    _sotCtrl.dispose();
    _extWarrantyCtrl.dispose();
    _tcsPercentCtrl.dispose();
    _discountCtrl.dispose();

    _carModelFocus.dispose();
    _colorFocus.dispose();
    _exShowroomFocus.dispose();
    _insuranceFocus.dispose();
    _rtoFocus.dispose();
    _mTaxFocus.dispose();
    _accessoriesFocus.dispose();
    _sotFocus.dispose();
    _extWarrantyFocus.dispose();
    _tcsPercentFocus.dispose();
    _discountFocus.dispose();
    super.dispose();
  }

  void _syncControllers(QuotationFormState state) {
    _lastSyncedVersion = state.prefillVersion;
    _carModelCtrl.text = state.carModel;
    _colorCtrl.text = state.color;
    _exShowroomCtrl.text = _formatInputNumber(state.exShowroom);
    _insuranceCtrl.text = _formatInputNumber(state.insurance);
    _rtoCtrl.text = _formatInputNumber(state.rto);
    _mTaxCtrl.text = _formatInputNumber(state.mTax);
    _accessoriesCtrl.text = _formatInputNumber(state.accessories);
    _sotCtrl.text = _formatInputNumber(state.sot);
    _extWarrantyCtrl.text = _formatInputNumber(state.extendedWarranty);
    _tcsPercentCtrl.text = _formatInputNumber(state.tcsPercentage);
    _discountCtrl.text = _formatInputNumber(state.discount);
  }

  String _formatInputNumber(double value) {
    if (value == 0) return '';
    if (value % 1 == 0) return value.toInt().toString();
    return value.toString();
  }

  Future<void> _openHistory() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => BlocProvider.value(
          value: context.read<QuotationHistoryBloc>(),
          child: QuotationHistoryScreen(
            onSelectQuotation: (quotation) {
              context
                  .read<QuotationFormBloc>()
                  .add(QuotationLoadExistingRequested(quotation));
            },
            shareService: _shareService,
          ),
        ),
      ),
    );
  }

  Future<void> _showShareBottomSheet(CarQuotation quotation) async {
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Quotation Saved!',
                  style: Theme.of(sheetContext).textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                ),
                const SizedBox(height: 4),
                Text(
                  '${quotation.carModel} (${quotation.color}) • '
                  'Final: ${PdfGeneratorService.formatCurrency(quotation.finalPrice)}',
                  style: Theme.of(sheetContext).textTheme.bodyMedium?.copyWith(
                        color: Theme.of(sheetContext)
                            .colorScheme
                            .onSurfaceVariant,
                      ),
                ),
                const SizedBox(height: 16),
                ListTile(
                  leading: const CircleAvatar(
                    backgroundColor: Color(0xFFFCE8E6),
                    child: Icon(Icons.picture_as_pdf, color: Color(0xFFC5221F)),
                  ),
                  title: const Text('Share as PDF'),
                  subtitle: const Text('Send formatted quotation PDF via WhatsApp or apps'),
                  trailing: const Icon(Icons.chevron_right),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  onTap: () async {
                    Navigator.of(sheetContext).pop();
                    await _runShareAction(
                      () => _shareService.shareQuotationPdf(quotation),
                    );
                  },
                ),
                const SizedBox(height: 8),
                ListTile(
                  leading: const CircleAvatar(
                    backgroundColor: Color(0xFFE6F4EA),
                    child: Icon(Icons.image, color: Color(0xFF137333)),
                  ),
                  title: const Text('Share as PNG Image'),
                  subtitle: const Text('Send high-resolution quotation table image'),
                  trailing: const Icon(Icons.chevron_right),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  onTap: () async {
                    Navigator.of(sheetContext).pop();
                    await _runShareAction(
                      () => _shareService.shareQuotationImage(
                        repaintBoundaryKey: _previewBoundaryKey,
                        quotation: quotation,
                      ),
                    );
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _runShareAction(Future<void> Function() action) async {
    try {
      await action();
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Could not share quotation: $error'),
          backgroundColor: Theme.of(context).colorScheme.error,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<QuotationFormBloc, QuotationFormState>(
      listener: (context, state) {
        if (state.prefillVersion != _lastSyncedVersion) {
          _syncControllers(state);
        }

        if (state.status == QuotationFormStatus.failure &&
            state.errorMessage != null) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(state.errorMessage!),
              backgroundColor: Theme.of(context).colorScheme.error,
            ),
          );
          context.read<QuotationFormBloc>().add(const QuotationStatusCleared());
        } else if (state.status == QuotationFormStatus.saved &&
            state.savedQuotation != null) {
          final saved = state.savedQuotation!;
          context
              .read<QuotationHistoryBloc>()
              .add(const LoadQuotationHistoryEvent());
          context.read<QuotationFormBloc>().add(const QuotationStatusCleared());
          _showShareBottomSheet(saved);
        }
      },
      builder: (context, state) {
        final bloc = context.read<QuotationFormBloc>();
        final theme = Theme.of(context);

        return Scaffold(
          appBar: AppBar(
            title: const Text('Car Quotation'),
            actions: [
              IconButton(
                tooltip: 'New / Reset Form',
                icon: const Icon(Icons.refresh),
                onPressed: () {
                  bloc.add(const QuotationResetRequested());
                },
              ),
              IconButton(
                tooltip: 'Quotation History',
                icon: const Icon(Icons.history),
                onPressed: _openHistory,
              ),
            ],
          ),
          body: LayoutBuilder(
            builder: (context, constraints) {
              final isWide = constraints.maxWidth >= 860;

              final formContent = Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _SectionCard(
                    title: 'Vehicle Details',
                    icon: Icons.directions_car_outlined,
                    children: [
                      TextField(
                        controller: _carModelCtrl,
                        focusNode: _carModelFocus,
                        textInputAction: TextInputAction.next,
                        textCapitalization: TextCapitalization.characters,
                        decoration: const InputDecoration(
                          labelText: 'Car Model *',
                          hintText: 'e.g., EXTER HX6 Dual Cng',
                          border: OutlineInputBorder(),
                        ),
                        onChanged: (v) => bloc.add(QuotationCarModelChanged(v)),
                        onSubmitted: (_) => _colorFocus.requestFocus(),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: _colorCtrl,
                        focusNode: _colorFocus,
                        textInputAction: TextInputAction.next,
                        textCapitalization: TextCapitalization.words,
                        decoration: const InputDecoration(
                          labelText: 'Color',
                          hintText: 'e.g., White',
                          border: OutlineInputBorder(),
                        ),
                        onChanged: (v) => bloc.add(QuotationColorChanged(v)),
                        onSubmitted: (_) => _exShowroomFocus.requestFocus(),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  _SectionCard(
                    title: 'Pricing Breakdown',
                    icon: Icons.calculate_outlined,
                    children: [
                      _AmountField(
                        controller: _exShowroomCtrl,
                        focusNode: _exShowroomFocus,
                        nextFocusNode: _insuranceFocus,
                        label: 'Ex-Showroom Price *',
                        onChanged: (v) =>
                            bloc.add(QuotationExShowroomChanged(v)),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: _AmountField(
                              controller: _insuranceCtrl,
                              focusNode: _insuranceFocus,
                              nextFocusNode: _rtoFocus,
                              label: 'Insurance',
                              onChanged: (v) =>
                                  bloc.add(QuotationInsuranceChanged(v)),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: _AmountField(
                              controller: _rtoCtrl,
                              focusNode: _rtoFocus,
                              nextFocusNode: _mTaxFocus,
                              label: 'RTO',
                              onChanged: (v) => bloc.add(QuotationRtoChanged(v)),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: _AmountField(
                              controller: _mTaxCtrl,
                              focusNode: _mTaxFocus,
                              nextFocusNode: _accessoriesFocus,
                              label: 'M-Tax',
                              onChanged: (v) =>
                                  bloc.add(QuotationMTaxChanged(v)),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: _AmountField(
                              controller: _accessoriesCtrl,
                              focusNode: _accessoriesFocus,
                              nextFocusNode: _sotFocus,
                              label: 'Accessories',
                              onChanged: (v) =>
                                  bloc.add(QuotationAccessoriesChanged(v)),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: _AmountField(
                              controller: _sotCtrl,
                              focusNode: _sotFocus,
                              nextFocusNode: _extWarrantyFocus,
                              label: 'SOT',
                              onChanged: (v) => bloc.add(QuotationSotChanged(v)),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: _AmountField(
                              controller: _extWarrantyCtrl,
                              focusNode: _extWarrantyFocus,
                              nextFocusNode: _tcsPercentFocus,
                              label: 'Extended Warranty',
                              onChanged: (v) => bloc.add(
                                QuotationExtendedWarrantyChanged(v),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: _AmountField(
                              controller: _tcsPercentCtrl,
                              focusNode: _tcsPercentFocus,
                              nextFocusNode: _discountFocus,
                              label: 'TCS (%)',
                              prefixText: '',
                              suffixText: '%',
                              allowDecimal: true,
                              helperText: state.tcsAmount > 0
                                  ? 'TCS Amt: ${PdfGeneratorService.formatCurrency(state.tcsAmount)}'
                                  : null,
                              onChanged: (v) =>
                                  bloc.add(QuotationTcsPercentageChanged(v)),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: _AmountField(
                              controller: _discountCtrl,
                              focusNode: _discountFocus,
                              textInputAction: TextInputAction.done,
                              label: 'Discount',
                              onChanged: (v) =>
                                  bloc.add(QuotationDiscountChanged(v)),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ],
              );

              final previewSection = Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Live Quotation Preview',
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Card(
                    elevation: 1,
                    clipBehavior: Clip.antiAlias,
                    child: QuotationPreviewTable(
                      repaintBoundaryKey: _previewBoundaryKey,
                      carModel: state.carModel,
                      color: state.color,
                      exShowroom: state.exShowroom,
                      insurance: state.insurance,
                      rto: state.rto,
                      mTax: state.mTax,
                      accessories: state.accessories,
                      sot: state.sot,
                      extendedWarranty: state.extendedWarranty,
                      tcsPercentage: state.tcsPercentage,
                      tcsAmount: state.tcsAmount,
                      onRoadPrice: state.onRoadPrice,
                      discount: state.discount,
                      finalPrice: state.finalPrice,
                    ),
                  ),
                  const SizedBox(height: 16),
                  FilledButton.icon(
                    onPressed: state.status == QuotationFormStatus.saving
                        ? null
                        : () => bloc.add(const QuotationSubmitRequested()),
                    style: FilledButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 16),
                    ),
                    icon: state.status == QuotationFormStatus.saving
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.save_alt),
                    label: Text(
                      state.status == QuotationFormStatus.saving
                          ? 'Saving...'
                          : 'Save & Share Quotation',
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              );

              if (isWide) {
                return SingleChildScrollView(
                  padding: const EdgeInsets.all(16),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(flex: 6, child: formContent),
                      const SizedBox(width: 20),
                      Expanded(flex: 5, child: previewSection),
                    ],
                  ),
                );
              }

              return SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    formContent,
                    const SizedBox(height: 16),
                    previewSection,
                    const SizedBox(height: 16),
                  ],
                ),
              );
            },
          ),
        );
      },
    );
  }
}

class _SectionCard extends StatelessWidget {
  const _SectionCard({
    required this.title,
    required this.icon,
    required this.children,
  });

  final String title;
  final IconData icon;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: theme.colorScheme.outlineVariant),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(icon, size: 20, color: theme.colorScheme.primary),
                const SizedBox(width: 8),
                Text(
                  title,
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            ...children,
          ],
        ),
      ),
    );
  }
}

class _AmountField extends StatelessWidget {
  const _AmountField({
    required this.controller,
    required this.focusNode,
    this.nextFocusNode,
    this.textInputAction = TextInputAction.next,
    required this.label,
    required this.onChanged,
    this.prefixText = 'Rs. ',
    this.suffixText,
    this.helperText,
    this.allowDecimal = false,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final FocusNode? nextFocusNode;
  final TextInputAction textInputAction;
  final String label;
  final ValueChanged<String> onChanged;
  final String prefixText;
  final String? suffixText;
  final String? helperText;
  final bool allowDecimal;

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      focusNode: focusNode,
      textInputAction: textInputAction,
      keyboardType: TextInputType.numberWithOptions(decimal: allowDecimal),
      inputFormatters: [
        FilteringTextInputFormatter.allow(
          allowDecimal ? RegExp(r'[0-9.]') : RegExp(r'[0-9]'),
        ),
      ],
      decoration: InputDecoration(
        labelText: label,
        prefixText: prefixText.isEmpty ? null : prefixText,
        suffixText: suffixText,
        helperText: helperText,
        border: const OutlineInputBorder(),
        isDense: true,
      ),
      onChanged: onChanged,
      onSubmitted: (_) {
        if (nextFocusNode != null) {
          nextFocusNode!.requestFocus();
        } else {
          focusNode.unfocus();
        }
      },
    );
  }
}
