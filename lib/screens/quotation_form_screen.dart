import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../bloc/price_list/price_list_bloc.dart';
import '../bloc/quotation_form/quotation_form_bloc.dart';
import '../bloc/quotation_form/quotation_form_event.dart';
import '../bloc/quotation_form/quotation_form_state.dart';
import '../bloc/quotation_history/quotation_history_bloc.dart';
import '../bloc/quotation_history/quotation_history_event.dart';
import '../models/car_quotation.dart';
import '../models/price_list_item.dart';
import '../services/pdf_generator_service.dart';
import '../services/price_matcher_service.dart';
import '../services/share_service.dart';
import '../widgets/quotation_preview_table.dart';
import 'quotation_history_screen.dart';

class QuotationFormScreen extends StatefulWidget {
  const QuotationFormScreen({super.key, this._shareService});

  final ShareService? _shareService;

  @override
  State<QuotationFormScreen> createState() => _QuotationFormScreenState();
}

class _QuotationFormScreenState extends State<QuotationFormScreen> {
  final _previewBoundaryKey = GlobalKey();
  final PriceMatcherService _priceMatcher = const PriceMatcherService();
  late final ShareService _shareService;

  late final TextEditingController _carModelCtrl;
  late final TextEditingController _variantCtrl;
  late final TextEditingController _colorCtrl;
  late final TextEditingController _exShowroomCtrl;
  late final TextEditingController _insuranceCtrl;
  late final TextEditingController _rtoCtrl;
  late final TextEditingController _mTaxCtrl;
  late final TextEditingController _accessoriesCtrl;
  late final TextEditingController _sotCtrl;
  late final TextEditingController _extWarrantyCtrl;
  late final TextEditingController _fastagCtrl;
  late final TextEditingController _tcsPercentCtrl;
  late final TextEditingController _discountCtrl;

  late final FocusNode _carModelFocus;
  late final FocusNode _variantFocus;
  late final FocusNode _colorFocus;
  late final FocusNode _exShowroomFocus;
  late final FocusNode _insuranceFocus;
  late final FocusNode _rtoFocus;
  late final FocusNode _mTaxFocus;
  late final FocusNode _accessoriesFocus;
  late final FocusNode _sotFocus;
  late final FocusNode _extWarrantyFocus;
  late final FocusNode _fastagFocus;
  late final FocusNode _tcsPercentFocus;
  late final FocusNode _discountFocus;

  final List<TextEditingController> _extraLabelCtrls = [];
  final List<TextEditingController> _extraAmountCtrls = [];
  final List<FocusNode> _extraLabelFocusNodes = [];
  final List<FocusNode> _extraAmountFocusNodes = [];

  int _lastSyncedVersion = -1;

  @override
  void initState() {
    super.initState();
    _shareService = widget._shareService ?? ShareService();
    _carModelCtrl = TextEditingController();
    _variantCtrl = TextEditingController();
    _colorCtrl = TextEditingController();
    _exShowroomCtrl = TextEditingController();
    _insuranceCtrl = TextEditingController();
    _rtoCtrl = TextEditingController();
    _mTaxCtrl = TextEditingController();
    _accessoriesCtrl = TextEditingController();
    _sotCtrl = TextEditingController();
    _extWarrantyCtrl = TextEditingController();
    _fastagCtrl = TextEditingController();
    _tcsPercentCtrl = TextEditingController();
    _discountCtrl = TextEditingController();

    _carModelFocus = FocusNode();
    _variantFocus = FocusNode();
    _colorFocus = FocusNode();
    _exShowroomFocus = FocusNode();
    _insuranceFocus = FocusNode();
    _rtoFocus = FocusNode();
    _mTaxFocus = FocusNode();
    _accessoriesFocus = FocusNode();
    _sotFocus = FocusNode();
    _extWarrantyFocus = FocusNode();
    _fastagFocus = FocusNode();
    _tcsPercentFocus = FocusNode();
    _discountFocus = FocusNode();

    final initialState = context.read<QuotationFormBloc>().state;
    _syncControllers(initialState);
  }

