import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';

import '../bloc/quotation_history/quotation_history_bloc.dart';
import '../bloc/quotation_history/quotation_history_event.dart';
import '../bloc/quotation_history/quotation_history_state.dart';
import '../models/car_quotation.dart';
import '../services/pdf_generator_service.dart';
import '../services/share_service.dart';

class QuotationHistoryScreen extends StatelessWidget {
  const QuotationHistoryScreen({
    super.key,
    required this.onSelectQuotation,
    this._shareService,
  });

  final ValueChanged<CarQuotation> onSelectQuotation;
  final ShareService? _shareService;

  @override
  Widget build(BuildContext context) {
    final shareService = _shareService ?? ShareService();
    final dateFmt = DateFormat('dd MMM yyyy, hh:mm a');

    return Scaffold(
      appBar: AppBar(
        title: const Text('Quotation History'),
      ),
      body: BlocBuilder<QuotationHistoryBloc, QuotationHistoryState>(
        builder: (context, state) {
          if (state is QuotationHistoryLoading) {
            return const Center(child: CircularProgressIndicator());
          }
          if (state is QuotationHistoryError) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.error_outline,
                      size: 48,
                      color: Theme.of(context).colorScheme.error,
                    ),
                    const SizedBox(height: 12),
                    Text(state.message, textAlign: TextAlign.center),
                    const SizedBox(height: 16),
                    FilledButton(
                      onPressed: () {
                        context
                            .read<QuotationHistoryBloc>()
                            .add(const LoadQuotationHistoryEvent());
                      },
                      child: const Text('Retry'),
                    ),
                  ],
                ),
              ),
            );
          }

          final quotations = state is QuotationHistoryLoaded
              ? state.quotations
              : const <CarQuotation>[];

          if (quotations.isEmpty) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.receipt_long_outlined,
                      size: 64,
                      color: Theme.of(context).colorScheme.outline,
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'No saved quotations yet',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Saved quotations will appear here for quick editing and sharing.',
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                            color:
                                Theme.of(context).colorScheme.onSurfaceVariant,
                          ),
                    ),
                  ],
                ),
              ),
            );
          }

          return ListView.separated(
            padding: const EdgeInsets.all(16),
            itemCount: quotations.length,
            separatorBuilder: (_, _) => const SizedBox(height: 10),
            itemBuilder: (context, index) {
              final q = quotations[index];
              return Card(
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                  side: BorderSide(
                    color: Theme.of(context).colorScheme.outlineVariant,
                  ),
                ),
                child: ListTile(
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 8,
                  ),
                  title: Text(
                    q.fullModelName,
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                  subtitle: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const SizedBox(height: 2),
                      Text('Color: ${q.color}'),
                      Text(
                        'Final: ${PdfGeneratorService.formatCurrency(q.finalPrice)}  •  On-Road: ${PdfGeneratorService.formatCurrency(q.onRoadPrice)}',
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          color: Theme.of(context).colorScheme.primary,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        dateFmt.format(q.createdAt),
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                  ),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        tooltip: 'Share PDF',
                        icon: const Icon(Icons.share_outlined),
                        onPressed: () async {
                          try {
                            await shareService.shareQuotationPdf(q);
                          } catch (error) {
                            if (!context.mounted) return;
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text('Failed to share PDF: $error'),
                              ),
                            );
                          }
                        },
                      ),
                      if (q.id != null)
                        IconButton(
                          tooltip: 'Delete',
                          icon: const Icon(Icons.delete_outline),
                          onPressed: () {
                            context
                                .read<QuotationHistoryBloc>()
                                .add(DeleteQuotationHistoryEvent(q.id!));
                          },
                        ),
                    ],
                  ),
                  onTap: () {
                    onSelectQuotation(q);
                    Navigator.of(context).pop();
                  },
                ),
              );
            },
          );
        },
      ),
    );
  }
}
