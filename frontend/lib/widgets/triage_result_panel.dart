import 'package:flutter/material.dart';

import '../models/triage_models.dart';
import 'clinical_animations.dart';

/// Glanceable, animated clinical triage summary with NEWS2, safety alerts,
/// interactive Yes/Absent follow-ups, hallmark badges, and zero-purple palettes.
class TriageResultPanel extends StatelessWidget {
  final PredictResponse? result;
  final Set<String> selectedSymptoms;
  final Set<String> absentSymptoms;
  final List<FollowUpSymptom> liveFollowUps;
  final bool isLoadingFollowUps;
  final Map<String, String> symptomDisplayByKey;
  final bool isExporting;
  final bool isSavingHistory;
  final ValueChanged<String> onAddFollowUpSymptom;
  final ValueChanged<String>? onMarkSymptomAbsent;
  final ValueChanged<String>? onRemoveAbsentSymptom;
  final VoidCallback? onRunTriageNow;
  final ValueChanged<PredictResponse> onCopySummary;
  final ValueChanged<PredictResponse> onExportWord;
  final ValueChanged<PredictResponse>? onSaveHistory;
  final ValueChanged<PredictResponse>? onPrintReport;

  const TriageResultPanel({
    super.key,
    required this.result,
    this.selectedSymptoms = const {},
    this.absentSymptoms = const {},
    this.liveFollowUps = const [],
    this.isLoadingFollowUps = false,
    this.symptomDisplayByKey = const {},
    this.isExporting = false,
    this.isSavingHistory = false,
    required this.onAddFollowUpSymptom,
    this.onMarkSymptomAbsent,
    this.onRemoveAbsentSymptom,
    this.onRunTriageNow,
    required this.onCopySummary,
    required this.onExportWord,
    this.onSaveHistory,
    this.onPrintReport,
  });

