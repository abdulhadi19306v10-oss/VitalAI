import 'package:flutter/material.dart';

import '../models/triage_models.dart';
import 'clinical_animations.dart';

/// Collapsible 4-tab clinical context strip: Vitals & NEWS2, Demographics,
/// Symptom Chronology, and Allergies & Safety Contraindications.
class ClinicalContextPanel extends StatefulWidget {
  final ClinicalIntakeData value;
  final int syncRevision;
  final ValueChanged<ClinicalIntakeData> onChanged;

  const ClinicalContextPanel({
    super.key,
    required this.value,
    this.syncRevision = 0,
    required this.onChanged,
  });

  @override
  State<ClinicalContextPanel> createState() => _ClinicalContextPanelState();
}

class _ClinicalContextPanelState extends State<ClinicalContextPanel> {
  bool _expanded = false;
  int _activeTab = 0;

  late final TextEditingController _hrCtrl;
  late final TextEditingController _bpSysCtrl;
  late final TextEditingController _bpDiaCtrl;
  late final TextEditingController _spo2Ctrl;
  late final TextEditingController _tempCtrl;
  late final TextEditingController _rrCtrl;
  late final TextEditingController _nameCtrl;
  late final TextEditingController _ageCtrl;
  late final TextEditingController _durationCtrl;

  static const _comorbidityOptions = <(String, String)>[
    ('diabetes', 'Diabetes Mellitus'),
    ('hypertension', 'Hypertension'),
    ('coronary_artery_disease', 'Coronary Artery Disease'),
    ('asthma_copd', 'Asthma / COPD'),
    ('immunocompromised', 'Immunocompromised'),
  ];

  static const _allergyOptions = <(String, String, bool)>[
    ('aspirin_nsaid', 'Aspirin / NSAID Allergy', true),
    ('penicillin', 'Penicillin Allergy', false),
    ('contrast_dye', 'Contrast Dye Allergy', false),
  ];

  static const _contraOptions = <(String, String, bool)>[
    ('active_bleeding', 'Active Bleeding / Hemorrhage', true),
    ('anticoagulant_use', 'Anticoagulant Therapy', false),
    ('peptic_ulcer', 'Peptic Ulcer Disease', false),
  ];

  @override
  void initState() {
    super.initState();
    _hrCtrl = TextEditingController();
    _bpSysCtrl = TextEditingController();
    _bpDiaCtrl = TextEditingController();
    _spo2Ctrl = TextEditingController();
    _tempCtrl = TextEditingController();
    _rrCtrl = TextEditingController();
    _nameCtrl = TextEditingController();
    _ageCtrl = TextEditingController();
    _durationCtrl = TextEditingController();
    _syncControllersFromValue(widget.value);
  }

