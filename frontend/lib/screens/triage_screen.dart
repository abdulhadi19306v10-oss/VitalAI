import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/triage_models.dart';
import '../services/file_saver.dart';
import '../services/report_printer.dart';
import '../services/vital_api_client.dart';
import '../widgets/clinical_context_panel.dart';
import '../widgets/history_drawer.dart';
import '../widgets/symptom_selector.dart';
import '../widgets/triage_result_panel.dart';

typedef DocxSaver = Future<String> Function(Uint8List bytes, String fileName);
typedef ReportPrinter = Future<String> Function(
    String htmlContent, String fileName);

/// Main single-workspace clinical triage screen.
class TriageScreen extends StatefulWidget {
  final VitalApiClient apiClient;
  final DocxSaver? onSaveDocx;
  final ReportPrinter? onPrintReport;
  final bool isDarkMode;
  final VoidCallback? onToggleTheme;

  const TriageScreen({
    super.key,
    required this.apiClient,
    this.onSaveDocx,
    this.onPrintReport,
    this.isDarkMode = true,
    this.onToggleTheme,
  });

  @override
  State<TriageScreen> createState() => _TriageScreenState();
}

class _TriageScreenState extends State<TriageScreen> {
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  final GlobalKey _resultsAnchorKey = GlobalKey();

  List<SymptomItem> _symptoms = const [];
  final Set<String> _selectedKeys = {};
  final Set<String> _absentKeys = {};
  ClinicalIntakeData _clinicalContext = const ClinicalIntakeData();
  int _contextSyncRevision = 0;

  final List<ConsultationEntry> _sessionHistory = [];
  List<SavedConsultationRecord> _savedHistory = const [];
  bool _loadingHistory = false;
  bool _savingHistory = false;

  PredictResponse? _result;
  List<FollowUpSymptom> _liveFollowUps = const [];
  bool _loadingFollowUps = false;
  int _followUpSeq = 0;
  int _mobileTab = 0;
  late final PageController _mobilePageController;
  final ScrollController _mobileIntakeScroll = ScrollController();
  final ScrollController _mobileTriageScroll = ScrollController();
  ParseSymptomsResponse? _lastParseFeedback;
  bool _loadingCatalog = true;
  bool _predicting = false;
  bool _parsing = false;
  bool _transcribing = false;
  bool _exporting = false;
  String? _errorMessage;
  bool _connected = false;
  bool _llmConfiguredOnBackend = false;
  String? _llmProvider;
  bool _localSttAvailable = false;
  String _sessionLlmKey = '';

  @override
  void initState() {
    super.initState();
    _mobilePageController = PageController(initialPage: _mobileTab);
    _loadInitialCatalog();
  }

  @override
  void dispose() {
    _mobilePageController.dispose();
    _mobileIntakeScroll.dispose();
    _mobileTriageScroll.dispose();
    super.dispose();
  }

  void _goToMobileTab(int index, {bool haptic = true}) {
    if (haptic) HapticFeedback.selectionClick();
    FocusManager.instance.primaryFocus?.unfocus();
    if (_mobileTab != index) {
      setState(() => _mobileTab = index);
    }
    if (_mobilePageController.hasClients &&
        (_mobilePageController.page?.round() ?? _mobileTab) != index) {
      _mobilePageController.animateToPage(
        index,
        duration: const Duration(milliseconds: 280),
        curve: Curves.easeOutCubic,
      );
    }
  }

  Future<void> _loadInitialCatalog() async {
    setState(() {
      _loadingCatalog = true;
      _errorMessage = null;
    });
    try {
      final health = await widget.apiClient.fetchHealth();
      final catalog = await widget.apiClient.fetchSymptoms();
      if (!mounted) return;
      setState(() {
        _connected = health.modelLoaded;
        _llmConfiguredOnBackend = health.llmTranslatorConfigured;
        _llmProvider = health.llmProvider;
        _localSttAvailable = health.localSttAvailable;
        _symptoms = catalog;
        _loadingCatalog = false;
      });
      _loadPersistentHistory();
    } catch (err) {
      if (!mounted) return;
      setState(() {
        _connected = false;
        _loadingCatalog = false;
        _errorMessage =
            'Cannot reach backend at ${widget.apiClient.baseUrl}. Start FastAPI (`uvicorn backend.api.app:app`) and tap Retry.';
      });
    }
  }