  /// Strictly zero-purple urgency palettes (Crimson, Amber, Sky-Ocean, Emerald).
  static _UrgencyPalette _paletteFor(String urgency, {required bool isDark}) {
    switch (urgency.toLowerCase()) {
      case 'critical':
        return isDark
            ? const _UrgencyPalette(
                badge: Color(0xFFDC2626),
                accentText: Color(0xFFFCA5A5),
                background: Color(0xFF281216),
                border: Color(0xFF7F1D1D),
                icon: Icons.emergency_outlined,
              )
            : const _UrgencyPalette(
                badge: Color(0xFFB91C1C),
                accentText: Color(0xFFB91C1C),
                background: Color(0xFFFEF2F2),
                border: Color(0xFFFECACA),
                icon: Icons.emergency_outlined,
              );
      case 'high':
        return isDark
            ? const _UrgencyPalette(
                badge: Color(0xFFD97706),
                accentText: Color(0xFFFCD34D),
                background: Color(0xFF261C0D),
                border: Color(0xFF78350F),
                icon: Icons.priority_high_rounded,
              )
            : const _UrgencyPalette(
                badge: Color(0xFFB45309),
                accentText: Color(0xFFB45309),
                background: Color(0xFFFFFBEB),
                border: Color(0xFFFDE68A),
                icon: Icons.priority_high_rounded,
              );
      case 'moderate':
        return isDark
            ? const _UrgencyPalette(
                badge: Color(0xFF0284C7),
                accentText: Color(0xFF7DD3FC),
                background: Color(0xFF0C2233),
                border: Color(0xFF075985),
                icon: Icons.assignment_late_outlined,
              )
            : const _UrgencyPalette(
                badge: Color(0xFF0369A1),
                accentText: Color(0xFF0369A1),
                background: Color(0xFFF0F9FF),
                border: Color(0xFFBAE6FD),
                icon: Icons.assignment_late_outlined,
              );
      default:
        return isDark
            ? const _UrgencyPalette(
                badge: Color(0xFF059669),
                accentText: Color(0xFF6EE7B7),
                background: Color(0xFF0D261D),
                border: Color(0xFF065F46),
                icon: Icons.check_circle_outline,
              )
            : const _UrgencyPalette(
                badge: Color(0xFF047857),
                accentText: Color(0xFF047857),
                background: Color(0xFFECFDF5),
                border: Color(0xFFA7F3D0),
                icon: Icons.check_circle_outline,
              );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final data = result;

    if (data == null) {
      if (selectedSymptoms.isNotEmpty) {
        final selLabels = selectedSymptoms
            .map((k) => symptomDisplayByKey[k] ?? k)
            .toList();
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _FollowUpQuestionsCard(
              title: 'Quick Follow-Up Questions',
              subtitle:
                  'Selected: ${selLabels.join(', ')}. Answer a few quick Yes/No questions to narrow down possibilities before assessing.',
              badgeLabel: 'Guided Intake',
              followUps: liveFollowUps,
              absentSymptoms: absentSymptoms,
              symptomDisplayByKey: symptomDisplayByKey,
              needsNarrowing: true,
              isLoading: isLoadingFollowUps,
              onAddSymptom: onAddFollowUpSymptom,
              onMarkAbsent: onMarkSymptomAbsent,
              onRemoveAbsent: onRemoveAbsentSymptom,
              footerAction: onRunTriageNow != null
                  ? Align(
                      alignment: Alignment.centerRight,
                      child: FilledButton.icon(
                        onPressed: onRunTriageNow,
                        icon: const Icon(Icons.medical_services_outlined,
                            size: 16),
                        label: const Text('Assess Triage Now'),
                      ),
                    )
                  : null,
            ),
          ],
        );
      }

      return Card(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 40),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: colors.primaryContainer.withValues(alpha: 0.65),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.monitor_heart_outlined,
                  size: 36,
                  color: colors.primary,
                ),
              ),
              const SizedBox(height: 14),
              Text(
                'Ready for Clinical Triage',
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'Select a symptom or record your voice — guided follow-up questions will appear here automatically.',
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: colors.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      );
    }

    final isCompact = MediaQuery.sizeOf(context).width < 600;
    final triage = data.triage;
    final palette = _paletteFor(triage.urgency, isDark: isDark);
    final top = data.predictions.isNotEmpty ? data.predictions.first : null;
    final keyByDisplayName = {
      for (final entry in symptomDisplayByKey.entries)
        entry.value.toLowerCase(): entry.key,
    };
    final needsNarrowing = data.uncertainty.lowConfidence ||
        triage.differentialAlert ||
        data.normalizedSymptoms.length <= 2;
    final animKey = ValueKey(
      '${data.normalizedSymptoms.join(",")}_${triage.urgency}_${triage.news2?.score ?? -1}_${absentSymptoms.length}',
    );

    var revealIdx = 0;

    return Column(
      key: animKey,
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // 1. Glanceable Urgency, Referral & Clinical Export Toolbar
        StaggeredReveal(
          index: revealIdx++,
          child: Card(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
              side: BorderSide(color: palette.border, width: 1.5),
            ),
            color: palette.background,
            child: Padding(
              padding: EdgeInsets.all(isCompact ? 14 : 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: double.infinity,
                    child: Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 8,
                      runSpacing: 6,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: palette.badge,
                            borderRadius: BorderRadius.circular(7),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(palette.icon, color: Colors.white, size: 16),
                              const SizedBox(width: 6),
                              Text(
                                '${triage.urgency.toUpperCase()} URGENCY',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w800,
                                  fontSize: 12,
                                  letterSpacing: 0.5,
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (top != null)
                          Text(
                            '${(top.probability * 100).toStringAsFixed(1)}% match',
                            style: theme.textTheme.labelLarge?.copyWith(
                              color: palette.accentText,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  if (top != null)
                    Text(
                      top.displayName,
                      style: theme.textTheme.headlineSmall?.copyWith(
                        fontWeight: FontWeight.w800,
                        color: colors.onSurface,
                      ),
                    ),
                  const SizedBox(height: 4),
                  Text(
                    'Refer to: ${triage.specialist}',
                    style: theme.textTheme.titleSmall?.copyWith(
                      color: colors.onSurfaceVariant,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  if (triage.redFlags.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: colors.surface,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: palette.border),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(Icons.warning_amber_rounded,
                              color: palette.accentText, size: 18),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'Red Flag: ${triage.redFlags.join(' • ')}',
                              style: theme.textTheme.bodyMedium?.copyWith(
                                color: palette.accentText,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  if (triage.immediateActions.isNotEmpty) ...[
                    const SizedBox(height: 14),
                    Text(
                      'Next Steps',
                      style: theme.textTheme.labelLarge?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 6),
                    ...triage.immediateActions.take(4).map(
                          (action) => Padding(
                            padding: const EdgeInsets.only(bottom: 4),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '• ',
                                  style: TextStyle(
                                    fontWeight: FontWeight.w800,
                                    color: palette.accentText,
                                  ),
                                ),
                                Expanded(child: Text(action)),
                              ],
                            ),
                          ),
                        ),
                  ],
                  if (triage.precautions.isNotEmpty ||
                      triage.warnings.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    ...triage.precautions.map(
                      (p) => _NoticeLine(
                        text: p,
                        color: isDark
                            ? const Color(0xFFFCD34D)
                            : const Color(0xFF92400E),
                      ),
                    ),
                    ...triage.warnings.map(
                      (w) =>
                          _NoticeLine(text: w, color: colors.onSurfaceVariant),
                    ),
                  ],
                  const SizedBox(height: 16),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      if (onSaveHistory != null)
                        OutlinedButton.icon(
                          onPressed:
                              isSavingHistory ? null : () => onSaveHistory!(data),
                          icon: isSavingHistory
                              ? const SizedBox(
                                  width: 15,
                                  height: 15,
                                  child: CircularProgressIndicator(strokeWidth: 2),
                                )
                              : const Icon(Icons.bookmark_add_outlined, size: 16),
                          label: Text(isCompact ? 'Save' : 'Save History'),
                          style: OutlinedButton.styleFrom(
                            backgroundColor: colors.surface,
                            visualDensity: isCompact
                                ? VisualDensity.compact
                                : VisualDensity.standard,
                          ),
                        ),
                      OutlinedButton.icon(
                        onPressed: () => onCopySummary(data),
                        icon: const Icon(Icons.copy_outlined, size: 16),
                        label: Text(isCompact ? 'Copy' : 'Copy Note'),
                        style: OutlinedButton.styleFrom(
                          backgroundColor: colors.surface,
                          visualDensity: isCompact
                              ? VisualDensity.compact
                              : VisualDensity.standard,
                        ),
                      ),
                      if (onPrintReport != null)
                        OutlinedButton.icon(
                          onPressed: () => onPrintReport!(data),
                          icon: const Icon(Icons.print_outlined, size: 16),
                          label: Text(isCompact ? 'Print' : 'Print Report'),
                          style: OutlinedButton.styleFrom(
                            backgroundColor: colors.surface,
                            visualDensity: isCompact
                                ? VisualDensity.compact
                                : VisualDensity.standard,
                          ),
                        ),
                      FilledButton.tonalIcon(
                        onPressed: isExporting ? null : () => onExportWord(data),
                        icon: isExporting
                            ? const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(strokeWidth: 2),
                              )
                            : const Icon(Icons.description_outlined, size: 16),
                        label: Text(
                          isExporting
                              ? 'Exporting...'
                              : (isCompact
                                  ? 'Word (.docx)'
                                  : 'Download Word (.docx)'),
                        ),
                        style: FilledButton.styleFrom(
                          visualDensity: isCompact
                              ? VisualDensity.compact
                              : VisualDensity.standard,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 12),

        // 2. NEWS2 Physiological Early Warning Card
        if (triage.news2 != null && triage.news2!.hasVitals) ...[
          StaggeredReveal(
            index: revealIdx++,
            child: _News2Card(news2: triage.news2!, isDark: isDark),
          ),
          const SizedBox(height: 12),
        ],

        // 3. Contraindication, Allergy & Demographic Risk Alerts
        if (triage.contraindications.isNotEmpty ||
            triage.demographicAlerts.isNotEmpty) ...[
          StaggeredReveal(
            index: revealIdx++,
            child: _ClinicalSafetyAlertsCard(
              contraindications: triage.contraindications,
              demographicAlerts: triage.demographicAlerts,
              isDark: isDark,
            ),
          ),
          const SizedBox(height: 12),
        ],

        // 4. Quick Follow-Up Questions (Promoted above differentials for zero-scroll UX!)
        if (data.followUpSymptoms.isNotEmpty || absentSymptoms.isNotEmpty) ...[
          StaggeredReveal(
            index: revealIdx++,
            child: _FollowUpQuestionsCard(
              followUps: data.followUpSymptoms,
              absentSymptoms: absentSymptoms,
              symptomDisplayByKey: symptomDisplayByKey,
              needsNarrowing: needsNarrowing,
              onAddSymptom: onAddFollowUpSymptom,
              onMarkAbsent: onMarkSymptomAbsent,
              onRemoveAbsent: onRemoveAbsentSymptom,
            ),
          ),
          const SizedBox(height: 12),
        ],

        // 5. Top Differential Possibilities
        StaggeredReveal(
          index: revealIdx++,
          child: Card(
            child: Padding(
              padding: EdgeInsets.all(isCompact ? 14 : 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Top Differential Possibilities',
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  if (!isCompact && data.primaryReasoning.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Text(
                      data.primaryReasoning,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                  ],
                  SizedBox(height: isCompact ? 10 : 14),
                  ...data.predictions.map((cand) {
                    final pct = (cand.probability * 100).clamp(0.0, 100.0);
                    return Container(
                      margin: const EdgeInsets.only(bottom: 12),
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: cand.rank == 1
                            ? colors.primaryContainer.withValues(alpha: 0.28)
                            : colors.surfaceContainerLow,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: cand.rank == 1
                              ? colors.primary.withValues(alpha: 0.45)
                              : colors.outlineVariant,
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  '${cand.rank}. ${cand.displayName}',
                                  style: theme.textTheme.bodyMedium?.copyWith(
                                    fontWeight: cand.rank == 1
                                        ? FontWeight.w800
                                        : FontWeight.w600,
                                  ),
                                ),
                              ),
                              Text(
                                '${pct.toStringAsFixed(1)}% · ${cand.baseUrgency}',
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: cand.rank == 1
                                      ? colors.primary
                                      : colors.onSurfaceVariant,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          AnimatedProbBar(
                            value: cand.probability,
                            isPrimary: cand.rank == 1,
                          ),
                          if (cand.reasoningSummary.isNotEmpty) ...[
                            const SizedBox(height: 6),
                            Text(
                              cand.reasoningSummary,
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: colors.onSurfaceVariant,
                                fontSize: 12,
                              ),
                            ),
                          ],
                          if (cand.supportingSymptoms.isNotEmpty ||
                              cand.missingHallmarks.isNotEmpty) ...[
                            const SizedBox(height: 8),
                            Wrap(
                              spacing: 6,
                              runSpacing: 6,
                              children: [
                                ...cand.supportingSymptoms.take(4).map(
                                      (s) => _HallmarkBadge(
                                        label: '✓ $s',
                                        matched: true,
                                        isDark: isDark,
                                      ),
                                    ),
                                ...cand.missingHallmarks.take(3).map((s) {
                                  final symKey =
                                      keyByDisplayName[s.toLowerCase()];
                                  return _HallmarkBadge(
                                    label: symKey != null ? '+ $s' : '? $s',
                                    matched: false,
                                    isDark: isDark,
                                    onTap: symKey != null
                                        ? () => onAddFollowUpSymptom(symKey)
                                        : null,
                                  );
                                }),
                              ],
                            ),
                          ],
                        ],
                      ),
                    );
                  }),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 12),

        // 5. Progressive Disclosure: Alternative Causes
        if (data.alternativeCauses.isNotEmpty ||
            data.symptomCauses.isNotEmpty) ...[
          StaggeredReveal(
            index: revealIdx++,
            child: Card(
              child: ExpansionTile(
                title: Text(
                  'Other Possible Causes (${data.alternativeCauses.length} conditions)',
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                childrenPadding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
                expandedCrossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (data.alternativeCauses.isNotEmpty) ...[
                    Text(
                      'Alternative Diseases Sharing These Symptoms',
                      style: theme.textTheme.labelMedium?.copyWith(
                        color: colors.onSurfaceVariant,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 8),
                    ...data.alternativeCauses.map(
                      (alt) => Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${alt.displayName} (${alt.baseUrgency} urgency)',
                              style: theme.textTheme.bodySmall?.copyWith(
                                fontWeight: FontWeight.w700,
                                color: colors.onSurface,
                              ),
                            ),
                            Text(
                              alt.whyPossible,
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: colors.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                  if (data.symptomCauses.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Text(
                      'Possible Causes by Symptom',
                      style: theme.textTheme.labelMedium?.copyWith(
                        color: colors.onSurfaceVariant,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 6),
                    ...data.symptomCauses.map(
                      (grp) => Padding(
                        padding: const EdgeInsets.only(bottom: 6),
                        child: Text(
                          '${grp.displayName}: ${grp.possibleDiseases.join(', ')}',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: colors.onSurface,
                          ),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
        ],

        // 6. Progressive Disclosure: Rule Logic & Symptom Weights
        StaggeredReveal(
          index: revealIdx++,
          child: Card(
            child: ExpansionTile(
              title: Text(
                'Rule Logic & Symptom Weights (${data.inferenceTrace.length} rules fired)',
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
              childrenPadding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
              expandedCrossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (data.symptomContributions.isNotEmpty) ...[
                  Text(
                    'Key Symptom Drivers',
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: colors.onSurfaceVariant,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: data.symptomContributions
                        .map(
                          (c) => Chip(
                            label: Text(
                              '${c.displayName} (+${c.logLikelihoodLift.toStringAsFixed(2)})',
                              style: const TextStyle(fontSize: 12),
                            ),
                            visualDensity: VisualDensity.compact,
                          ),
                        )
                        .toList(),
                  ),
                  const SizedBox(height: 12),
                ],
                Text(
                  'Expert System Inference Chain',
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: colors.onSurfaceVariant,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 6),
                ...data.inferenceTrace.map(
                  (step) => Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Text(
                      '[Step ${step.iteration}] ${step.ruleName}: ${step.explanation}',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colors.onSurface,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 10),
        Text(
          data.disclaimer,
          textAlign: TextAlign.center,
          style: theme.textTheme.bodySmall?.copyWith(
            color: colors.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}

class _News2Card extends StatelessWidget {
  final News2Summary news2;
  final bool isDark;

  const _News2Card({required this.news2, required this.isDark});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final Color accent;
    switch (news2.tier.toUpperCase()) {
      case 'CRITICAL':
        accent = const Color(0xFFEF4444);
        break;
      case 'HIGH':
        accent = const Color(0xFFF59E0B);
        break;
      case 'MODERATE':
        accent = isDark ? const Color(0xFF38BDF8) : const Color(0xFF0284C7);
        break;
      default:
        accent = const Color(0xFF10B981);
    }

    return Card(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: accent.withValues(alpha: 0.45)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: accent.withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: accent.withValues(alpha: 0.45)),
                  ),
                  child: Text(
                    'NEWS2 SCORE: ${news2.score}',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      color: accent,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    news2.riskLevel,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: colors.onSurface,
                    ),
                  ),
                ),
              ],
            ),
            if (news2.alerts.isNotEmpty) ...[
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: news2.alerts
                    .map(
                      (a) => Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: accent.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          a,
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                            color: accent,
                          ),
                        ),
                      ),
                    )
                    .toList(),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _ClinicalSafetyAlertsCard extends StatelessWidget {
  final List<String> contraindications;
  final List<String> demographicAlerts;
  final bool isDark;

  const _ClinicalSafetyAlertsCard({
    required this.contraindications,
    required this.demographicAlerts,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dangerColor = const Color(0xFFEF4444);
    final warnColor = isDark ? const Color(0xFFFCD34D) : const Color(0xFFB45309);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ...contraindications.map(
          (msg) => Container(
            margin: const EdgeInsets.only(bottom: 8),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: dangerColor.withValues(alpha: isDark ? 0.15 : 0.08),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: dangerColor.withValues(alpha: 0.45)),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.block_rounded, size: 18, color: dangerColor),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    msg,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: isDark ? const Color(0xFFFCA5A5) : const Color(0xFF991B1B),
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        ...demographicAlerts.map(
          (msg) => Container(
            margin: const EdgeInsets.only(bottom: 8),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: const Color(0xFFF59E0B).withValues(alpha: isDark ? 0.14 : 0.09),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                  color: const Color(0xFFF59E0B).withValues(alpha: 0.45)),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.person_search_outlined, size: 18, color: warnColor),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    msg,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: warnColor,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _FollowUpQuestionsCard extends StatefulWidget {
  final String title;
  final String subtitle;
  final String? badgeLabel;
  final List<FollowUpSymptom> followUps;
  final Set<String> absentSymptoms;
  final Map<String, String> symptomDisplayByKey;
  final bool needsNarrowing;
  final bool isLoading;
  final ValueChanged<String> onAddSymptom;
  final ValueChanged<String>? onMarkAbsent;
  final ValueChanged<String>? onRemoveAbsent;
  final Widget? footerAction;

  const _FollowUpQuestionsCard({
    this.title = 'Quick Follow-Up Questions',
    this.subtitle = 'Tap Yes or No to immediately refine your assessment.',
    this.badgeLabel,
    required this.followUps,
    required this.absentSymptoms,
    required this.symptomDisplayByKey,
    required this.needsNarrowing,
    this.isLoading = false,
    required this.onAddSymptom,
    this.onMarkAbsent,
    this.onRemoveAbsent,
    this.footerAction,
  });

  @override
  State<_FollowUpQuestionsCard> createState() => _FollowUpQuestionsCardState();
}

class _FollowUpQuestionsCardState extends State<_FollowUpQuestionsCard> {
  bool _showAll = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final isCompact = MediaQuery.sizeOf(context).width < 600;
    final defaultLimit = (isCompact && widget.badgeLabel == null)
        ? 2
        : (widget.needsNarrowing ? 4 : 2);
    final visible = _showAll
        ? widget.followUps.take(5).toList()
        : widget.followUps.take(defaultLimit).toList();
    final hasMore = widget.followUps.length > defaultLimit;

    return Card(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(
          color: widget.needsNarrowing
              ? colors.primary.withValues(alpha: 0.6)
              : colors.outlineVariant,
          width: widget.needsNarrowing ? 1.4 : 1.0,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  Icons.quiz_outlined,
                  size: 18,
                  color: colors.primary,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(
                        widget.title,
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w800,
                          color: colors.onSurface,
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 2),
                        decoration: BoxDecoration(
                          color: widget.needsNarrowing
                              ? colors.primaryContainer
                              : colors.surfaceContainer,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          widget.badgeLabel ??
                              (widget.needsNarrowing
                                  ? 'Helps narrow down'
                                  : 'Optional check'),
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: widget.needsNarrowing
                                ? colors.onPrimaryContainer
                                : colors.onSurfaceVariant,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                if (widget.isLoading)
                  const SizedBox(
                    width: 14,
                    height: 14,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                else if (hasMore)
                  TextButton(
                    onPressed: () => setState(() => _showAll = !_showAll),
                    style: TextButton.styleFrom(
                      visualDensity: VisualDensity.compact,
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                    ),
                    child: Text(
                      _showAll
                          ? 'Show less'
                          : 'Show all (${widget.followUps.length.clamp(0, 5)})',
                      style: const TextStyle(fontSize: 12),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              widget.subtitle,
              style: theme.textTheme.bodySmall?.copyWith(
                color: colors.onSurfaceVariant,
                fontSize: 12,
              ),
            ),
            if (visible.isNotEmpty) ...[
              const SizedBox(height: 10),
              LayoutBuilder(
                builder: (context, constraints) {
                  final stackActions = constraints.maxWidth < 460;
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: visible.map((f) {
                      final yesBtn = FilledButton.tonalIcon(
                        onPressed: () => widget.onAddSymptom(f.symptom),
                        icon: Icon(Icons.check_rounded,
                            size: 16, color: colors.primary),
                        label: const Text(
                          'Yes',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        style: FilledButton.styleFrom(
                          visualDensity: VisualDensity.compact,
                          padding: const EdgeInsets.symmetric(
                              horizontal: 12, vertical: 8),
                        ),
                      );
                      final noBtn = widget.onMarkAbsent != null
                          ? OutlinedButton.icon(
                              onPressed: () => widget.onMarkAbsent!(f.symptom),
                              icon: Icon(Icons.close_rounded,
                                  size: 15, color: colors.onSurfaceVariant),
                              label: Text(
                                'No',
                                style: TextStyle(
                                  fontSize: 12.5,
                                  color: colors.onSurfaceVariant,
                                ),
                              ),
                              style: OutlinedButton.styleFrom(
                                visualDensity: VisualDensity.compact,
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 11, vertical: 8),
                              ),
                            )
                          : null;

                      final textCol = Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Do you also have ${f.displayName.toLowerCase()}?',
                            style: theme.textTheme.bodyMedium?.copyWith(
                              fontWeight: FontWeight.w700,
                              fontSize: 13.5,
                              color: colors.onSurface,
                            ),
                          ),
                          if (f.symptomDescription.isNotEmpty) ...[
                            const SizedBox(height: 3),
                            Text(
                              f.symptomDescription,
                              maxLines: stackActions ? 3 : 2,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: colors.onSurfaceVariant,
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ],
                      );

                      return Container(
                        margin: const EdgeInsets.only(bottom: 8),
                        padding: EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: stackActions ? 11 : 8,
                        ),
                        decoration: BoxDecoration(
                          color: colors.surfaceContainerLow,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: colors.outlineVariant),
                        ),
                        child: stackActions
                            ? Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  textCol,
                                  const SizedBox(height: 10),
                                  Row(
                                    children: [
                                      Expanded(child: yesBtn),
                                      if (noBtn != null) ...[
                                        const SizedBox(width: 8),
                                        Expanded(child: noBtn),
                                      ],
                                    ],
                                  ),
                                ],
                              )
                            : Row(
                                children: [
                                  Expanded(child: textCol),
                                  const SizedBox(width: 10),
                                  yesBtn,
                                  if (noBtn != null) ...[
                                    const SizedBox(width: 6),
                                    noBtn,
                                  ],
                                ],
                              ),
                      );
                    }).toList(),
                  );
                },
              ),
            ],
            if (widget.absentSymptoms.isNotEmpty) ...[
              const SizedBox(height: 4),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(
                    'Ruled out:',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: colors.onSurfaceVariant,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  ...widget.absentSymptoms.map((k) {
                    final label = widget.symptomDisplayByKey[k] ?? k;
                    return InputChip(
                      label: Text(
                        'No $label',
                        style: const TextStyle(fontSize: 11.5),
                      ),
                      visualDensity: VisualDensity.compact,
                      onDeleted: widget.onRemoveAbsent == null
                          ? null
                          : () => widget.onRemoveAbsent!(k),
                    );
                  }),
                ],
              ),
            ],
            if (widget.footerAction != null) ...[
              const SizedBox(height: 10),
              widget.footerAction!,
            ],
          ],
        ),
      ),
    );
  }
}

class _HallmarkBadge extends StatelessWidget {
  final String label;
  final bool matched;
  final bool isDark;
  final VoidCallback? onTap;

  const _HallmarkBadge({
    required this.label,
    required this.matched,
    required this.isDark,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final fg = matched
        ? (isDark ? const Color(0xFF6EE7B7) : const Color(0xFF047857))
        : colors.onSurfaceVariant;
    final bg = matched
        ? const Color(0xFF10B981).withValues(alpha: isDark ? 0.16 : 0.12)
        : colors.surfaceContainer;
    final border = matched
        ? const Color(0xFF10B981).withValues(alpha: 0.35)
        : colors.outlineVariant;

    final badge = Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2.5),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: border),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w600,
          color: fg,
        ),
      ),
    );

    if (onTap == null) return badge;
    return Tooltip(
      message: 'Tap to add symptom',
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(6),
        child: badge,
      ),
    );
  }
}

class _NoticeLine extends StatelessWidget {
  final String text;
  final Color color;

  const _NoticeLine({required this.text, required this.color});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Text(
        text,
        style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: color,
              fontWeight: FontWeight.w500,
            ),
      ),
    );
  }
}

class _UrgencyPalette {
  final Color badge;
  final Color accentText;
  final Color background;
  final Color border;
  final IconData icon;

  const _UrgencyPalette({
    required this.badge,
    required this.accentText,
    required this.background,
    required this.border,
    required this.icon,
  });
}
