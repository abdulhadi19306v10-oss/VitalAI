import 'package:flutter/material.dart';

import '../models/triage_models.dart';

/// Slide-out drawer displaying persisted clinical consultations with safe
/// full-state restore (zero stale vital sign leakage) and deletion.
class HistoryDrawer extends StatelessWidget {
  final List<SavedConsultationRecord> records;
  final bool isLoading;
  final VoidCallback onRefresh;
  final ValueChanged<SavedConsultationRecord> onRestore;
  final ValueChanged<String> onDelete;

  const HistoryDrawer({
    super.key,
    required this.records,
    this.isLoading = false,
    required this.onRefresh,
    required this.onRestore,
    required this.onDelete,
  });

  static Color _urgencyColor(String urgency, bool isDark) {
    switch (urgency.toLowerCase()) {
      case 'critical':
        return const Color(0xFFEF4444);
      case 'high':
        return const Color(0xFFF59E0B);
      case 'moderate':
        return isDark ? const Color(0xFF38BDF8) : const Color(0xFF0284C7);
      default:
        return const Color(0xFF10B981);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;

    return Drawer(
      width: 390,
      child: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 14, 10, 12),
              child: Row(
                children: [
                  Icon(Icons.history_rounded, color: colors.primary),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Consultation History (${records.length})',
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Refresh history',
                    icon: const Icon(Icons.refresh_rounded, size: 20),
                    onPressed: onRefresh,
                  ),
                  IconButton(
                    tooltip: 'Close',
                    icon: const Icon(Icons.close_rounded, size: 20),
                    onPressed: () => Navigator.of(context).maybePop(),
                  ),
                ],
              ),
            ),
            const Divider(height: 1),
            Expanded(
              child: isLoading
                  ? const Center(child: CircularProgressIndicator())
                  : records.isEmpty
                      ? Center(
                          child: Padding(
                            padding: const EdgeInsets.all(28),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.folder_open_outlined,
                                  size: 40,
                                  color: colors.onSurfaceVariant,
                                ),
                                const SizedBox(height: 10),
                                Text(
                                  'No saved consultations yet',
                                  style: theme.textTheme.titleSmall?.copyWith(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  'Run a triage assessment and tap Save History to archive patient cases locally.',
                                  textAlign: TextAlign.center,
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: colors.onSurfaceVariant,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        )
                      : ListView.separated(
                          padding: const EdgeInsets.all(14),
                          itemCount: records.length,
                          separatorBuilder: (_, _) => const SizedBox(height: 10),
                          itemBuilder: (ctx, idx) {
                            final rec = records[idx];
                            final uColor = _urgencyColor(rec.urgency, isDark);
                            final ageSex = rec.demographics.age != null
                                ? ' · ${rec.demographics.age}y ${rec.demographics.sex}'
                                : '';
                            return Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: colors.surfaceContainerLow,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(color: colors.outlineVariant),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Expanded(
                                        child: Text(
                                          '${rec.patientName}$ageSex',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: theme.textTheme.bodyMedium?.copyWith(
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ),
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 8,
                                          vertical: 2,
                                        ),
                                        decoration: BoxDecoration(
                                          color: uColor.withValues(alpha: 0.16),
                                          borderRadius: BorderRadius.circular(8),
                                          border: Border.all(
                                            color: uColor.withValues(alpha: 0.45),
                                          ),
                                        ),
                                        child: Text(
                                          rec.urgency.toUpperCase(),
                                          style: TextStyle(
                                            fontSize: 10.5,
                                            fontWeight: FontWeight.w800,
                                            color: uColor,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    '${rec.primaryDisease} · ${rec.symptoms.length} symptom(s)'
                                    '${rec.vitals.hasAny ? ' · NEWS2 ${rec.news2Score}' : ''}',
                                    style: theme.textTheme.bodySmall?.copyWith(
                                      color: colors.primary,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    '${rec.timestamp} · ${rec.specialist}',
                                    style: theme.textTheme.bodySmall?.copyWith(
                                      color: colors.onSurfaceVariant,
                                      fontSize: 11.5,
                                    ),
                                  ),
                                  const SizedBox(height: 10),
                                  Row(
                                    children: [
                                      FilledButton.tonalIcon(
                                        onPressed: () {
                                          Navigator.of(context).maybePop();
                                          onRestore(rec);
                                        },
                                        icon: const Icon(Icons.restore_rounded,
                                            size: 16),
                                        label: const Text('Load'),
                                        style: FilledButton.styleFrom(
                                          visualDensity: VisualDensity.compact,
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 12,
                                            vertical: 6,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      OutlinedButton.icon(
                                        onPressed: () => onDelete(rec.id),
                                        icon: Icon(
                                          Icons.delete_outline_rounded,
                                          size: 16,
                                          color: colors.error,
                                        ),
                                        label: Text(
                                          'Delete',
                                          style: TextStyle(color: colors.error),
                                        ),
                                        style: OutlinedButton.styleFrom(
                                          visualDensity: VisualDensity.compact,
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 10,
                                            vertical: 6,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            );
                          },
                        ),
            ),
          ],
        ),
      ),
    );
  }
}
