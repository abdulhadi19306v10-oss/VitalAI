import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/triage_models.dart';
import '../services/voice_dictation.dart';
import 'clinical_animations.dart';

class _ClinicalPreset {
  final String title;
  final List<String> keys;

  const _ClinicalPreset(this.title, this.keys);
}

enum _VoiceEngineChoice { liveBrowser, backendWhisper }

/// Calm, fast symptom intake widget with hybrid voice dictation, Gemini-default
/// NLP extraction (with emergency local fallback), system filters, and shortcuts.
class SymptomSelector extends StatefulWidget {
  final List<SymptomItem> allSymptoms;
  final Set<String> selectedKeys;
  final bool isLoading;
  final bool isParsing;
  final bool isTranscribing;
  final bool canSubmit;
  final bool llmReady;
  final String? llmProvider;
  final bool localSttAvailable;
  final ParseSymptomsResponse? lastParseFeedback;
  final ValueChanged<String> onToggleSymptom;
  final ValueChanged<List<String>> onApplyPreset;
  final Future<void> Function(String text, bool autoAssess) onBulkExtract;
  final Future<TranscribeResponse?> Function(
    Uint8List audioBytes,
    String filename,
    String engine,
  )? onTranscribeAudio;
  final VoidCallback onClearAll;
  final VoidCallback onSubmit;
  final bool hideInlineSubmit;

  const SymptomSelector({
    super.key,
    required this.allSymptoms,
    required this.selectedKeys,
    required this.isLoading,
    this.isParsing = false,
    this.isTranscribing = false,
    required this.canSubmit,
    this.llmReady = false,
    this.llmProvider,
    this.localSttAvailable = false,
    this.lastParseFeedback,
    required this.onToggleSymptom,
    required this.onApplyPreset,
    required this.onBulkExtract,
    this.onTranscribeAudio,
    required this.onClearAll,
    required this.onSubmit,
    this.hideInlineSubmit = false,
  });

  @override
  State<SymptomSelector> createState() => _SymptomSelectorState();
}

class _SymptomSelectorState extends State<SymptomSelector> {
  static const List<String> _commonClinicalKeys = [
    'chest_pain',
    'breathlessness',
    'sweating',
    'high_fever',
    'chills',
    'cough',
    'headache',
    'vomiting',
    'nausea',
    'abdominal_pain',
    'yellowish_skin',
    'skin_rash',
    'itching',
    'dizziness',
    'weakness_of_one_body_side',
    'slurred_speech',
  ];

  static const List<String> _filterTabs = [
    'Common',
    'Cardio & Respiratory',
    'GI & Hepatic',
    'Neurological',
    'Skin & Nails',
    'Fever & Systemic',
    'Urinary, Endocrine & Joints',
    'All',
  ];

  static const List<_ClinicalPreset> _presets = [
    _ClinicalPreset(
      'Cardiac Red Flag (Heart Attack)',
      ['chest_pain', 'breathlessness', 'sweating'],
    ),
    _ClinicalPreset(
      'Acute Stroke Alert (Neurological)',
      ['weakness_of_one_body_side', 'altered_sensorium', 'headache'],
    ),
    _ClinicalPreset(
      'Pneumonia / Respiratory',
      ['high_fever', 'cough', 'breathlessness', 'chills'],
    ),
    _ClinicalPreset(
      'Jaundice Differential (Ambiguous)',
      ['yellowish_skin', 'dark_urine', 'abdominal_pain'],
    ),
    _ClinicalPreset(
      'Meningeal Triad (Critical Rule)',
      ['high_fever', 'stiff_neck', 'headache'],
    ),
    _ClinicalPreset(
      'Dengue Fever Profile',
      ['high_fever', 'joint_pain', 'pain_behind_the_eyes', 'skin_rash'],
    ),
    _ClinicalPreset(
      'Tuberculosis (Isolation Alert)',
      ['cough', 'high_fever', 'blood_in_sputum', 'weight_loss'],
    ),
  ];

  final TextEditingController _searchController = TextEditingController();
  final TextEditingController _bulkController = TextEditingController();
  final FocusNode _searchFocus = FocusNode();
  final VoiceDictationController _voice = VoiceDictationController();