  Future<void> _loadPersistentHistory() async {
    if (!_connected) return;
    setState(() => _loadingHistory = true);
    try {
      final list = await widget.apiClient.fetchHistory();
      if (!mounted) return;
      setState(() {
        _savedHistory = list;
        _loadingHistory = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _loadingHistory = false);
    }
  }

  Future<void> _refreshLiveFollowUps() async {
    if (!_connected || _selectedKeys.isEmpty) {
      setState(() {
        _liveFollowUps = const [];
        _loadingFollowUps = false;
      });
      return;
    }
    final seq = ++_followUpSeq;
    setState(() => _loadingFollowUps = true);
    try {
      final items = await widget.apiClient.suggestFollowUps(
        _selectedKeys.toList(),
        absentSymptoms: _absentKeys.toList(),
      );
      if (!mounted || seq != _followUpSeq) return;
      setState(() {
        _liveFollowUps = items;
        _loadingFollowUps = false;
      });
    } catch (_) {
      if (!mounted || seq != _followUpSeq) return;
      setState(() => _loadingFollowUps = false);
    }
  }

  void _toggleSymptom(String key) {
    HapticFeedback.selectionClick();
    setState(() {
      if (_selectedKeys.contains(key)) {
        _selectedKeys.remove(key);
      } else {
        _selectedKeys.add(key);
        _absentKeys.remove(key);
      }
      if (_selectedKeys.isEmpty) {
        _liveFollowUps = const [];
      }
    });
    if (_result == null && _selectedKeys.isNotEmpty) {
      _refreshLiveFollowUps();
    }
  }

  void _applyPreset(List<String> keys) {
    setState(() {
      _selectedKeys
        ..clear()
        ..addAll(keys);
      _absentKeys.clear();
      _lastParseFeedback = null;
    });
    if (_connected) {
      _runPrediction();
    }
  }

  Future<void> _handleBulkExtract(String text, bool autoAssess) async {
    if (!_connected) return;
    setState(() {
      _parsing = true;
      _errorMessage = null;
    });
    try {
      final parsed = await widget.apiClient.parseSymptoms(
        text,
        apiKey: _sessionLlmKey,
      );
      if (!mounted) return;
      setState(() {
        _parsing = false;
        _lastParseFeedback = parsed;
        for (final item in parsed.matchedSymptoms) {
          _selectedKeys.add(item.key);
          _absentKeys.remove(item.key);
        }
      });
      if (parsed.matchedSymptoms.isEmpty) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            const SnackBar(
              content: Text('No dataset symptoms matched that description.'),
            ),
          );
        return;
      }
      if (autoAssess && _selectedKeys.isNotEmpty) {
        await _runPrediction();
      } else if (_result == null && _selectedKeys.isNotEmpty) {
        await _refreshLiveFollowUps();
      }
    } catch (err) {
      if (!mounted) return;
      setState(() {
        _parsing = false;
        _errorMessage = err.toString();
      });
    }
  }

  Future<TranscribeResponse?> _handleTranscribeAudio(
    Uint8List audioBytes,
    String filename,
    String engine,
  ) async {
    if (!_connected) return null;
    setState(() {
      _transcribing = true;
      _errorMessage = null;
    });
    try {
      final result = await widget.apiClient.transcribeAudio(
        audioBytes,
        filename: filename,
        engine: engine,
        apiKey: _sessionLlmKey,
      );
      if (!mounted) return null;
      setState(() => _transcribing = false);
      return result;
    } catch (err) {
      if (!mounted) return null;
      setState(() {
        _transcribing = false;
        _errorMessage = 'Voice transcription failed: $err';
      });
      return null;
    }
  }

  void _clearAllWithUndo() {
    if (_selectedKeys.isEmpty && _result == null && _absentKeys.isEmpty) return;
    HapticFeedback.lightImpact();
    final previousKeys = Set<String>.from(_selectedKeys);
    final previousAbsent = Set<String>.from(_absentKeys);
    final previousResult = _result;
    setState(() {
      _selectedKeys.clear();
      _absentKeys.clear();
      _liveFollowUps = const [];
      _result = null;
      _lastParseFeedback = null;
    });
    if (MediaQuery.sizeOf(context).width < 600 && _mobileTab != 0) {
      _goToMobileTab(0, haptic: false);
    }
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text('Cleared ${previousKeys.length} symptom(s)'),
          duration: const Duration(seconds: 4),
          action: SnackBarAction(
            label: 'Undo',
            onPressed: () {
              setState(() {
                _selectedKeys
                  ..clear()
                  ..addAll(previousKeys);
                _absentKeys
                  ..clear()
                  ..addAll(previousAbsent);
                _result = previousResult;
              });
            },
          ),
        ),
      );
  }

  void _addFollowUpSymptom(String key) {
    if (_selectedKeys.contains(key)) return;
    HapticFeedback.selectionClick();
    setState(() {
      _selectedKeys.add(key);
      _absentKeys.remove(key);
    });
    if (_result != null) {
      _runPrediction();
    } else {
      _refreshLiveFollowUps();
    }
  }

  void _markSymptomAbsent(String key) {
    HapticFeedback.selectionClick();
    setState(() {
      _selectedKeys.remove(key);
      _absentKeys.add(key);
    });
    if (_selectedKeys.isNotEmpty) {
      if (_result != null) {
        _runPrediction();
      } else {
        _refreshLiveFollowUps();
      }
    }
  }

  void _removeAbsentSymptom(String key) {
    setState(() => _absentKeys.remove(key));
    if (_selectedKeys.isNotEmpty) {
      if (_result != null) {
        _runPrediction();
      } else {
        _refreshLiveFollowUps();
      }
    }
  }

  Future<void> _runPrediction() async {
    if (_selectedKeys.isEmpty) return;
    HapticFeedback.mediumImpact();
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      _predicting = true;
      _errorMessage = null;
    });
    try {
      final snapshotKeys = Set<String>.from(_selectedKeys);
      final snapshotAbsent = Set<String>.from(_absentKeys);
      final snapshotCtx = _clinicalContext;
      final response = await widget.apiClient.predict(
        snapshotKeys.toList(),
        absentSymptoms: snapshotAbsent.toList(),
        context: snapshotCtx.hasAny ? snapshotCtx : null,
      );
      if (!mounted) return;
      final isPhone = MediaQuery.sizeOf(context).width < 600;
      setState(() {
        _result = response;
        _predicting = false;
        _sessionHistory.removeWhere(
          (e) =>
              e.symptoms.length == snapshotKeys.length &&
              e.symptoms.containsAll(snapshotKeys),
        );
        _sessionHistory.insert(
          0,
          ConsultationEntry(
            timestamp: DateTime.now(),
            symptoms: snapshotKeys,
            absentSymptoms: snapshotAbsent,
            context: snapshotCtx,
            response: response,
          ),
        );
        if (_sessionHistory.length > 6) {
          _sessionHistory.removeLast();
        }
      });
      if (isPhone) {
        _goToMobileTab(1, haptic: false);
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && _mobileTriageScroll.hasClients) {
            _mobileTriageScroll.jumpTo(0);
          }
        });
      } else {
        // On mid-width screens, smoothly bring the results & follow-ups into view.
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted) return;
          final width = MediaQuery.of(context).size.width;
          final anchorCtx = _resultsAnchorKey.currentContext;
          if (width < 880 && anchorCtx != null) {
            Scrollable.ensureVisible(
              anchorCtx,
              duration: const Duration(milliseconds: 350),
              curve: Curves.easeOutCubic,
            );
          }
        });
      }
    } catch (err) {
      if (!mounted) return;
      setState(() {
        _predicting = false;
        _errorMessage = err.toString();
      });
    }
  }

  Future<void> _saveToPersistentHistory(PredictResponse data) async {
    final top = data.predictions.isNotEmpty ? data.predictions.first : null;
    final pName = _clinicalContext.demographics.name.trim().isNotEmpty
        ? _clinicalContext.demographics.name.trim()
        : 'Patient';
    final record = SavedConsultationRecord(
      patientName: pName,
      primaryDisease: top?.displayName ?? 'Unknown',
      primaryProbability: top?.probability ?? 0.0,
      urgency: data.triage.urgency,
      specialist: data.triage.specialist,
      symptoms: data.normalizedSymptoms,
      absentSymptoms: _absentKeys.toList(),
      vitals: _clinicalContext.vitals,
      demographics: _clinicalContext.demographics,
      chronology: _clinicalContext.chronology,
      allergies: _clinicalContext.allergies,
      contraindications: _clinicalContext.contraindications,
      news2Score: data.triage.news2?.score ?? 0,
      news2Tier: data.triage.news2?.tier ?? 'LOW',
    );

    setState(() => _savingHistory = true);
    try {
      final saved = await widget.apiClient.saveHistory(record);
      if (!mounted) return;
      setState(() {
        _savingHistory = false;
        _savedHistory = [
          saved,
          ..._savedHistory.where((r) => r.id != saved.id),
        ];
      });
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text('Saved consultation (${saved.patientName}) to History'),
            duration: const Duration(seconds: 3),
          ),
        );
    } catch (err) {
      if (!mounted) return;
      setState(() => _savingHistory = false);
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text('Save failed: $err')));
    }
  }

  void _restoreSavedConsultation(SavedConsultationRecord rec) {
    // Explicitly replace ALL context fields so previous patient data never leaks!
    setState(() {
      _selectedKeys
        ..clear()
        ..addAll(rec.symptoms);
      _absentKeys
        ..clear()
        ..addAll(rec.absentSymptoms);
      _clinicalContext = ClinicalIntakeData(
        vitals: rec.vitals,
        demographics: rec.demographics,
        chronology: rec.chronology,
        allergies: List<String>.from(rec.allergies),
        contraindications: List<String>.from(rec.contraindications),
      );
      _contextSyncRevision++;
    });
    if (_selectedKeys.isNotEmpty && _connected) {
      _runPrediction();
    }
  }

  Future<void> _deleteSavedConsultation(String id) async {
    try {
      await widget.apiClient.deleteHistory(id);
      if (!mounted) return;
      setState(() {
        _savedHistory = _savedHistory.where((r) => r.id != id).toList();
      });
    } catch (err) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text('Delete failed: $err')));
    }
  }

  Future<void> _copySummary(PredictResponse data) async {
    final displayByKey = {for (final s in _symptoms) s.key: s.displayName};
    final symNames = data.normalizedSymptoms
        .map((k) => displayByKey[k] ?? k)
        .join(', ');
    final top = data.predictions.isNotEmpty ? data.predictions.first : null;
    final lines = <String>[
      'VitalAI Clinical Triage Note',
      'Urgency: ${data.triage.urgency.toUpperCase()} | Specialist: ${data.triage.specialist}',
      if (data.triage.news2 != null && data.triage.news2!.hasVitals)
        'NEWS2: ${data.triage.news2!.score} (${data.triage.news2!.tier}) — ${data.triage.news2!.riskLevel}',
      'Symptoms: $symNames',
      if (top != null)
        'Primary Assessment: ${top.displayName} (${(top.probability * 100).toStringAsFixed(1)}%)',
      if (data.triage.redFlags.isNotEmpty)
        'Red Flags: ${data.triage.redFlags.join('; ')}',
      if (data.triage.contraindications.isNotEmpty)
        'Contraindications: ${data.triage.contraindications.join('; ')}',
      if (data.triage.demographicAlerts.isNotEmpty)
        'Risk Factors: ${data.triage.demographicAlerts.join('; ')}',
      'Reasoning: ${data.primaryReasoning}',
      if (data.predictions.length > 1)
        'Differentials: ${data.predictions.skip(1).map((c) => '${c.displayName} (${(c.probability * 100).toStringAsFixed(1)}%)').join(', ')}',
      if (data.triage.immediateActions.isNotEmpty)
        'Next Steps: ${data.triage.immediateActions.join(' | ')}',
    ];
    await Clipboard.setData(ClipboardData(text: lines.join('\n')));
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        const SnackBar(
          content: Text('Clinical triage summary copied to clipboard'),
          duration: Duration(seconds: 3),
        ),
      );
  }

  String _buildPrintableHtml(PredictResponse data) {
    final esc = const HtmlEscape();
    final displayByKey = {for (final s in _symptoms) s.key: s.displayName};
    final symNames = data.normalizedSymptoms
        .map((k) => displayByKey[k] ?? k)
        .join(', ');
    final demo = _clinicalContext.demographics;
    final pName = demo.name.trim().isNotEmpty ? demo.name.trim() : 'Patient';
    final news = data.triage.news2;
    final now = DateTime.now().toIso8601String().substring(0, 16).replaceAll('T', ' ');

    final predRows = data.predictions
        .map(
          (p) =>
              '<tr><td>#${p.rank} ${esc.convert(p.displayName)}</td>'
              '<td>${(p.probability * 100).toStringAsFixed(1)}%</td>'
              '<td>${esc.convert(p.baseUrgency)}</td>'
              '<td>${esc.convert(p.reasoningSummary)}</td></tr>',
        )
        .join();
    final actionsLi = data.triage.immediateActions
        .map((a) => '<li>${esc.convert(a)}</li>')
        .join();
    final alertsLi = [
      ...data.triage.redFlags.map((e) => '<strong>RED FLAG:</strong> ${esc.convert(e)}'),
      ...data.triage.contraindications.map((e) => '<strong>CONTRAINDICATION:</strong> ${esc.convert(e)}'),
      ...data.triage.demographicAlerts.map((e) => '<strong>PATIENT RISK:</strong> ${esc.convert(e)}'),
    ].map((x) => '<li>$x</li>').join();
    final traceLi = data.inferenceTrace
        .map((t) => '<li><code>${esc.convert(t.ruleName)}</code>: ${esc.convert(t.explanation)}</li>')
        .join();

    return '''<!DOCTYPE html>
<html lang="en">
<head>
<meta charset="utf-8"/>
<title>VitalAI Clinical Triage Report</title>
<style>
  body { font-family: -apple-system, Segoe UI, sans-serif; color: #0F172A; margin: 28px; line-height: 1.45; }
  h1 { color: #0F766E; margin: 0 0 4px; font-size: 20px; }
  .meta { font-size: 12px; color: #475569; margin-bottom: 16px; border-bottom: 2px solid #0F766E; padding-bottom: 10px; }
  .banner { padding: 12px 14px; border: 1.5px solid #0F766E; border-radius: 8px; background: #F8FAFC; margin-bottom: 14px; }
  h2 { font-size: 13px; text-transform: uppercase; letter-spacing: 0.4px; color: #0F766E; margin: 14px 0 6px; }
  table { width: 100%; border-collapse: collapse; font-size: 12.5px; }
  th, td { border: 1px solid #CBD5E1; padding: 6px 8px; text-align: left; }
  th { background: #F1F5F9; }
  ul { margin: 4px 0 10px 18px; font-size: 12.5px; }
  .sig { margin-top: 28px; border-top: 1px solid #94A3B8; padding-top: 10px; display: flex; justify-content: space-between; font-size: 12px; }
  .disc { margin-top: 14px; font-size: 11px; color: #64748B; text-align: center; }
</style>
</head>
<body>
  <h1>VitalAI — Clinical Decision Support &amp; Triage Report</h1>
  <div class="meta">
    Patient: <strong>${esc.convert(pName)}</strong>
    &nbsp;|&nbsp; Age/Sex: ${demo.age ?? '--'} / ${esc.convert(demo.sex)}
    &nbsp;|&nbsp; Generated: $now
    ${news != null && news.hasVitals ? '&nbsp;|&nbsp; <strong>NEWS2: ${news.score} (${esc.convert(news.tier)})</strong>' : ''}
  </div>
  <div class="banner">
    <div><strong>TRIAGE URGENCY:</strong> ${esc.convert(data.triage.urgency.toUpperCase())} &nbsp;—&nbsp; <strong>Specialist:</strong> ${esc.convert(data.triage.specialist)}</div>
    <div style="margin-top:4px;"><strong>Symptoms:</strong> ${esc.convert(symNames)}</div>
    <div style="margin-top:4px;"><strong>Rationale:</strong> ${esc.convert(data.primaryReasoning)}</div>
  </div>
  ${alertsLi.isNotEmpty ? '<h2>Clinical Alerts &amp; Contraindications</h2><ul>$alertsLi</ul>' : ''}
  <h2>Immediate Action Protocol</h2>
  <ul>$actionsLi</ul>
  <h2>Ranked Differential Diagnosis</h2>
  <table><thead><tr><th>Condition</th><th>Probability</th><th>Base Urgency</th><th>Reasoning</th></tr></thead><tbody>$predRows</tbody></table>
  <h2>First-Order Logic Inference Trace (${data.inferenceTrace.length} Rules)</h2>
  <ul>$traceLi</ul>
  <div class="sig">
    <div>Attending Physician: ____________________________</div>
    <div>License / Reg: ____________________</div>
    <div>Date: ______________</div>
  </div>
  <div class="disc">${esc.convert(data.disclaimer)}</div>
</body>
</html>''';
  }

  Future<void> _printReport(PredictResponse data) async {
    try {
      final html = _buildPrintableHtml(data);
      final printer = widget.onPrintReport ?? printClinicalReportHtml;
      final msg = await printer(html, 'vitalai_clinical_report.html');
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(msg)));
    } catch (err) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text('Print report failed: $err')));
    }
  }

  Future<void> _exportWordNote(PredictResponse data) async {
    final prefilled = _clinicalContext.demographics.name.trim();
    final patientName = await showDialog<String>(
      context: context,
      builder: (ctx) => _TextPromptDialog(
        title: 'Download Consultation Sheet (.docx)',
        labelText: 'Patient Name / ID (optional)',
        hintText: 'Leave blank for handwritten fill-in',
        initialValue: prefilled,
        confirmLabel: 'Download .docx',
        confirmIcon: Icons.download_outlined,
      ),
    );
    if (patientName == null || !mounted) return;

    setState(() => _exporting = true);
    try {
      final bytes = await widget.apiClient.exportDocx(
        data.normalizedSymptoms,
        patientName: patientName,
        absentSymptoms: _absentKeys.toList(),
        context: _clinicalContext.hasAny ? _clinicalContext : null,
      );
      final saver = widget.onSaveDocx ?? saveDocumentBytes;
      final savedMsg = await saver(bytes, 'vitalai_consultation_note.docx');
      if (!mounted) return;
      setState(() => _exporting = false);
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(savedMsg),
            duration: const Duration(seconds: 4),
          ),
        );
    } catch (err) {
      if (!mounted) return;
      setState(() => _exporting = false);
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(content: Text('Export failed: $err')),
        );
    }
  }

  Future<void> _editSettings() async {
    final result = await showDialog<_SettingsResult>(
      context: context,
      builder: (ctx) => _SettingsDialog(
        initialUrl: widget.apiClient.baseUrl,
        initialApiKey: _sessionLlmKey,
      ),
    );
    if (result == null) return;
    setState(() => _sessionLlmKey = result.apiKey);
    if (result.url.isNotEmpty && result.url != widget.apiClient.baseUrl) {
      widget.apiClient.baseUrl = result.url;
      await _loadInitialCatalog();
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final isDark = widget.isDarkMode || theme.brightness == Brightness.dark;
    final isPhone = MediaQuery.sizeOf(context).width < 600;
    final displayByKey = {for (final s in _symptoms) s.key: s.displayName};

    final selector = SymptomSelector(
      allSymptoms: _symptoms,
      selectedKeys: _selectedKeys,
      isLoading: _predicting,
      isParsing: _parsing,
      isTranscribing: _transcribing,
      canSubmit: _selectedKeys.isNotEmpty && _connected,
      llmReady: _llmConfiguredOnBackend || _sessionLlmKey.isNotEmpty,
      llmProvider: _llmProvider,
      localSttAvailable: _localSttAvailable,
      lastParseFeedback: _lastParseFeedback,
      hideInlineSubmit: isPhone,
      onToggleSymptom: _toggleSymptom,
      onApplyPreset: _applyPreset,
      onBulkExtract: _handleBulkExtract,
      onTranscribeAudio: _handleTranscribeAudio,
      onClearAll: _clearAllWithUndo,
      onSubmit: _runPrediction,
    );

    final results = KeyedSubtree(
      key: _resultsAnchorKey,
      child: TriageResultPanel(
        result: _result,
        selectedSymptoms: _selectedKeys,
        absentSymptoms: _absentKeys,
        liveFollowUps: _liveFollowUps,
        isLoadingFollowUps: _loadingFollowUps,
        symptomDisplayByKey: displayByKey,
        isExporting: _exporting,
        isSavingHistory: _savingHistory,
        onAddFollowUpSymptom: _addFollowUpSymptom,
        onMarkSymptomAbsent: _markSymptomAbsent,
        onRemoveAbsentSymptom: _removeAbsentSymptom,
        onRunTriageNow: (_selectedKeys.isNotEmpty && _connected && !_predicting)
            ? _runPrediction
            : null,
        onCopySummary: _copySummary,
        onExportWord: _exportWordNote,
        onSaveHistory: _saveToPersistentHistory,
        onPrintReport: _printReport,
      ),
    );

    final errorBanner = _errorMessage != null
        ? Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: MaterialBanner(
              content: Text(_errorMessage!),
              backgroundColor:
                  isDark ? const Color(0xFF281216) : const Color(0xFFFEF2F2),
              actions: [
                TextButton(
                  onPressed: _loadInitialCatalog,
                  child: const Text('Retry'),
                ),
              ],
            ),
          )
        : const SizedBox.shrink();

    final recentStrip = _sessionHistory.isNotEmpty
        ? Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  Text(
                    'Recent:',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(width: 8),
                  ..._sessionHistory.map((entry) {
                    final top = entry.response.predictions.first;
                    final pct = (top.probability * 100).toStringAsFixed(0);
                    return Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ActionChip(
                        label: Text(
                          '${top.disease} ($pct%)',
                          style: const TextStyle(fontSize: 12),
                        ),
                        visualDensity: VisualDensity.compact,
                        onPressed: () {
                          setState(() {
                            _selectedKeys
                              ..clear()
                              ..addAll(entry.symptoms);
                            _absentKeys
                              ..clear()
                              ..addAll(entry.absentSymptoms);
                            _clinicalContext = entry.context;
                            _contextSyncRevision++;
                            _result = entry.response;
                          });
                          if (isPhone) _goToMobileTab(1);
                        },
                      ),
                    );
                  }),
                ],
              ),
            ),
          )
        : const SizedBox.shrink();

    final hasTriageBadge = _result != null || _liveFollowUps.isNotEmpty;

    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onTap: () => FocusManager.instance.primaryFocus?.unfocus(),
      child: Scaffold(
        key: _scaffoldKey,
        // Prevent right-edge drawer drag from competing with horizontal PageView swipes on phones
        endDrawerEnableOpenDragGesture: !isPhone,
        endDrawer: HistoryDrawer(
          records: _savedHistory,
          isLoading: _loadingHistory,
          onRefresh: _loadPersistentHistory,
          onRestore: _restoreSavedConsultation,
          onDelete: _deleteSavedConsultation,
        ),
        appBar: AppBar(
          titleSpacing: isPhone ? 12 : null,
          title: Row(
            children: [
              Container(
                width: isPhone ? 30 : 34,
                height: isPhone ? 30 : 34,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [colors.primary, colors.secondary],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(
                  Icons.local_hospital_rounded,
                  color: Colors.white,
                  size: isPhone ? 17 : 19,
                ),
              ),
              const SizedBox(width: 9),
              Flexible(
                child: Text(
                  isPhone ? 'VitalAI' : 'VitalAI Clinical Triage',
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: isPhone ? 18 : null,
                  ),
                ),
              ),
            ],
          ),
          actions: [
            if (isPhone)
              IconButton(
                tooltip: 'History (${_savedHistory.length})',
                onPressed: () {
                  HapticFeedback.selectionClick();
                  _loadPersistentHistory();
                  _scaffoldKey.currentState?.openEndDrawer();
                },
                icon: Badge(
                  isLabelVisible: _savedHistory.isNotEmpty,
                  label: Text('${_savedHistory.length}'),
                  child: const Icon(Icons.history_rounded),
                ),
              )
            else
              TextButton.icon(
                onPressed: () {
                  _loadPersistentHistory();
                  _scaffoldKey.currentState?.openEndDrawer();
                },
                icon: const Icon(Icons.history_rounded, size: 18),
                label: Text('History (${_savedHistory.length})'),
              ),
            IconButton(
              tooltip: isDark ? 'Switch to Light Mode' : 'Switch to Dark Mode',
              icon: Icon(
                isDark ? Icons.light_mode_outlined : Icons.dark_mode_outlined,
              ),
              onPressed: () {
                HapticFeedback.selectionClick();
                widget.onToggleTheme?.call();
              },
            ),
            IconButton(
              tooltip: 'API & AI Translator Settings',
              icon: const Icon(Icons.settings_outlined),
              onPressed: _editSettings,
            ),
          ],
        ),
        body: _loadingCatalog
            ? const Center(child: CircularProgressIndicator())
            : isPhone
                ? Column(
                    children: [
                      Expanded(
                        child: PageView(
                          controller: _mobilePageController,
                          physics: const BouncingScrollPhysics(),
                          onPageChanged: (idx) {
                            HapticFeedback.selectionClick();
                            FocusManager.instance.primaryFocus?.unfocus();
                            setState(() => _mobileTab = idx);
                          },
                          children: [
                            // Page 0: Symptoms & Bedside Context (swipe left -> Triage & Q&A)
                            RefreshIndicator(
                              onRefresh: _loadInitialCatalog,
                              child: SingleChildScrollView(
                                key: const PageStorageKey('mobile_intake'),
                                controller: _mobileIntakeScroll,
                                physics: const ClampingScrollPhysics(
                                  parent: AlwaysScrollableScrollPhysics(),
                                ),
                                keyboardDismissBehavior:
                                    ScrollViewKeyboardDismissBehavior.onDrag,
                                padding:
                                    const EdgeInsets.fromLTRB(12, 10, 12, 20),
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    errorBanner,
                                    ClinicalContextPanel(
                                      value: _clinicalContext,
                                      syncRevision: _contextSyncRevision,
                                      onChanged: (next) => setState(
                                          () => _clinicalContext = next),
                                    ),
                                    const SizedBox(height: 10),
                                    recentStrip,
                                    selector,
                                  ],
                                ),
                              ),
                            ),
                            // Page 1: Guided Intake Q&A & Triage Results (firmly bounded scroll, swipe right -> Symptoms)
                            SingleChildScrollView(
                              key: const PageStorageKey('mobile_triage'),
                              controller: _mobileTriageScroll,
                              physics: const ClampingScrollPhysics(),
                              keyboardDismissBehavior:
                                  ScrollViewKeyboardDismissBehavior.onDrag,
                              padding:
                                  const EdgeInsets.fromLTRB(12, 10, 12, 20),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                crossAxisAlignment:
                                    CrossAxisAlignment.stretch,
                                children: [
                                  errorBanner,
                                  if (_selectedKeys.isNotEmpty)
                                    Padding(
                                      padding:
                                          const EdgeInsets.only(bottom: 8),
                                      child: Wrap(
                                        alignment:
                                            WrapAlignment.spaceBetween,
                                        crossAxisAlignment:
                                            WrapCrossAlignment.center,
                                        spacing: 8,
                                        runSpacing: 4,
                                        children: [
                                          TextButton.icon(
                                            onPressed: () =>
                                                _goToMobileTab(0),
                                            icon: const Icon(
                                                Icons.arrow_back_rounded,
                                                size: 17),
                                            label: Text(
                                                'Symptoms (${_selectedKeys.length})'),
                                            style: TextButton.styleFrom(
                                              visualDensity:
                                                  VisualDensity.compact,
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                      horizontal: 6),
                                            ),
                                          ),
                                          if (_result != null)
                                            TextButton(
                                              onPressed: _clearAllWithUndo,
                                              style: TextButton.styleFrom(
                                                visualDensity:
                                                    VisualDensity.compact,
                                                padding: const EdgeInsets
                                                    .symmetric(horizontal: 8),
                                              ),
                                              child: const Text('New Case'),
                                            ),
                                        ],
                                      ),
                                    ),
                                  results,
                                  if (_result == null &&
                                      _selectedKeys.isEmpty) ...[
                                    const SizedBox(height: 12),
                                    Center(
                                      child: FilledButton.tonalIcon(
                                        onPressed: () => _goToMobileTab(0),
                                        icon: const Icon(
                                            Icons.arrow_back_rounded,
                                            size: 17),
                                        label: const Text(
                                            'Swipe right or tap to add symptoms'),
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      // Smoothly animated sticky bottom action bar on phone Intake page
                      AnimatedSize(
                        duration: const Duration(milliseconds: 220),
                        curve: Curves.easeOutCubic,
                        child: (_mobileTab == 0 && _selectedKeys.isNotEmpty)
                            ? Container(
                                padding:
                                    const EdgeInsets.fromLTRB(12, 8, 12, 8),
                                decoration: BoxDecoration(
                                  color: colors.surface,
                                  border: Border(
                                    top: BorderSide(
                                        color: colors.outlineVariant),
                                  ),
                                ),
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    if (_result == null &&
                                        _liveFollowUps.isNotEmpty)
                                      Padding(
                                        padding:
                                            const EdgeInsets.only(bottom: 6),
                                        child: Row(
                                          mainAxisAlignment:
                                              MainAxisAlignment.center,
                                          children: [
                                            Icon(Icons.swipe_left_rounded,
                                                size: 14,
                                                color: colors.primary),
                                            const SizedBox(width: 5),
                                            Flexible(
                                              child: Text(
                                                '${_liveFollowUps.length} follow-up questions — swipe left or tap Q&A',
                                                overflow: TextOverflow.ellipsis,
                                                maxLines: 1,
                                                style: TextStyle(
                                                  fontSize: 11.5,
                                                  fontWeight: FontWeight.w600,
                                                  color:
                                                      colors.onSurfaceVariant,
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    Row(
                                      children: [
                                        if (_result == null &&
                                            (_liveFollowUps.isNotEmpty ||
                                                _loadingFollowUps)) ...[
                                          OutlinedButton.icon(
                                            onPressed: () => _goToMobileTab(1),
                                            icon: _loadingFollowUps
                                                ? const SizedBox(
                                                    width: 14,
                                                    height: 14,
                                                    child:
                                                        CircularProgressIndicator(
                                                            strokeWidth: 2),
                                                  )
                                                : Icon(Icons.quiz_outlined,
                                                    size: 17,
                                                    color: colors.primary),
                                            label: Text(
                                              _liveFollowUps.isNotEmpty
                                                  ? 'Q&A (${_liveFollowUps.length})'
                                                  : 'Q&A',
                                              style: const TextStyle(
                                                fontWeight: FontWeight.w700,
                                              ),
                                            ),
                                            style: OutlinedButton.styleFrom(
                                              minimumSize: const Size(0, 46),
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                      horizontal: 12),
                                            ),
                                          ),
                                          const SizedBox(width: 8),
                                        ],
                                        Expanded(
                                          child: FilledButton.icon(
                                            onPressed: _connected &&
                                                    !_predicting
                                                ? _runPrediction
                                                : null,
                                            icon: _predicting
                                                ? SizedBox(
                                                    width: 18,
                                                    height: 18,
                                                    child:
                                                        CircularProgressIndicator(
                                                      strokeWidth: 2,
                                                      color: colors.onPrimary,
                                                    ),
                                                  )
                                                : const Icon(
                                                    Icons
                                                        .medical_services_outlined,
                                                    size: 18,
                                                  ),
                                            label: Text(
                                              _predicting
                                                  ? 'Evaluating...'
                                                  : 'Assess Triage (${_selectedKeys.length})',
                                              style: const TextStyle(
                                                  fontWeight: FontWeight.w700),
                                            ),
                                            style: FilledButton.styleFrom(
                                              minimumSize:
                                                  const Size.fromHeight(46),
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              )
                            : const SizedBox.shrink(),
                      ),
                    ],
                  )
                : SingleChildScrollView(
                    padding: const EdgeInsets.all(16),
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 1240),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            errorBanner,
                            ClinicalContextPanel(
                              value: _clinicalContext,
                              syncRevision: _contextSyncRevision,
                              onChanged: (next) =>
                                  setState(() => _clinicalContext = next),
                            ),
                            const SizedBox(height: 12),
                            recentStrip,
                            LayoutBuilder(
                              builder: (context, constraints) {
                                final wide = constraints.maxWidth >= 880;
                                if (wide) {
                                  return Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Expanded(flex: 5, child: selector),
                                      const SizedBox(width: 16),
                                      Expanded(flex: 6, child: results),
                                    ],
                                  );
                                }
                                return Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    selector,
                                    const SizedBox(height: 16),
                                    results,
                                  ],
                                );
                              },
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
        bottomNavigationBar: isPhone
            ? NavigationBar(
                height: 64,
                selectedIndex: _mobileTab,
                onDestinationSelected: (idx) => _goToMobileTab(idx),
                destinations: [
                  NavigationDestination(
                    icon: Badge(
                      isLabelVisible: _selectedKeys.isNotEmpty,
                      label: Text('${_selectedKeys.length}'),
                      child: const Icon(Icons.medical_information_outlined),
                    ),
                    selectedIcon: Badge(
                      isLabelVisible: _selectedKeys.isNotEmpty,
                      label: Text('${_selectedKeys.length}'),
                      child: const Icon(Icons.medical_information_rounded),
                    ),
                    label: 'Symptoms',
                  ),
                  NavigationDestination(
                    icon: Badge(
                      isLabelVisible: hasTriageBadge,
                      label: _result != null
                          ? null
                          : Text('${_liveFollowUps.length}'),
                      child: const Icon(Icons.monitor_heart_outlined),
                    ),
                    selectedIcon: Badge(
                      isLabelVisible: hasTriageBadge,
                      label: _result != null
                          ? null
                          : Text('${_liveFollowUps.length}'),
                      child: const Icon(Icons.monitor_heart_rounded),
                    ),
                    label: 'Triage & Q&A',
                  ),
                ],
              )
            : null,
      ),
    );
  }
}

class _TextPromptDialog extends StatefulWidget {
  final String title;
  final String? labelText;
  final String? hintText;
  final String initialValue;
  final String confirmLabel;
  final IconData? confirmIcon;

  const _TextPromptDialog({
    required this.title,
    this.labelText,
    this.hintText,
    this.initialValue = '',
    required this.confirmLabel,
    this.confirmIcon,
  });

  @override
  State<_TextPromptDialog> createState() => _TextPromptDialogState();
}

class _TextPromptDialogState extends State<_TextPromptDialog> {
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.initialValue);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.title),
      content: TextField(
        controller: _controller,
        autofocus: true,
        textInputAction: TextInputAction.done,
        onSubmitted: (value) => Navigator.pop(context, value.trim()),
        decoration: InputDecoration(
          labelText: widget.labelText,
          hintText: widget.hintText,
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        if (widget.confirmIcon != null)
          FilledButton.icon(
            onPressed: () => Navigator.pop(context, _controller.text.trim()),
            icon: Icon(widget.confirmIcon, size: 18),
            label: Text(widget.confirmLabel),
          )
        else
          FilledButton(
            onPressed: () => Navigator.pop(context, _controller.text.trim()),
            child: Text(widget.confirmLabel),
          ),
      ],
    );
  }
}

class _SettingsResult {
  final String url;
  final String apiKey;

  const _SettingsResult({required this.url, required this.apiKey});
}

class _SettingsDialog extends StatefulWidget {
  final String initialUrl;
  final String initialApiKey;

  const _SettingsDialog({
    required this.initialUrl,
    required this.initialApiKey,
  });

  @override
  State<_SettingsDialog> createState() => _SettingsDialogState();
}

class _SettingsDialogState extends State<_SettingsDialog> {
  late final TextEditingController _urlController;
  late final TextEditingController _keyController;

  @override
  void initState() {
    super.initState();
    _urlController = TextEditingController(text: widget.initialUrl);
    _keyController = TextEditingController(text: widget.initialApiKey);
  }

  @override
  void dispose() {
    _urlController.dispose();
    _keyController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('API & AI Translator Settings'),
      content: SizedBox(
        width: 420,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: _urlController,
              decoration: const InputDecoration(
                labelText: 'Backend API URL',
                hintText: 'http://127.0.0.1:8000',
                helperText: 'Use 10.0.2.2:8000 on Android Emulator',
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _keyController,
              obscureText: true,
              decoration: const InputDecoration(
                labelText: 'AI Translator Key (optional, session-only)',
                hintText: 'Gemini (AIza...), Groq (gsk_...), or OpenAI (sk-...)',
                helperText:
                    'Optional: leave blank to use backend .env or free local parser',
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(
            context,
            _SettingsResult(
              url: _urlController.text.trim(),
              apiKey: _keyController.text.trim(),
            ),
          ),
          child: const Text('Save'),
        ),
      ],
    );
  }
}