  @override
  void didUpdateWidget(covariant ClinicalContextPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.syncRevision != widget.syncRevision) {
      _syncControllersFromValue(widget.value);
    }
  }

  void _syncControllersFromValue(ClinicalIntakeData data) {
    String fmtNum(double? v, {bool decimal = false}) {
      if (v == null) return '';
      return decimal ? v.toStringAsFixed(1) : v.toStringAsFixed(0);
    }

    _hrCtrl.text = fmtNum(data.vitals.hr);
    _bpSysCtrl.text = fmtNum(data.vitals.bpSys);
    _bpDiaCtrl.text = fmtNum(data.vitals.bpDia);
    _spo2Ctrl.text = fmtNum(data.vitals.spo2);
    _tempCtrl.text = fmtNum(data.vitals.temp, decimal: true);
    _rrCtrl.text = fmtNum(data.vitals.rr);
    _nameCtrl.text = data.demographics.name;
    _ageCtrl.text = data.demographics.age?.toString() ?? '';
    _durationCtrl.text = data.chronology.duration;
  }

  @override
  void dispose() {
    _hrCtrl.dispose();
    _bpSysCtrl.dispose();
    _bpDiaCtrl.dispose();
    _spo2Ctrl.dispose();
    _tempCtrl.dispose();
    _rrCtrl.dispose();
    _nameCtrl.dispose();
    _ageCtrl.dispose();
    _durationCtrl.dispose();
    super.dispose();
  }

  void _emitVitals() {
    final next = widget.value.copyWith(
      vitals: VitalsData(
        hr: double.tryParse(_hrCtrl.text.trim()),
        bpSys: double.tryParse(_bpSysCtrl.text.trim()),
        bpDia: double.tryParse(_bpDiaCtrl.text.trim()),
        spo2: double.tryParse(_spo2Ctrl.text.trim()),
        temp: double.tryParse(_tempCtrl.text.trim()),
        rr: double.tryParse(_rrCtrl.text.trim()),
      ),
    );
    widget.onChanged(next);
  }

  void _clearVitals() {
    _hrCtrl.clear();
    _bpSysCtrl.clear();
    _bpDiaCtrl.clear();
    _spo2Ctrl.clear();
    _tempCtrl.clear();
    _rrCtrl.clear();
    widget.onChanged(widget.value.copyWith(vitals: const VitalsData()));
  }

  void _emitDemographics({
    String? sex,
    String? smoking,
    bool? pregnancy,
    List<String>? comorbidities,
  }) {
    final cur = widget.value.demographics;
    widget.onChanged(
      widget.value.copyWith(
        demographics: DemographicsData(
          name: _nameCtrl.text,
          age: int.tryParse(_ageCtrl.text.trim()),
          sex: sex ?? cur.sex,
          smoking: smoking ?? cur.smoking,
          pregnancy: pregnancy ?? cur.pregnancy,
          comorbidities: comorbidities ?? cur.comorbidities,
        ),
      ),
    );
  }

  void _emitChronology({String? onset}) {
    widget.onChanged(
      widget.value.copyWith(
        chronology: ChronologyData(
          onset: onset ?? widget.value.chronology.onset,
          duration: _durationCtrl.text,
        ),
      ),
    );
  }

  void _toggleListItem(List<String> current, String key, bool isAllergy) {
    final updated = List<String>.from(current);
    if (updated.contains(key)) {
      updated.remove(key);
    } else {
      updated.add(key);
    }
    widget.onChanged(
      isAllergy
          ? widget.value.copyWith(allergies: updated)
          : widget.value.copyWith(contraindications: updated),
    );
  }

  static Color _newsTierColor(String tier, bool isDark) {
    switch (tier.toUpperCase()) {
      case 'CRITICAL':
        return const Color(0xFFEF4444);
      case 'HIGH':
        return const Color(0xFFF59E0B);
      case 'MODERATE':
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
    final isCompact = MediaQuery.sizeOf(context).width < 600;
    final newsPreview = widget.value.vitals.computeNews2Preview();
    final activeCount = widget.value.activeSectionCount;
    final newsColor = _newsTierColor(newsPreview.tier, isDark);

    final tabs = <(String, String, IconData, bool)>[
      ('Vitals & NEWS2', 'Vitals', Icons.monitor_heart_outlined, widget.value.vitals.hasAny),
      ('Demographics', 'Demographics', Icons.person_outline, widget.value.demographics.hasClinicalData),
      ('Chronology', 'Chronology', Icons.schedule_outlined, widget.value.chronology.hasCustomData),
      (
        'Allergies & Safety',
        'Safety',
        Icons.shield_outlined,
        widget.value.allergies.isNotEmpty || widget.value.contraindications.isNotEmpty,
      ),
    ];

    return Card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (isCompact)
            InkWell(
              borderRadius: BorderRadius.circular(14),
              onTap: () => setState(() => _expanded = !_expanded),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                child: Row(
                  children: [
                    Icon(Icons.tune_rounded, size: 18, color: colors.primary),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(
                            'Bedside Context',
                            style: theme.textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          if (newsPreview.hasVitals)
                            AnimatedCountPill(
                              text: 'NEWS2 ${newsPreview.score}',
                              backgroundColor: newsColor.withValues(alpha: 0.16),
                              foregroundColor: newsColor,
                              borderColor: newsColor.withValues(alpha: 0.45),
                            )
                          else if (activeCount > 0)
                            AnimatedCountPill(
                              text: '$activeCount active',
                              backgroundColor: colors.primaryContainer,
                              foregroundColor: colors.onPrimaryContainer,
                            )
                          else
                            Text(
                              'Vitals, Age, Allergies',
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: colors.onSurfaceVariant,
                                fontSize: 11.5,
                              ),
                            ),
                        ],
                      ),
                    ),
                    AnimatedRotation(
                      turns: _expanded ? 0.5 : 0.0,
                      duration: const Duration(milliseconds: 220),
                      child: Icon(
                        Icons.keyboard_arrow_down_rounded,
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            )
          else
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                alignment: WrapAlignment.spaceBetween,
                children: [
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Icon(Icons.tune_rounded, size: 18, color: colors.primary),
                      Text(
                        'Bedside Clinical Context',
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      if (newsPreview.hasVitals)
                        AnimatedCountPill(
                          text: 'NEWS2: ${newsPreview.score} (${newsPreview.tier})',
                          backgroundColor: newsColor.withValues(alpha: 0.16),
                          foregroundColor: newsColor,
                          borderColor: newsColor.withValues(alpha: 0.45),
                        ),
                      if (activeCount > 0)
                        AnimatedCountPill(
                          text: '$activeCount active',
                          backgroundColor: colors.primaryContainer,
                          foregroundColor: colors.onPrimaryContainer,
                        ),
                    ],
                  ),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      for (var i = 0; i < tabs.length; i++)
                        ChoiceChip(
                          avatar: Icon(
                            tabs[i].$3,
                            size: 15,
                            color: (_expanded && _activeTab == i)
                                ? colors.primary
                                : (tabs[i].$4
                                    ? colors.secondary
                                    : colors.onSurfaceVariant),
                          ),
                          label: Text(
                            tabs[i].$1,
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          selected: _expanded && _activeTab == i,
                          showCheckmark: false,
                          visualDensity: VisualDensity.compact,
                          onSelected: (_) {
                            setState(() {
                              if (_expanded && _activeTab == i) {
                                _expanded = false;
                              } else {
                                _activeTab = i;
                                _expanded = true;
                              }
                            });
                          },
                        ),
                      IconButton(
                        tooltip: _expanded ? 'Collapse parameters' : 'Expand parameters',
                        visualDensity: VisualDensity.compact,
                        icon: AnimatedRotation(
                          turns: _expanded ? 0.5 : 0.0,
                          duration: const Duration(milliseconds: 220),
                          child: const Icon(Icons.keyboard_arrow_down_rounded),
                        ),
                        onPressed: () => setState(() => _expanded = !_expanded),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          AnimatedSize(
            duration: const Duration(milliseconds: 260),
            curve: Curves.easeOutCubic,
            alignment: Alignment.topCenter,
            child: _expanded
                ? Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Divider(height: 1),
                      if (isCompact)
                        SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          padding: const EdgeInsets.fromLTRB(12, 10, 12, 0),
                          child: Row(
                            children: [
                              for (var i = 0; i < tabs.length; i++)
                                Padding(
                                  padding: const EdgeInsets.only(right: 6),
                                  child: ChoiceChip(
                                    avatar: Icon(
                                      tabs[i].$3,
                                      size: 15,
                                      color: _activeTab == i
                                          ? colors.primary
                                          : (tabs[i].$4
                                              ? colors.secondary
                                              : colors.onSurfaceVariant),
                                    ),
                                    label: Text(
                                      tabs[i].$2,
                                      style: const TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                    selected: _activeTab == i,
                                    showCheckmark: false,
                                    visualDensity: VisualDensity.compact,
                                    onSelected: (_) =>
                                        setState(() => _activeTab = i),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      Padding(
                        padding: EdgeInsets.all(isCompact ? 12 : 16),
                        child: AnimatedSwitcher(
                          duration: const Duration(milliseconds: 200),
                          switchInCurve: Curves.easeOutCubic,
                          switchOutCurve: Curves.easeInCubic,
                          layoutBuilder: (currentChild, previousChildren) =>
                              Stack(
                            alignment: Alignment.topLeft,
                            children: [
                              ...previousChildren,
                              ?currentChild,
                            ],
                          ),
                          child: SizedBox(
                            key: ValueKey(_activeTab),
                            width: double.infinity,
                            child: _buildActiveTab(context, newsPreview, newsColor),
                          ),
                        ),
                      ),
                    ],
                  )
                : const SizedBox.shrink(),
          ),
        ],
      ),
    );
  }

  Widget _buildActiveTab(
    BuildContext context,
    News2Summary newsPreview,
    Color newsColor,
  ) {
    switch (_activeTab) {
      case 0:
        return _buildVitalsTab(context, newsPreview, newsColor);
      case 1:
        return _buildDemographicsTab(context);
      case 2:
        return _buildChronologyTab(context);
      default:
        return _buildAllergiesTab(context);
    }
  }

  Widget _buildVitalsTab(
    BuildContext context,
    News2Summary newsPreview,
    Color newsColor,
  ) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return LayoutBuilder(
      builder: (context, constraints) {
        final fieldWidth = constraints.maxWidth < 480
            ? ((constraints.maxWidth - 10) / 2).clamp(120.0, 220.0)
            : 155.0;

        Widget numField(
          String label,
          String hint,
          TextEditingController ctrl, {
          String? suffix,
        }) {
          return SizedBox(
            width: fieldWidth,
            child: TextField(
              controller: ctrl,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              onChanged: (_) => _emitVitals(),
              decoration: InputDecoration(
                labelText: label,
                hintText: hint,
                suffixText: suffix,
                isDense: true,
              ),
            ),
          );
        }

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                numField('Heart Rate', 'e.g. 82', _hrCtrl, suffix: 'bpm'),
                numField('Systolic BP', 'e.g. 120', _bpSysCtrl, suffix: 'mmHg'),
                numField('Diastolic BP', 'e.g. 80', _bpDiaCtrl, suffix: 'mmHg'),
                numField('SpO2', 'e.g. 98', _spo2Ctrl, suffix: '%'),
                numField('Temp', 'e.g. 37.0', _tempCtrl, suffix: '°C'),
                numField('Resp Rate', 'e.g. 16', _rrCtrl, suffix: '/min'),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    decoration: BoxDecoration(
                      color: newsPreview.hasVitals
                          ? newsColor.withValues(alpha: 0.12)
                          : colors.surfaceContainerLow,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: newsPreview.hasVitals
                            ? newsColor.withValues(alpha: 0.4)
                            : colors.outlineVariant,
                      ),
                    ),
                    child: Text(
                      newsPreview.hasVitals
                          ? 'NEWS2 Score ${newsPreview.score} • ${newsPreview.riskLevel}'
                              '${newsPreview.alerts.isNotEmpty ? ' — ${newsPreview.alerts.join(', ')}' : ''}'
                          : 'Enter bedside vitals to compute continuous NEWS2 early-warning risk & FOL shock escalation.',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: newsPreview.hasVitals
                            ? newsColor
                            : colors.onSurfaceVariant,
                        fontWeight:
                            newsPreview.hasVitals ? FontWeight.w600 : FontWeight.w400,
                      ),
                    ),
                  ),
                ),
                if (newsPreview.hasVitals) ...[
                  const SizedBox(width: 8),
                  TextButton.icon(
                    onPressed: _clearVitals,
                    icon: const Icon(Icons.clear_rounded, size: 16),
                    label: const Text('Clear'),
                  ),
                ],
              ],
            ),
          ],
        );
      },
    );
  }

  Widget _buildDemographicsTab(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final demo = widget.value.demographics;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            SizedBox(
              width: 210,
              child: TextField(
                controller: _nameCtrl,
                onChanged: (_) => _emitDemographics(),
                decoration: const InputDecoration(
                  labelText: 'Patient Name / ID',
                  hintText: 'e.g. PT-1049 / Jane Doe',
                  isDense: true,
                ),
              ),
            ),
            SizedBox(
              width: 110,
              child: TextField(
                controller: _ageCtrl,
                keyboardType: TextInputType.number,
                onChanged: (_) => _emitDemographics(),
                decoration: const InputDecoration(
                  labelText: 'Age',
                  hintText: 'Years',
                  isDense: true,
                ),
              ),
            ),
            SizedBox(
              width: 150,
              child: DropdownButtonFormField<String>(
                initialValue: demo.sex,
                isExpanded: true,
                isDense: true,
                decoration: const InputDecoration(labelText: 'Sex', isDense: true),
                items: const [
                  DropdownMenuItem(
                    value: 'male',
                    child: Text('Male', overflow: TextOverflow.ellipsis),
                  ),
                  DropdownMenuItem(
                    value: 'female',
                    child: Text('Female', overflow: TextOverflow.ellipsis),
                  ),
                  DropdownMenuItem(
                    value: 'other',
                    child: Text('Other', overflow: TextOverflow.ellipsis),
                  ),
                ],
                onChanged: (v) {
                  if (v != null) _emitDemographics(sex: v);
                },
              ),
            ),
            SizedBox(
              width: 200,
              child: DropdownButtonFormField<String>(
                initialValue: demo.smoking,
                isExpanded: true,
                isDense: true,
                decoration: const InputDecoration(
                  labelText: 'Smoking Status',
                  isDense: true,
                ),
                items: const [
                  DropdownMenuItem(
                    value: 'never',
                    child: Text('Non-Smoker', overflow: TextOverflow.ellipsis),
                  ),
                  DropdownMenuItem(
                    value: 'former',
                    child: Text('Former Smoker', overflow: TextOverflow.ellipsis),
                  ),
                  DropdownMenuItem(
                    value: 'active',
                    child: Text('Active Smoker', overflow: TextOverflow.ellipsis),
                  ),
                ],
                onChanged: (v) {
                  if (v != null) _emitDemographics(smoking: v);
                },
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Text(
          'Chronic Comorbidities & Special Clinical States',
          style: theme.textTheme.labelMedium?.copyWith(
            color: colors.onSurfaceVariant,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            ..._comorbidityOptions.map((opt) {
              final selected = demo.comorbidities.contains(opt.$1);
              return FilterChip(
                label: Text(opt.$2),
                selected: selected,
                onSelected: (val) {
                  final updated = List<String>.from(demo.comorbidities);
                  if (val) {
                    if (!updated.contains(opt.$1)) updated.add(opt.$1);
                  } else {
                    updated.remove(opt.$1);
                  }
                  _emitDemographics(comorbidities: updated);
                },
              );
            }),
            FilterChip(
              label: const Text('Pregnant Patient'),
              selected: demo.pregnancy,
              selectedColor: const Color(0xFFF59E0B).withValues(alpha: 0.22),
              checkmarkColor: const Color(0xFFF59E0B),
              side: BorderSide(
                color: demo.pregnancy
                    ? const Color(0xFFF59E0B)
                    : colors.outlineVariant,
              ),
              onSelected: (val) => _emitDemographics(pregnancy: val),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildChronologyTab(BuildContext context) {
    final chrono = widget.value.chronology;
    return Wrap(
      spacing: 12,
      runSpacing: 10,
      children: [
        SizedBox(
          width: 330,
          child: DropdownButtonFormField<String>(
            initialValue: chrono.onset,
            isExpanded: true,
            isDense: true,
            decoration: const InputDecoration(
              labelText: 'Symptom Onset Speed',
              isDense: true,
            ),
            items: const [
              DropdownMenuItem(
                value: 'acute',
                child: Text('Acute (Hours to Days)', overflow: TextOverflow.ellipsis),
              ),
              DropdownMenuItem(
                value: 'hyperacute_sudden',
                child: Text(
                  'Hyperacute / Sudden (Minutes)',
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              DropdownMenuItem(
                value: 'subacute',
                child: Text('Subacute (1–3 Weeks)', overflow: TextOverflow.ellipsis),
              ),
              DropdownMenuItem(
                value: 'chronic',
                child: Text('Chronic (> 1 Month)', overflow: TextOverflow.ellipsis),
              ),
            ],
            onChanged: (v) {
              if (v != null) _emitChronology(onset: v);
            },
          ),
        ),
        SizedBox(
          width: 300,
          child: TextField(
            controller: _durationCtrl,
            onChanged: (_) => _emitChronology(),
            decoration: const InputDecoration(
              labelText: 'Duration Description',
              hintText: 'e.g. 45 minutes, 3 days, 2 weeks',
              isDense: true,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildAllergiesTab(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Documented allergies & contraindications are audited by FOL Rule R18 against emergency & prescription protocols.',
          style: theme.textTheme.bodySmall?.copyWith(
            color: colors.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            ..._allergyOptions.map((opt) {
              final selected = widget.value.allergies.contains(opt.$1);
              final critical = opt.$3;
              return FilterChip(
                label: Text(opt.$2),
                selected: selected,
                selectedColor: critical
                    ? colors.errorContainer
                    : colors.primaryContainer,
                checkmarkColor: critical ? colors.error : colors.primary,
                side: BorderSide(
                  color: selected && critical
                      ? colors.error
                      : colors.outlineVariant,
                ),
                onSelected: (_) =>
                    _toggleListItem(widget.value.allergies, opt.$1, true),
              );
            }),
            ..._contraOptions.map((opt) {
              final selected = widget.value.contraindications.contains(opt.$1);
              final critical = opt.$3;
              return FilterChip(
                label: Text(opt.$2),
                selected: selected,
                selectedColor: critical
                    ? colors.errorContainer
                    : colors.primaryContainer,
                checkmarkColor: critical ? colors.error : colors.primary,
                side: BorderSide(
                  color: selected && critical
                      ? colors.error
                      : colors.outlineVariant,
                ),
                onSelected: (_) =>
                    _toggleListItem(widget.value.contraindications, opt.$1, false),
              );
            }),
          ],
        ),
      ],
    );
  }
}
