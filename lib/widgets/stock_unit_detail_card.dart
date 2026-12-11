import 'package:flutter/material.dart';
import '../models/stock_item.dart';

class StockUnitDetailCard extends StatelessWidget {
  const StockUnitDetailCard({
    super.key,
    required this.unit,
    required this.onCreateQuotation,
  });

  final StockItem unit;
  final VoidCallback onCreateQuotation;

  static Color statusBgColor(String status) {
    final lower = status.trim().toLowerCase();
    if (lower == 'stock' || lower == 'free' || lower == 'available') {
      return const Color(0xFFE6F4EA);
    }
    if (lower.contains('match') ||
        lower.contains('workshop') ||
        lower.contains('td')) {
      return const Color(0xFFFEF7E0);
    }
    if (lower.contains('allot') || lower.contains('book')) {
      return const Color(0xFFFCE8E6);
    }
    return const Color(0xFFE8EAED);
  }

  static Color statusTextColor(String status) {
    final lower = status.trim().toLowerCase();
    if (lower == 'stock' || lower == 'free' || lower == 'available') {
      return const Color(0xFF137333);
    }
    if (lower.contains('match') ||
        lower.contains('workshop') ||
        lower.contains('td')) {
      return const Color(0xFFB06000);
    }
    if (lower.contains('allot') || lower.contains('book')) {
      return const Color(0xFFC5221F);
    }
    return const Color(0xFF3C4043);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final statusText = unit.status.isNotEmpty ? unit.status : 'Unspecified';

    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      elevation: 0,
      color: theme.colorScheme.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: theme.colorScheme.outlineVariant),
      ),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: 8,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                if (unit.serialNumber.isNotEmpty)
                  _Badge(
                    label: 'Sl. No. ${unit.serialNumber}',
                    backgroundColor: theme.colorScheme.primaryContainer,
                    foregroundColor: theme.colorScheme.onPrimaryContainer,
                  ),
                _Badge(
                  label: statusText,
                  backgroundColor: statusBgColor(statusText),
                  foregroundColor: statusTextColor(statusText),
                ),
                if (unit.stockAgeing.isNotEmpty)
                  _Badge(
                    label: 'Stock Ageing: ${unit.stockAgeing}',
                    backgroundColor: theme.colorScheme.secondaryContainer,
                    foregroundColor: theme.colorScheme.onSecondaryContainer,
                    icon: Icons.schedule,
                  ),
                if (unit.newTrim.isNotEmpty)
                  _Badge(
                    label: unit.newTrim,
                    backgroundColor: theme.colorScheme.surfaceContainerHighest,
                    foregroundColor: theme.colorScheme.onSurfaceVariant,
                  ),
              ],
            ),
            const SizedBox(height: 10),
            const Divider(height: 1),
            const SizedBox(height: 10),
            _InfoGrid(
              entries: [
                _InfoEntry('Serial Number', unit.serialNumber),
                _InfoEntry('Customer Name', unit.custName),
                _InfoEntry('SC Name', unit.scName),
                _InfoEntry('TL Name', unit.tlName),
                _InfoEntry('Customer Location', unit.customerLocation),
                _InfoEntry('Stock Match Date', unit.stockMatchDate),
                _InfoEntry('Stock Match Ageing', unit.stockMatchAgeing),
                _InfoEntry('Status', unit.status),
                _InfoEntry('Stock Ageing', unit.stockAgeing),
                _InfoEntry('Stock Location', unit.stockLocation),
                _InfoEntry('New Trim', unit.newTrim),
              ],
            ),
            const SizedBox(height: 10),
            Align(
              alignment: Alignment.centerRight,
              child: FilledButton.tonalIcon(
                onPressed: onCreateQuotation,
                icon: const Icon(Icons.request_quote, size: 18),
                label: const Text('Create Quotation'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Badge extends StatelessWidget {
  const _Badge({
    required this.label,
    required this.backgroundColor,
    required this.foregroundColor,
    this.icon,
  });

  final String label;
  final Color backgroundColor;
  final Color foregroundColor;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 14, color: foregroundColor),
            const SizedBox(width: 4),
          ],
          Text(
            label,
            style: TextStyle(
              color: foregroundColor,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

class _InfoEntry {
  const _InfoEntry(this.label, this.value);

  final String label;
  final String value;
}

class _InfoGrid extends StatelessWidget {
  const _InfoGrid({required this.entries});

  final List<_InfoEntry> entries;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Wrap(
      spacing: 14,
      runSpacing: 8,
      children: entries.map((entry) {
        final display = entry.value.isEmpty ? '—' : entry.value;
        return SizedBox(
          width: 148,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                entry.label,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                  fontSize: 11,
                ),
              ),
              Text(
                display,
                style: theme.textTheme.bodyMedium?.copyWith(
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        );
      }).toList(),
    );
  }
}