  String _query = '';
  String _activeFilter = 'Common';
  bool _showBulkPaste = false;
  bool _isVoiceListening = false;
  bool _autoAssessAfterVoice = false;
  String? _voiceStatusMessage;
  _VoiceEngineChoice _voiceChoice = _VoiceEngineChoice.liveBrowser;
  Timer? _recordTimer;
  int _recordSeconds = 0;

  @override
  void initState() {
    super.initState();
    if (!_voice.supportsLiveSpeech && _voice.supportsAudioRecording) {
      _voiceChoice = _VoiceEngineChoice.backendWhisper;
    }
  }

  @override
  void dispose() {
    _recordTimer?.cancel();
    _voice.dispose();
    _searchController.dispose();
    _bulkController.dispose();
    _searchFocus.dispose();
    super.dispose();
  }

  void _startRecordTimer() {
    _recordTimer?.cancel();
    _recordSeconds = 0;
    _recordTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted || !_isVoiceListening) {
        _recordTimer?.cancel();
        return;
      }
      setState(() => _recordSeconds++);
    });
  }

  void _stopRecordTimer() {
    _recordTimer?.cancel();
    _recordTimer = null;
  }

  String _formatElapsed(int seconds) {
    final m = seconds ~/ 60;
    final s = (seconds % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  String _formatSpokenSentence(String raw) {
    final cleaned = raw.trim().replaceAll(RegExp(r'\s+'), ' ');
    if (cleaned.isEmpty) return '';
    final capitalized = cleaned[0].toUpperCase() + cleaned.substring(1);
    return RegExp(r'[.!?]$').hasMatch(capitalized)
        ? capitalized
        : '$capitalized.';
  }

  Future<void> _toggleVoiceDictation() async {
    if (_isVoiceListening) {
      await _stopVoiceDictation();
      return;
    }

    setState(() {
      _showBulkPaste = true;
      _voiceStatusMessage = null;
    });

    if (_voiceChoice == _VoiceEngineChoice.liveBrowser) {
      setState(() {
        _isVoiceListening = true;
        _voiceStatusMessage =
            'Listening... Speak patient symptoms, then click Stop & Parse.';
      });
      await _voice.startLiveSpeech(
        onTranscript: (liveText) {
          if (!mounted) return;
          setState(() {
            _bulkController.text = liveText;
            _bulkController.selection = TextSelection.collapsed(
              offset: _bulkController.text.length,
            );
          });
        },
        onCompleted: (finalText) async {
          if (!mounted) return;
          final sentence = _formatSpokenSentence(finalText);
          setState(() {
            _isVoiceListening = false;
            if (sentence.isNotEmpty) {
              _bulkController.text = sentence;
              _voiceStatusMessage = 'Captured sentence — extracting symptoms...';
            } else {
              _voiceStatusMessage =
                  'No speech detected. Try again or switch to Offline Voice.';
            }
          });
          if (sentence.length >= 2) {
            await widget.onBulkExtract(sentence, _autoAssessAfterVoice);
            if (mounted) {
              setState(() => _voiceStatusMessage = null);
            }
          }
        },
        onError: (err) {
          if (!mounted) return;
          setState(() {
            _isVoiceListening = false;
            _voiceStatusMessage = err;
          });
        },
      );
    } else {
      HapticFeedback.mediumImpact();
      setState(() {
        _isVoiceListening = true;
        _voiceStatusMessage =
            'Recording... Describe all symptoms naturally, then tap Stop & Extract.';
      });
      _startRecordTimer();
      await _voice.startAudioRecording(
        onError: (err) {
          _stopRecordTimer();
          if (!mounted) return;
          setState(() {
            _isVoiceListening = false;
            _voiceStatusMessage = err;
          });
        },
      );
    }
  }

  Future<void> _stopVoiceDictation() async {
    _stopRecordTimer();
    HapticFeedback.lightImpact();
    if (_voiceChoice == _VoiceEngineChoice.liveBrowser) {
      await _voice.stopLiveSpeech();
      if (mounted) {
        setState(() => _isVoiceListening = false);
      }
      return;
    }

    setState(() {
      _isVoiceListening = false;
      _voiceStatusMessage = 'Transcribing voice recording into symptoms...';
    });
    final clip = await _voice.stopAudioRecording();
    if (!mounted) return;
    if (clip == null || clip.bytes.isEmpty) {
      setState(() {
        _voiceStatusMessage = 'No audio captured. Hold/speak clearly and try again.';
      });
      return;
    }
    if (widget.onTranscribeAudio == null) {
      setState(() {
        _voiceStatusMessage = 'Backend transcription handler not configured.';
      });
      return;
    }

    final result = await widget.onTranscribeAudio!(
      clip.bytes,
      clip.filename,
      'auto',
    );
    if (!mounted) return;
    if (result == null || result.transcript.trim().isEmpty) {
      setState(() {
        _voiceStatusMessage =
            'Could not hear clear speech. Please try recording again.';
      });
      return;
    }

    final sentence = _formatSpokenSentence(result.transcript);
    setState(() {
      _bulkController.text = sentence;
      _voiceStatusMessage = 'Voice captured — extracting all symptoms...';
    });
    await widget.onBulkExtract(sentence, _autoAssessAfterVoice);
    if (mounted) {
      setState(() => _voiceStatusMessage = null);
    }
  }

  List<SymptomItem> _visibleSymptoms() {
    final trimmed = _query.trim().toLowerCase();
    final normQuery = trimmed.replaceAll(RegExp(r'[\s\-]+'), '_');
    bool notSelected(SymptomItem s) => !widget.selectedKeys.contains(s.key);

    if (trimmed.isNotEmpty) {
      return widget.allSymptoms
          .where((s) =>
              notSelected(s) &&
              (s.displayName.toLowerCase().contains(trimmed) ||
                  s.key.contains(normQuery) ||
                  s.aliases.any((a) => a.toLowerCase().contains(trimmed))))
          .take(36)
          .toList();
    }
    if (_activeFilter == 'All') {
      return widget.allSymptoms.where(notSelected).toList();
    }
    if (_activeFilter == 'Common') {
      final byKey = {for (final s in widget.allSymptoms) s.key: s};
      final quick = _commonClinicalKeys
          .where((k) => byKey.containsKey(k) && !widget.selectedKeys.contains(k))
          .map((k) => byKey[k]!)
          .toList();
      return quick.isNotEmpty
          ? quick
          : widget.allSymptoms.where(notSelected).take(16).toList();
    }
    return widget.allSymptoms
        .where((s) => notSelected(s) && s.category == _activeFilter)
        .toList();
  }

  String _chipLabel(SymptomItem item) {
    final trimmed = _query.trim().toLowerCase();
    if (trimmed.isEmpty ||
        item.displayName.toLowerCase().contains(trimmed) ||
        item.key.contains(trimmed.replaceAll(RegExp(r'[\s\-]+'), '_'))) {
      return item.displayName;
    }
    final matchedAlias = item.aliases.firstWhere(
      (a) => a.toLowerCase().contains(trimmed),
      orElse: () => '',
    );
    return matchedAlias.isNotEmpty
        ? '${item.displayName} ($matchedAlias)'
        : item.displayName;
  }

  void _selectTopMatchOnEnter(List<SymptomItem> visible) {
    if (_query.trim().isEmpty || visible.isEmpty) {
      if (widget.canSubmit && !widget.isLoading) {
        widget.onSubmit();
      }
      return;
    }
    widget.onToggleSymptom(visible.first.key);
    _searchController.clear();
    setState(() => _query = '');
    _searchFocus.requestFocus();
  }

  Widget _buildParseFeedback(BuildContext context, ParseSymptomsResponse fb) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return Container(
      margin: const EdgeInsets.only(top: 10),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: colors.surfaceContainerLow,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: colors.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            fb.note,
            style: theme.textTheme.bodySmall?.copyWith(
              color: colors.primary,
              fontWeight: FontWeight.w500,
            ),
          ),
          if (fb.unmappedTerms.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              'Not in dataset: ${fb.unmappedTerms.join(', ')}',
              style: theme.textTheme.bodySmall?.copyWith(
                color: colors.onSurfaceVariant,
              ),
            ),
          ],
          if (fb.negatedTerms.isNotEmpty) ...[
            const SizedBox(height: 2),
            Text(
              'Ignored negated: ${fb.negatedTerms.join(', ')}',
              style: theme.textTheme.bodySmall?.copyWith(
                color: colors.onSurfaceVariant,
              ),
            ),
          ],
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final selectedItems = widget.allSymptoms
        .where((s) => widget.selectedKeys.contains(s.key))
        .toList();
    final visible = _visibleSymptoms();
    final knownKeys = {for (final s in widget.allSymptoms) s.key};
    final availablePresets =
        _presets.where((p) => p.keys.every(knownKeys.contains)).toList();

    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.enter, control: true): () {
          if (widget.canSubmit && !widget.isLoading) {
            widget.onSubmit();
          }
        },
        const SingleActivator(LogicalKeyboardKey.escape): () {
          if (_query.isNotEmpty) {
            _searchController.clear();
            setState(() => _query = '');
          }
        },
      },
      child: Card(
        child: Padding(
          padding: EdgeInsets.all(
            MediaQuery.sizeOf(context).width < 600 ? 14 : 20,
          ),
          child: Builder(
            builder: (context) {
              final isCompact = MediaQuery.sizeOf(context).width < 600;
              final hasVoice =
                  _voice.supportsLiveSpeech || _voice.supportsAudioRecording;
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 4,
                        height: 18,
                        decoration: BoxDecoration(
                          color: colors.primary,
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Patient Symptoms',
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      if (availablePresets.isNotEmpty)
                        PopupMenuButton<_ClinicalPreset>(
                          tooltip: 'Load clinical demo case',
                          onSelected: (preset) =>
                              widget.onApplyPreset(preset.keys),
                          itemBuilder: (ctx) => availablePresets
                              .map(
                                (preset) => PopupMenuItem<_ClinicalPreset>(
                                  value: preset,
                                  child: Text(preset.title),
                                ),
                              )
                              .toList(),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 10, vertical: 5),
                            decoration: BoxDecoration(
                              color: colors.primaryContainer
                                  .withValues(alpha: 0.65),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(Icons.bolt_rounded,
                                    size: 15, color: colors.primary),
                                const SizedBox(width: 4),
                                Text(
                                  'Presets',
                                  style: theme.textTheme.labelMedium?.copyWith(
                                    color: colors.primary,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      if (!isCompact) ...[
                        const SizedBox(width: 8),
                        Text(
                          '${widget.allSymptoms.length} indexed',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: colors.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ],
                  ),
                  SizedBox(height: isCompact ? 10 : 14),
                  TextField(
                    controller: _searchController,
                    focusNode: _searchFocus,
                    textInputAction: TextInputAction.done,
                    onChanged: (value) => setState(() => _query = value),
                    onSubmitted: (_) => _selectTopMatchOnEnter(visible),
                    decoration: InputDecoration(
                      hintText: isCompact
                          ? 'Search symptoms or terms...'
                          : 'Search symptoms or terms (Enter adds top match, Ctrl+Enter runs)',
                      prefixIcon: const Icon(Icons.search_rounded, size: 20),
                      suffixIcon: _query.isNotEmpty
                          ? IconButton(
                              tooltip: 'Clear search (Esc)',
                              icon: const Icon(Icons.close_rounded, size: 18),
                              onPressed: () {
                                _searchController.clear();
                                setState(() => _query = '');
                              },
                            )
                          : null,
                    ),
                  ),
                  const SizedBox(height: 10),
                  // Voice Dictation + Note Extractor Action Strip
                  if (isCompact && !hasVoice)
                    OutlinedButton.icon(
                      onPressed: () =>
                          setState(() => _showBulkPaste = !_showBulkPaste),
                      icon: Icon(
                        _showBulkPaste
                            ? Icons.expand_less_rounded
                            : Icons.auto_awesome_outlined,
                        size: 17,
                        color: colors.primary,
                      ),
                      label: Text(
                        _showBulkPaste
                            ? 'Hide AI note extractor'
                            : 'Describe or paste symptoms (AI Note)',
                        style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size.fromHeight(40),
                      ),
                    )
                  else if (isCompact && !_voice.supportsLiveSpeech)
                    // Native Android: clean full-width Record Voice + AI Note row
                    Row(
                      children: [
                        Expanded(
                          child: FilledButton.tonalIcon(
                            onPressed:
                                (widget.isTranscribing || widget.isParsing)
                                    ? null
                                    : _toggleVoiceDictation,
                            style: FilledButton.styleFrom(
                              backgroundColor: _isVoiceListening
                                  ? colors.errorContainer
                                  : colors.primaryContainer,
                              foregroundColor: _isVoiceListening
                                  ? colors.error
                                  : colors.onPrimaryContainer,
                              minimumSize: const Size.fromHeight(42),
                            ),
                            icon: widget.isTranscribing
                                ? const SizedBox(
                                    width: 15,
                                    height: 15,
                                    child: CircularProgressIndicator(
                                        strokeWidth: 2),
                                  )
                                : Icon(
                                    _isVoiceListening
                                        ? Icons.stop_circle_rounded
                                        : Icons.mic_rounded,
                                    size: 18,
                                  ),
                            label: Text(
                              widget.isTranscribing
                                  ? 'Extracting voice...'
                                  : (_isVoiceListening
                                      ? 'Stop & Extract (${_formatElapsed(_recordSeconds)})'
                                      : 'Record Symptoms'),
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        OutlinedButton.icon(
                          onPressed: () =>
                              setState(() => _showBulkPaste = !_showBulkPaste),
                          icon: Icon(
                            _showBulkPaste
                                ? Icons.expand_less_rounded
                                : Icons.edit_note_rounded,
                            size: 18,
                          ),
                          label: Text(
                            _showBulkPaste ? 'Hide' : 'AI Note',
                            style: const TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          style: OutlinedButton.styleFrom(
                            minimumSize: const Size(0, 42),
                            padding: const EdgeInsets.symmetric(horizontal: 12),
                          ),
                        ),
                      ],
                    )
                  else
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        FilledButton.tonalIcon(
                          onPressed: (widget.isTranscribing || widget.isParsing)
                              ? null
                              : _toggleVoiceDictation,
                          style: FilledButton.styleFrom(
                            backgroundColor: _isVoiceListening
                                ? colors.errorContainer
                                : colors.primaryContainer,
                            foregroundColor: _isVoiceListening
                                ? colors.error
                                : colors.onPrimaryContainer,
                            visualDensity: VisualDensity.compact,
                            padding: const EdgeInsets.symmetric(
                                horizontal: 12, vertical: 8),
                          ),
                          icon: widget.isTranscribing
                              ? const SizedBox(
                                  width: 14,
                                  height: 14,
                                  child: CircularProgressIndicator(
                                      strokeWidth: 2),
                                )
                              : Icon(
                                  _isVoiceListening
                                      ? Icons.stop_circle_outlined
                                      : Icons.mic_none_rounded,
                                  size: 17,
                                ),
                          label: Text(
                            widget.isTranscribing
                                ? 'Transcribing...'
                                : (_isVoiceListening
                                    ? 'Stop & Parse'
                                    : 'Voice Input'),
                            style: const TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        ChoiceChip(
                          label: const Text('Live Voice',
                              style: TextStyle(fontSize: 11.5)),
                          selected:
                              _voiceChoice == _VoiceEngineChoice.liveBrowser,
                          showCheckmark: false,
                          visualDensity: VisualDensity.compact,
                          onSelected: _isVoiceListening
                              ? null
                              : (_) => setState(() {
                                    _voiceChoice =
                                        _VoiceEngineChoice.liveBrowser;
                                  }),
                        ),
                        ChoiceChip(
                          label: const Text(
                            'Offline Voice',
                            style: TextStyle(fontSize: 11.5),
                          ),
                          selected:
                              _voiceChoice == _VoiceEngineChoice.backendWhisper,
                          showCheckmark: false,
                          visualDensity: VisualDensity.compact,
                          onSelected: _isVoiceListening
                              ? null
                              : (_) => setState(() {
                                    _voiceChoice =
                                        _VoiceEngineChoice.backendWhisper;
                                  }),
                        ),
                        TextButton.icon(
                          onPressed: () =>
                              setState(() => _showBulkPaste = !_showBulkPaste),
                          icon: Icon(
                            _showBulkPaste
                                ? Icons.expand_less_rounded
                                : Icons.auto_awesome_outlined,
                            size: 16,
                          ),
                          label: Text(
                            _showBulkPaste
                                ? 'Hide note'
                                : 'Paste note / bulk list',
                            style: const TextStyle(fontSize: 12.5),
                          ),
                        ),
                      ],
                    ),
              AnimatedSize(
                duration: const Duration(milliseconds: 240),
                curve: Curves.easeOutCubic,
                alignment: Alignment.topCenter,
                child: _showBulkPaste
                    ? Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const SizedBox(height: 8),
                          if (_voiceStatusMessage != null) ...[
                            Container(
                              margin: const EdgeInsets.only(bottom: 8),
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 10, vertical: 7),
                              decoration: BoxDecoration(
                                color: _isVoiceListening
                                    ? colors.errorContainer
                                        .withValues(alpha: 0.6)
                                    : colors.secondaryContainer
                                        .withValues(alpha: 0.55),
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(
                                  color: _isVoiceListening
                                      ? colors.error.withValues(alpha: 0.5)
                                      : colors.secondary
                                          .withValues(alpha: 0.4),
                                ),
                              ),
                              child: Row(
                                children: [
                                  Icon(
                                    _isVoiceListening
                                        ? Icons.graphic_eq_rounded
                                        : Icons.info_outline_rounded,
                                    size: 16,
                                    color: _isVoiceListening
                                        ? colors.error
                                        : colors.secondary,
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      _voiceStatusMessage!,
                                      style:
                                          theme.textTheme.bodySmall?.copyWith(
                                        fontWeight: FontWeight.w600,
                                        color: _isVoiceListening
                                            ? colors.onErrorContainer
                                            : colors.onSecondaryContainer,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                          TextField(
                            controller: _bulkController,
                            minLines: 2,
                            maxLines: 4,
                            decoration: const InputDecoration(
                              hintText:
                                  'Speak with Voice Input or paste a clinical sentence (e.g., "I have chest pain, can\'t catch my breath, drenched in sweat, no fever.")',
                            ),
                          ),
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              OutlinedButton.icon(
                                onPressed: widget.isParsing
                                    ? null
                                    : () {
                                        final txt = _bulkController.text.trim();
                                        if (txt.length >= 2) {
                                          widget.onBulkExtract(txt, false);
                                        }
                                      },
                                icon: const Icon(Icons.playlist_add_check,
                                    size: 17),
                                label: const Text('Extract Chips'),
                              ),
                              FilledButton.tonalIcon(
                                onPressed: widget.isParsing
                                    ? null
                                    : () {
                                        final txt = _bulkController.text.trim();
                                        if (txt.length >= 2) {
                                          widget.onBulkExtract(txt, true);
                                        }
                                      },
                                icon: widget.isParsing
                                    ? const SizedBox(
                                        width: 15,
                                        height: 15,
                                        child: CircularProgressIndicator(
                                            strokeWidth: 2),
                                      )
                                    : const Icon(Icons.auto_awesome, size: 16),
                                label: Text(
                                  widget.isParsing
                                      ? 'Parsing...'
                                      : 'Extract & Assess',
                                ),
                              ),
                              FilterChip(
                                label: const Text(
                                  'Auto-assess voice',
                                  style: TextStyle(fontSize: 11.5),
                                ),
                                selected: _autoAssessAfterVoice,
                                visualDensity: VisualDensity.compact,
                                onSelected: (v) => setState(
                                    () => _autoAssessAfterVoice = v),
                              ),
                            ],
                          ),
                          if (widget.lastParseFeedback != null)
                            _buildParseFeedback(
                                context, widget.lastParseFeedback!),
                        ],
                      )
                    : const SizedBox.shrink(),
              ),
              const SizedBox(height: 10),
              AnimatedSize(
                duration: const Duration(milliseconds: 220),
                curve: Curves.easeOutCubic,
                alignment: Alignment.topCenter,
                child: selectedItems.isNotEmpty
                    ? Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            children: [
                              AnimatedCountPill(
                                text: 'Selected (${selectedItems.length})',
                                backgroundColor: colors.primaryContainer,
                                foregroundColor: colors.onPrimaryContainer,
                              ),
                              const Spacer(),
                              TextButton(
                                onPressed: widget.onClearAll,
                                child: const Text('Clear all'),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: selectedItems
                                .map(
                                  (item) => InputChip(
                                    label: Text(item.displayName),
                                    selected: true,
                                    showCheckmark: false,
                                    onDeleted: () =>
                                        widget.onToggleSymptom(item.key),
                                  ),
                                )
                                .toList(),
                          ),
                          const SizedBox(height: 14),
                        ],
                      )
                    : const SizedBox.shrink(),
              ),
              if (!widget.hideInlineSubmit) ...[
                FilledButton.icon(
                  onPressed: widget.canSubmit && !widget.isLoading
                      ? widget.onSubmit
                      : null,
                  icon: widget.isLoading
                      ? SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: colors.onPrimary,
                          ),
                        )
                      : const Icon(Icons.medical_services_outlined, size: 18),
                  label: Text(
                    widget.isLoading ? 'Evaluating...' : 'Assess Triage',
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  style: FilledButton.styleFrom(
                    minimumSize: const Size.fromHeight(48),
                  ),
                ),
                const Divider(height: 24),
              ] else
                const Divider(height: 18),
              if (_query.trim().isEmpty) ...[
                if (isCompact)
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: _filterTabs.map((tab) {
                        final isCurrent = _activeFilter == tab;
                        return Padding(
                          padding: const EdgeInsets.only(right: 6),
                          child: ChoiceChip(
                            label: Text(
                              tab,
                              style: const TextStyle(fontSize: 12),
                            ),
                            selected: isCurrent,
                            visualDensity: VisualDensity.compact,
                            onSelected: (_) =>
                                setState(() => _activeFilter = tab),
                          ),
                        );
                      }).toList(),
                    ),
                  )
                else
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: _filterTabs.map((tab) {
                      final isCurrent = _activeFilter == tab;
                      return ChoiceChip(
                        label: Text(
                          tab,
                          style: const TextStyle(fontSize: 12),
                        ),
                        selected: isCurrent,
                        visualDensity: VisualDensity.compact,
                        onSelected: (_) => setState(() => _activeFilter = tab),
                      );
                    }).toList(),
                  ),
                const SizedBox(height: 10),
              ],
              Row(
                children: [
                  Text(
                    _query.trim().isNotEmpty
                        ? 'Matching Symptoms (${visible.length})'
                        : '$_activeFilter (${visible.length})',
                    style: theme.textTheme.labelLarge?.copyWith(
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              if (visible.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  child: Text(
                    _query.trim().isNotEmpty
                        ? 'No unselected symptom matched "$_query".'
                        : 'All symptoms in this filter are selected.',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                )
              else
                Wrap(
                  spacing: isCompact ? 6 : 8,
                  runSpacing: isCompact ? 6 : 8,
                  children: visible
                      .map(
                        (item) => ActionChip(
                          avatar: const Icon(Icons.add_rounded, size: 15),
                          label: Text(
                            _chipLabel(item),
                            style: TextStyle(fontSize: isCompact ? 12.5 : 13.5),
                          ),
                          visualDensity: isCompact
                              ? VisualDensity.compact
                              : VisualDensity.standard,
                          onPressed: () => widget.onToggleSymptom(item.key),
                        ),
                      )
                      .toList(),
                ),
            ],
          );
            },
          ),
        ),
      ),
    );
  }
}