  @override
  void dispose() {
    _carModelCtrl.dispose();
    _variantCtrl.dispose();
    _colorCtrl.dispose();
    _exShowroomCtrl.dispose();
    _insuranceCtrl.dispose();
    _rtoCtrl.dispose();
    _mTaxCtrl.dispose();
    _accessoriesCtrl.dispose();
    _sotCtrl.dispose();
    _extWarrantyCtrl.dispose();
    _fastagCtrl.dispose();
    _tcsPercentCtrl.dispose();
    _discountCtrl.dispose();

    _carModelFocus.dispose();
    _variantFocus.dispose();
    _colorFocus.dispose();
    _exShowroomFocus.dispose();
    _insuranceFocus.dispose();
    _rtoFocus.dispose();
    _mTaxFocus.dispose();
    _accessoriesFocus.dispose();
    _sotFocus.dispose();
    _extWarrantyFocus.dispose();
    _fastagFocus.dispose();
    _tcsPercentFocus.dispose();
    _discountFocus.dispose();

    for (final c in _extraLabelCtrls) {
      c.dispose();
    }
    for (final c in _extraAmountCtrls) {
      c.dispose();
    }
    for (final f in _extraLabelFocusNodes) {
      f.dispose();
    }
    for (final f in _extraAmountFocusNodes) {
      f.dispose();
    }
    super.dispose();
  }

  void _syncControllers(QuotationFormState state) {
    _lastSyncedVersion = state.prefillVersion;
    _carModelCtrl.text = state.carModel;
    _variantCtrl.text = state.variant;
    _colorCtrl.text = state.color;
    _exShowroomCtrl.text = _formatInputNumber(state.exShowroom);
    _insuranceCtrl.text = _formatInputNumber(state.insurance);
    _rtoCtrl.text = _formatInputNumber(state.rto);
    _mTaxCtrl.text = _formatInputNumber(state.mTax);
    _accessoriesCtrl.text = _formatInputNumber(state.accessories);
    _sotCtrl.text = _formatInputNumber(state.sot);
    _extWarrantyCtrl.text = _formatInputNumber(state.extendedWarranty);
    _fastagCtrl.text = _formatInputNumber(state.fastag);
    _tcsPercentCtrl.text = _formatInputNumber(state.tcsPercentage);
    _discountCtrl.text = _formatInputNumber(state.discount);
    _syncExtraRowControllers(state.extraRows);
  }

  void _syncExtraRowControllers(List<QuotationExtraRow> rows) {
    while (_extraLabelCtrls.length > rows.length) {
      _extraLabelCtrls.removeLast().dispose();
      _extraAmountCtrls.removeLast().dispose();
      _extraLabelFocusNodes.removeLast().dispose();
      _extraAmountFocusNodes.removeLast().dispose();
    }
    while (_extraLabelCtrls.length < rows.length) {
      _extraLabelCtrls.add(TextEditingController());
      _extraAmountCtrls.add(TextEditingController());
      _extraLabelFocusNodes.add(FocusNode());
      _extraAmountFocusNodes.add(FocusNode());
    }
    for (var i = 0; i < rows.length; i++) {
      _extraLabelCtrls[i].text = rows[i].label;
      _extraAmountCtrls[i].text = _formatInputNumber(rows[i].amount);
    }
  }

  String _formatInputNumber(double value) {
    if (value == 0) return '';
    if (value % 1 == 0) return value.toInt().toString();
    return value.toString();
  }

  Future<void> _showAddRowDialog(
    BuildContext context,
    QuotationFormBloc bloc,
  ) async {
    final result = await showDialog<QuotationExtraRowAdded>(
      context: context,
      builder: (_) => const _AddExtraRowDialog(),
    );
    if (result != null) {
      bloc.add(result);
    }
  }

  Future<int?> _pickRowColor(BuildContext context, int? currentColor) {
    return showDialog<int?>(
      context: context,
      builder: (dialogCtx) {
        return AlertDialog(
          title: const Text('Select Row Color'),
          content: _RowColorPalette(
            selectedColor: currentColor,
            onSelected: (colorVal) {
              Navigator.of(dialogCtx).pop(colorVal ?? -1);
            },
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogCtx).pop(),
              child: const Text('Cancel'),
            ),
          ],
        );
      },
    );
  }

  Future<void> _openHistory() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => BlocProvider.value(
          value: context.read<QuotationHistoryBloc>(),
          child: QuotationHistoryScreen(
            onSelectQuotation: (quotation) {
              context.read<QuotationFormBloc>().add(
                QuotationLoadExistingRequested(quotation),
              );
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
                  style: Theme.of(
                    sheetContext,
                  ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 4),
                Text(
                  '${quotation.carModel} (${quotation.color}) • '
                  'Final: ${PdfGeneratorService.formatCurrency(quotation.finalPrice)}',
                  style: Theme.of(sheetContext).textTheme.bodyMedium?.copyWith(
                    color: Theme.of(sheetContext).colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 16),
                ListTile(
                  leading: const CircleAvatar(
                    backgroundColor: Color(0xFFFCE8E6),
                    child: Icon(Icons.picture_as_pdf, color: Color(0xFFC5221F)),
                  ),
                  title: const Text('Share as PDF'),
                  subtitle: const Text(
                    'Send formatted quotation PDF via WhatsApp or apps',
                  ),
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
                  subtitle: const Text(
                    'Send high-resolution quotation table image',
                  ),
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
        } else if (state.formatMessage != null) {
          ScaffoldMessenger.of(context)
            ..hideCurrentSnackBar()
            ..showSnackBar(SnackBar(content: Text(state.formatMessage!)));
          context.read<QuotationFormBloc>().add(const QuotationStatusCleared());
        } else if (state.status == QuotationFormStatus.saved &&
            state.savedQuotation != null) {
          final saved = state.savedQuotation!;
          context.read<QuotationHistoryBloc>().add(
            const LoadQuotationHistoryEvent(),
          );
          context.read<QuotationFormBloc>().add(const QuotationStatusCleared());
          _showShareBottomSheet(saved);
        }
      },
      builder: (context, state) {
        final bloc = context.read<QuotationFormBloc>();
        final theme = Theme.of(context);
        final priceState = context.watch<PriceListBloc>().state;
        final matchingVariants = _priceMatcher.variantsForCarModelQuery(
          state.carModel.trim().isNotEmpty
              ? '${state.carModel} ${state.variant}'.trim()
              : state.variant,
          priceState.items,
        );
        if (_extraLabelCtrls.length != state.extraRows.length) {
          _syncExtraRowControllers(state.extraRows);
        }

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
                          hintText: 'e.g., Creta, Aura, Venue, Alcazar',
                          border: OutlineInputBorder(),
                        ),
                        onChanged: (v) => bloc.add(QuotationCarModelChanged(v)),
                        onSubmitted: (_) => _variantFocus.requestFocus(),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: _variantCtrl,
                        focusNode: _variantFocus,
                        textInputAction: TextInputAction.next,
                        textCapitalization: TextCapitalization.words,
                        decoration: const InputDecoration(
                          labelText: 'Variant',
                          hintText: 'e.g., 1.5 MPi MT S(O)',
                          border: OutlineInputBorder(),
                        ),
                        onChanged: (v) => bloc.add(QuotationVariantChanged(v)),
                        onSubmitted: (_) => _colorFocus.requestFocus(),
                      ),
                      if (matchingVariants.isNotEmpty) ...[
                        const SizedBox(height: 12),
                        DropdownButtonFormField<PriceListItem>(
                          key: ValueKey(
                            'variant_${state.prefillVersion}_${state.selectedPriceItem?.model}_${state.selectedPriceItem?.variant}_${matchingVariants.length}',
                          ),
                          initialValue:
                              matchingVariants.contains(state.selectedPriceItem)
                              ? state.selectedPriceItem
                              : null,
                          isExpanded: true,
                          decoration: InputDecoration(
                            labelText:
                                'Price List Variants (${matchingVariants.length})',
                            hintText: 'Select variant to load prices',
                            prefixIcon: const Icon(Icons.price_check_outlined),
                            border: const OutlineInputBorder(),
                            isDense: true,
                          ),
                          items: matchingVariants.map((item) {
                            final fuelSuffix = item.fuelType.isNotEmpty
                                ? ' • ${item.fuelType}'
                                : '';
                            return DropdownMenuItem<PriceListItem>(
                              value: item,
                              child: Text(
                                '${item.model} - ${item.variant}$fuelSuffix (${PdfGeneratorService.formatCurrency(item.exShowroom)})',
                                overflow: TextOverflow.ellipsis,
                              ),
                            );
                          }).toList(),
                          onChanged: (item) {
                            if (item != null) {
                              bloc.add(
                                QuotationApplyPriceListItemRequested(item),
                              );
                            }
                          },
                        ),
                      ],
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
                              onChanged: (v) =>
                                  bloc.add(QuotationRtoChanged(v)),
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
                              onChanged: (v) =>
                                  bloc.add(QuotationSotChanged(v)),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: _AmountField(
                              controller: _extWarrantyCtrl,
                              focusNode: _extWarrantyFocus,
                              nextFocusNode: _fastagFocus,
                              label: 'Extended Warranty',
                              onChanged: (v) =>
                                  bloc.add(QuotationExtendedWarrantyChanged(v)),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: _AmountField(
                              controller: _fastagCtrl,
                              focusNode: _fastagFocus,
                              nextFocusNode: _tcsPercentFocus,
                              label: 'Fastag',
                              onChanged: (v) =>
                                  bloc.add(QuotationFastagChanged(v)),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: _AmountField(
                              controller: _tcsPercentCtrl,
                              focusNode: _tcsPercentFocus,
                              nextFocusNode: _extraLabelFocusNodes.isNotEmpty
                                  ? _extraLabelFocusNodes.first
                                  : _discountFocus,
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
                        ],
                      ),
                      const SizedBox(height: 14),
                      const Divider(height: 1),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Icon(
                            Icons.table_rows_outlined,
                            size: 18,
                            color: theme.colorScheme.primary,
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              'Custom Table Rows',
                              style: theme.textTheme.labelLarge?.copyWith(
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                          OutlinedButton.icon(
                            onPressed: () => _showAddRowDialog(context, bloc),
                            style: OutlinedButton.styleFrom(
                              visualDensity: VisualDensity.compact,
                            ),
                            icon: const Icon(Icons.add, size: 16),
                            label: const Text('Add Row'),
                          ),
                          const SizedBox(width: 6),
                          FilledButton.tonalIcon(
                            onPressed: () => bloc.add(
                              const QuotationSaveTableFormatRequested(),
                            ),
                            style: FilledButton.styleFrom(
                              visualDensity: VisualDensity.compact,
                            ),
                            icon: Icon(
                              state.isFormatModified
                                  ? Icons.save_outlined
                                  : Icons.check_circle_outline,
                              size: 16,
                            ),
                            label: Text(
                              state.isFormatModified
                                  ? 'Save Format'
                                  : 'Format Saved',
                            ),
                          ),
                        ],
                      ),
                      if (state.extraRows.isNotEmpty) ...[
                        const SizedBox(height: 10),
                        for (var i = 0; i < state.extraRows.length; i++) ...[
                          Container(
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color: state.extraRows[i].rowColor != null
                                  ? Color(state.extraRows[i].rowColor!)
                                      .withValues(alpha: 0.45)
                                  : theme.colorScheme.surfaceContainerLow,
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                color: theme.colorScheme.outlineVariant,
                              ),
                            ),
                            child: Column(
                              children: [
                                Row(
                                  children: [
                                    Expanded(
                                      flex: 3,
                                      child: TextField(
                                        controller: _extraLabelCtrls[i],
                                        focusNode: _extraLabelFocusNodes[i],
                                        textInputAction: TextInputAction.next,
                                        textCapitalization:
                                            TextCapitalization.words,
                                        decoration: const InputDecoration(
                                          labelText: 'Row Label',
                                          border: OutlineInputBorder(),
                                          isDense: true,
                                          fillColor: Colors.white,
                                          filled: true,
                                        ),
                                        onChanged: (label) => bloc.add(
                                          QuotationExtraRowUpdated(
                                            index: i,
                                            label: label,
                                            amountRaw: _extraAmountCtrls[i].text,
                                          ),
                                        ),
                                        onSubmitted: (_) =>
                                            _extraAmountFocusNodes[i]
                                                .requestFocus(),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      flex: 2,
                                      child: _AmountField(
                                        controller: _extraAmountCtrls[i],
                                        focusNode: _extraAmountFocusNodes[i],
                                        nextFocusNode:
                                            i + 1 < _extraLabelFocusNodes.length
                                            ? _extraLabelFocusNodes[i + 1]
                                            : _discountFocus,
                                        label: 'Amount',
                                        onChanged: (amt) => bloc.add(
                                          QuotationExtraRowUpdated(
                                            index: i,
                                            label: _extraLabelCtrls[i].text,
                                            amountRaw: amt,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 6),
                                Row(
                                  children: [
                                    ActionChip(
                                      visualDensity: VisualDensity.compact,
                                      avatar: Icon(
                                        state.extraRows[i].isSubtraction
                                            ? Icons.remove_circle_outline
                                            : Icons.add_circle_outline,
                                        size: 16,
                                        color: state.extraRows[i].isSubtraction
                                            ? const Color(0xFFC5221F)
                                            : const Color(0xFF137333),
                                      ),
                                      label: Text(
                                        state.extraRows[i].isSubtraction
                                            ? 'Subtract (-)'
                                            : 'Add (+)',
                                        style: TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w600,
                                          color: state.extraRows[i].isSubtraction
                                              ? const Color(0xFFC5221F)
                                              : const Color(0xFF137333),
                                        ),
                                      ),
                                      onPressed: () {
                                        bloc.add(
                                          QuotationExtraRowUpdated(
                                            index: i,
                                            label: _extraLabelCtrls[i].text,
                                            amountRaw: _extraAmountCtrls[i].text,
                                            isSubtraction:
                                                !state.extraRows[i].isSubtraction,
                                          ),
                                        );
                                      },
                                    ),
                                    const SizedBox(width: 8),
                                    ActionChip(
                                      visualDensity: VisualDensity.compact,
                                      avatar: Container(
                                        width: 14,
                                        height: 14,
                                        decoration: BoxDecoration(
                                          color: Color(
                                            state.extraRows[i].rowColor ??
                                                0xFFFFFFFF,
                                          ),
                                          shape: BoxShape.circle,
                                          border: Border.all(
                                            color: Colors.black54,
                                          ),
                                        ),
                                      ),
                                      label: const Text(
                                        'Row Color',
                                        style: TextStyle(fontSize: 12),
                                      ),
                                      onPressed: () async {
                                        final chosen = await _pickRowColor(
                                          context,
                                          state.extraRows[i].rowColor,
                                        );
                                        if (chosen == null) return;
                                        bloc.add(
                                          QuotationExtraRowUpdated(
                                            index: i,
                                            label: _extraLabelCtrls[i].text,
                                            amountRaw: _extraAmountCtrls[i].text,
                                            rowColor: chosen == -1 ? null : chosen,
                                            clearRowColor: chosen == -1,
                                          ),
                                        );
                                      },
                                    ),
                                    const Spacer(),
                                    IconButton(
                                      tooltip: 'Remove Row',
                                      visualDensity: VisualDensity.compact,
                                      onPressed: () =>
                                          bloc.add(QuotationExtraRowRemoved(i)),
                                      icon: Icon(
                                        Icons.delete_outline,
                                        color: theme.colorScheme.error,
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 8),
                        ],
                      ],
                      const SizedBox(height: 12),
                      _AmountField(
                        controller: _discountCtrl,
                        focusNode: _discountFocus,
                        textInputAction: TextInputAction.done,
                        label: 'Discount',
                        onChanged: (v) => bloc.add(QuotationDiscountChanged(v)),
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
                      variant: state.variant,
                      color: state.color,
                      exShowroom: state.exShowroom,
                      insurance: state.insurance,
                      rto: state.rto,
                      mTax: state.mTax,
                      accessories: state.accessories,
                      sot: state.sot,
                      extendedWarranty: state.extendedWarranty,
                      fastag: state.fastag,
                      tcsPercentage: state.tcsPercentage,
                      tcsAmount: state.tcsAmount,
                      extraRows: state.extraRows,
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

const List<({int? colorValue, String name})> _kRowColorOptions = [
  (colorValue: null, name: 'White'),
  (colorValue: 0xFFFFF59D, name: 'Yellow'),
  (colorValue: 0xFFC8E6C9, name: 'Green'),
  (colorValue: 0xFFBBDEFB, name: 'Blue'),
  (colorValue: 0xFFFFE0B2, name: 'Amber'),
  (colorValue: 0xFFFFCDD2, name: 'Rose'),
  (colorValue: 0xFFE1BEE7, name: 'Purple'),
  (colorValue: 0xFFECEFF1, name: 'Grey'),
];

class _RowColorPalette extends StatelessWidget {
  const _RowColorPalette({
    required this.selectedColor,
    required this.onSelected,
  });

  final int? selectedColor;
  final ValueChanged<int?> onSelected;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Wrap(
      spacing: 10,
      runSpacing: 10,
      children: _kRowColorOptions.map((option) {
        final isSelected = option.colorValue == selectedColor;
        final bg = Color(option.colorValue ?? 0xFFFFFFFF);
        return InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: () => onSelected(option.colorValue),
          child: Tooltip(
            message: option.name,
            child: Container(
              width: 32,
              height: 32,
              decoration: BoxDecoration(
                color: bg,
                shape: BoxShape.circle,
                border: Border.all(
                  color: isSelected
                      ? theme.colorScheme.primary
                      : Colors.black38,
                  width: isSelected ? 2.5 : 1,
                ),
              ),
              child: isSelected
                  ? Icon(
                      Icons.check,
                      size: 16,
                      color: theme.colorScheme.primary,
                    )
                  : null,
            ),
          ),
        );
      }).toList(),
    );
  }
}

class _AddExtraRowDialog extends StatefulWidget {
  const _AddExtraRowDialog();

  @override
  State<_AddExtraRowDialog> createState() => _AddExtraRowDialogState();
}

class _AddExtraRowDialogState extends State<_AddExtraRowDialog> {
  final _labelCtrl = TextEditingController();
  final _amountCtrl = TextEditingController();
  bool _isSubtraction = false;
  int? _rowColor;
  bool _saveToFormat = true;

  @override
  void dispose() {
    _labelCtrl.dispose();
    _amountCtrl.dispose();
    super.dispose();
  }

  void _submit() {
    final label = _labelCtrl.text.trim();
    if (label.isEmpty) return;
    final parsedAmount =
        double.tryParse(_amountCtrl.text.replaceAll(',', '').trim()) ?? 0;
    Navigator.of(context).pop(
      QuotationExtraRowAdded(
        label: label,
        amount: parsedAmount,
        isSubtraction: _isSubtraction,
        rowColor: _rowColor,
        saveToFormat: _saveToFormat,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Add Quotation Row'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(
              controller: _labelCtrl,
              autofocus: true,
              textCapitalization: TextCapitalization.words,
              textInputAction: TextInputAction.next,
              decoration: const InputDecoration(
                labelText: 'Row Label *',
                hintText: 'e.g., Handling Charges / Exchange Bonus',
                border: OutlineInputBorder(),
                isDense: true,
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _amountCtrl,
              keyboardType: TextInputType.number,
              inputFormatters: [
                FilteringTextInputFormatter.allow(RegExp(r'[0-9.]')),
              ],
              textInputAction: TextInputAction.done,
              onSubmitted: (_) => _submit(),
              decoration: const InputDecoration(
                labelText: 'Amount',
                prefixText: 'Rs. ',
                border: OutlineInputBorder(),
                isDense: true,
              ),
            ),
            const SizedBox(height: 12),
            SegmentedButton<bool>(
              segments: const [
                ButtonSegment<bool>(
                  value: false,
                  icon: Icon(Icons.add, size: 16),
                  label: Text('Add (+)'),
                ),
                ButtonSegment<bool>(
                  value: true,
                  icon: Icon(Icons.remove, size: 16),
                  label: Text('Subtract (-)'),
                ),
              ],
              selected: {_isSubtraction},
              onSelectionChanged: (sel) {
                setState(() {
                  _isSubtraction = sel.first;
                });
              },
            ),
            const SizedBox(height: 12),
            const Text(
              'Row Color',
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 8),
            _RowColorPalette(
              selectedColor: _rowColor,
              onSelected: (c) {
                setState(() {
                  _rowColor = c;
                });
              },
            ),
            const SizedBox(height: 8),
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              controlAffinity: ListTileControlAffinity.leading,
              value: _saveToFormat,
              title: const Text(
                'Maintain this row in saved table format',
                style: TextStyle(fontSize: 13),
              ),
              onChanged: (v) {
                setState(() {
                  _saveToFormat = v ?? true;
                });
              },
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(onPressed: _submit, child: const Text('Add Row')),
      ],
    );
  }
}
