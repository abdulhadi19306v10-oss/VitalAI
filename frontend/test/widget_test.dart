import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:vital_ai/main.dart';
import 'package:vital_ai/services/vital_api_client.dart';

MockClient _buildMockHttp({
  bool failConnection = false,
  List<Map<String, dynamic>>? historyStore,
  void Function(Map<String, dynamic> body)? onPredictPayload,
  void Function(Map<String, dynamic> body)? onExportPayload,
  void Function(Map<String, dynamic> body)? onSuggestFollowUpsPayload,
}) {
  final savedRecords = historyStore ?? <Map<String, dynamic>>[];

  return MockClient((request) async {
    if (failConnection) {
      return http.Response('Service unavailable', 503);
    }
    const jsonHeaders = {'content-type': 'application/json; charset=utf-8'};
    if (request.url.path == '/health') {
      return http.Response(
        jsonEncode({
          'status': 'ok',
          'model_loaded': true,
          'model_type': 'multinomial',
          'n_features': 131,
          'n_classes': 41,
          'llm_translator_configured': false,
        }),
        200,
        headers: jsonHeaders,
      );
    }
    if (request.url.path == '/history' && request.method == 'GET') {
      return http.Response(jsonEncode(savedRecords), 200, headers: jsonHeaders);
    }
    if (request.url.path == '/history' && request.method == 'POST') {
      final body = jsonDecode(request.body) as Map<String, dynamic>;
      final created = {
        ...body,
        'id': 'REC-${savedRecords.length + 1}',
        'timestamp': '2026-11-26 18:30',
      };
      savedRecords.insert(0, created);
      return http.Response(jsonEncode(created), 200, headers: jsonHeaders);
    }
    if (request.url.path.startsWith('/history/') && request.method == 'DELETE') {
      final id = request.url.path.split('/').last;
      savedRecords.removeWhere((r) => r['id'] == id);
      return http.Response(
        jsonEncode({'status': 'deleted', 'id': id}),
        200,
        headers: jsonHeaders,
      );
    }
    if (request.url.path == '/parse-symptoms') {
      return http.Response(
        jsonEncode({
          'matched_symptoms': [
            {
              'key': 'chest_pain',
              'display_name': 'Chest Pain',
              'aliases': ['angina'],
              'category': 'Cardio & Respiratory',
            },
            {
              'key': 'sweating',
              'display_name': 'Sweating',
              'aliases': ['diaphoresis'],
              'category': 'Fever & Systemic',
            },
          ],
          'unmapped_terms': ['earache'],
          'negated_terms': ['cough'],
          'mode': 'local_parser',
          'note': 'Parsed locally using clinical synonym & typo matcher.',
        }),
        200,
        headers: jsonHeaders,
      );
    }
    if (request.url.path == '/symptoms') {
      return http.Response(
        jsonEncode({
          'count': 4,
          'symptoms': [
            {
              'key': 'chest_pain',
              'display_name': 'Chest Pain',
              'aliases': ['angina', 'thoracic pain'],
              'category': 'Cardio & Respiratory',
            },
            {
              'key': 'breathlessness',
              'display_name': 'Breathlessness',
              'aliases': ['dyspnea', 'shortness of breath'],
              'category': 'Cardio & Respiratory',
            },
            {
              'key': 'sweating',
              'display_name': 'Sweating',
              'aliases': ['diaphoresis'],
              'category': 'Fever & Systemic',
            },
            {
              'key': 'cough',
              'display_name': 'Cough',
              'aliases': ['coughing'],
              'category': 'Cardio & Respiratory',
            },
          ],
        }),
        200,
        headers: jsonHeaders,
      );
    }
    if (request.url.path == '/export-docx') {
      if (onExportPayload != null) {
        onExportPayload(jsonDecode(request.body) as Map<String, dynamic>);
      }
      return http.Response.bytes(
        [80, 75, 3, 4, 1, 2, 3],
        200,
        headers: const {
          'content-type':
              'application/vnd.openxmlformats-officedocument.wordprocessingml.document',
        },
      );
    }
    if (request.url.path == '/metrics') {
      return http.Response(
        jsonEncode({
          'dataset_diagnostics': {
            'n_train': 4920,
            'n_features': 131,
            'n_classes': 41,
            'train_dedup': {'unique_pairs': 304},
          },
          'recommended_model': {
            'overfitting_audit': {'status': 'PASS_LOW_MISTAKE_NO_OVERFIT'},
          },
          'model_comparison': [
            {
              'model_name': 'MultinomialNB(alpha=0.1)',
              'cv_summary': {
                'mean_val_accuracy': 1.0,
                'mean_noisy_val_accuracy': 0.9708,
              },
              'dropout_20_accuracy': 0.9805,
            },
          ],
        }),
        200,
        headers: jsonHeaders,
      );
    }
    if (request.url.path == '/suggest-followups') {
      final reqBody = jsonDecode(request.body) as Map<String, dynamic>;
      onSuggestFollowUpsPayload?.call(reqBody);
      final selected = List<String>.from(reqBody['symptoms'] as List? ?? const []);
      final absent =
          List<String>.from(reqBody['absent_symptoms'] as List? ?? const []);
      final allFollowups = [
        {
          'symptom': 'cough',
          'display_name': 'Cough',
          'separation_score': 0.81,
          'favors': 'Common Cold',
          'clinical_question': 'Do you also have cough?',
          'differential_context': '',
          'symptom_description':
              'Repeated coughing, whether dry and hacking or wet.',
        },
        {
          'symptom': 'breathlessness',
          'display_name': 'Breathlessness',
          'separation_score': 0.62,
          'favors': 'Heart attack',
          'clinical_question': 'Do you also have breathlessness?',
          'differential_context': '',
          'symptom_description':
              'Feeling short of breath, winded, or working harder than usual to breathe.',
        },
      ]
          .where((f) =>
              !selected.contains(f['symptom']) &&
              !absent.contains(f['symptom']))
          .toList();
      return http.Response(
        jsonEncode({
          'normalized_symptoms': selected,
          'follow_up_symptoms': allFollowups,
        }),
        200,
        headers: jsonHeaders,
      );
    }
    if (request.url.path == '/predict') {
      final reqBody = jsonDecode(request.body) as Map<String, dynamic>;
      onPredictPayload?.call(reqBody);
      final absent = List<String>.from(reqBody['absent_symptoms'] as List? ?? const []);
      final hasVitals = reqBody['vitals'] != null;
      final allergies = List<String>.from(reqBody['allergies'] as List? ?? const []);

      final followups = [
        {
          'symptom': 'breathlessness',
          'display_name': 'Breathlessness',
          'separation_score': 1.25,
          'favors': 'Heart attack',
          'clinical_question': 'Do you also have breathlessness?',
          'differential_context':
              'Differentiates Myocardial Infarction (Heart Attack) vs. Pneumonia',
          'symptom_description':
              'Feeling short of breath, winded, or working harder than usual to breathe.',
        },
      ].where((f) => !absent.contains(f['symptom'])).toList();

      return http.Response(
        jsonEncode({
          'normalized_symptoms': reqBody['symptoms'] ?? ['chest_pain', 'sweating'],
          'predictions': [
            {
              'disease': 'Heart attack',
              'display_name': 'Myocardial Infarction (Heart Attack)',
              'probability': 0.9374,
              'rank': 1,
              'category': 'cardiovascular',
              'base_urgency': 'Critical',
              'supporting_symptoms': ['Chest Pain', 'Sweating'],
              'missing_hallmarks': ['Breathlessness'],
              'reasoning_summary':
                  'Matched Chest Pain, Sweating (93.7% probability). Unreported hallmarks: Breathlessness.',
            },
            {
              'disease': 'Pneumonia',
              'display_name': 'Pneumonia',
              'probability': 0.0476,
              'rank': 2,
              'category': 'respiratory_infectious',
              'base_urgency': 'High',
              'supporting_symptoms': ['Chest Pain', 'Sweating'],
              'missing_hallmarks': ['High Fever', 'Cough'],
              'reasoning_summary':
                  'Shares Chest Pain, Sweating; ranked lower without High Fever, Cough.',
            },
          ],
          'primary_reasoning':
              'Top assessment is Myocardial Infarction (Heart Attack) (93.7%): Matched Chest Pain, Sweating.',
          'alternative_causes': [
            {
              'disease': 'Pneumonia',
              'display_name': 'Pneumonia',
              'probability': 0.0476,
              'base_urgency': 'High',
              'matched_symptoms': ['Chest Pain', 'Sweating'],
              'missing_hallmarks': ['High Fever', 'Cough'],
              'why_possible':
                  'Can explain Chest Pain, Sweating; typically also presents with High Fever, Cough',
            },
          ],
          'symptom_causes': [
            {
              'symptom': 'chest_pain',
              'display_name': 'Chest Pain',
              'possible_diseases': [
                'Myocardial Infarction (Heart Attack)',
                'Pneumonia',
                'Gastroesophageal Reflux Disease (GERD)',
              ],
            },
          ],
          'uncertainty': {
            'normalized_entropy': 0.1,
            'confidence_margin': 0.8898,
            'low_confidence': false,
          },
          'symptom_contributions': [
            {
              'symptom': 'chest_pain',
              'display_name': 'Chest Pain',
              'log_likelihood_lift': 4.12,
            },
          ],
          'follow_up_symptoms': followups,
          'triage': {
            'urgency': 'Critical',
            'specialist': 'Cardiologist / Emergency Medicine',
            'category': 'cardiovascular',
            'red_flags': ['Acute Coronary / Cardiac Red Flag'],
            'immediate_actions': [
              'Call emergency services immediately — do not drive yourself to the hospital.',
            ],
            'precautions': [],
            'warnings': [],
            'differential_alert': false,
            'news2': hasVitals
                ? {
                    'score': 7,
                    'risk_level': 'High Clinical Risk (Emergency Response)',
                    'tier': 'CRITICAL',
                    'alerts': ['Hypotensive Shock (Systolic 85 mmHg)'],
                    'has_vitals': true,
                    'has_red_score': true,
                    'parameter_scores': {'bp_sys': 3, 'hr': 2, 'spo2': 2},
                  }
                : null,
            'demographic_alerts': reqBody['demographics'] != null
                ? ['GERIATRIC / DIABETIC RISK: Atypical ischemic presentation is common.']
                : [],
            'contraindications': allergies.contains('aspirin_nsaid')
                ? ['ASPIRIN / NSAID ALLERGY (CARDIAC PROTOCOL): DO NOT administer chewable Aspirin.']
                : [],
          },
          'inference_trace': [
            {
              'iteration': 1,
              'rule_name': 'R2_CardiacRedFlag',
              'matched_facts': ["HasSymptom('chest_pain')", "HasSymptom('sweating')"],
              'asserted_facts': ["EscalatedUrgency('Critical')"],
              'explanation': 'Chest pain with sweating triggers cardiac emergency escalation.',
            },
          ],
          'disclaimer': 'Clinical decision-support prototype only.',
        }),
        200,
        headers: jsonHeaders,
      );
    }
    return http.Response('Not found', 404);
  });
}

void main() {
  testWidgets('Doctor triage flow renders urgency, hallmarks, specialist, and progressive logic',
      (WidgetTester tester) async {
    final client = VitalApiClient(httpClient: _buildMockHttp());
    await tester.pumpWidget(VitalAiApp(apiClient: client));
    await tester.pumpAndSettle();

    expect(find.text('VitalAI Clinical Triage'), findsOneWidget);
    expect(find.text('API Ready'), findsNothing);
    expect(find.text('Chest Pain'), findsOneWidget);

    await tester.ensureVisible(find.text('Chest Pain'));
    await tester.tap(find.text('Chest Pain'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Sweating'));
    await tester.tap(find.text('Sweating'));
    await tester.pumpAndSettle();

    final assessBtn = find.text('Assess Triage');
    await tester.ensureVisible(assessBtn);
    await tester.tap(assessBtn);
    await tester.pumpAndSettle();

    expect(find.text('CRITICAL URGENCY'), findsOneWidget);
    expect(find.text('Myocardial Infarction (Heart Attack)'), findsOneWidget);
    expect(find.text('Refer to: Cardiologist / Emergency Medicine'), findsOneWidget);
    expect(find.textContaining('Acute Coronary / Cardiac Red Flag'), findsOneWidget);
    expect(find.textContaining('Shares Chest Pain, Sweating'), findsOneWidget);
    // Matched hallmark badges render properly
    expect(find.text('✓ Chest Pain'), findsWidgets);

    // Alternative causes & rule trace start collapsed to reduce cognitive load.
    final altHeader = find.textContaining('Other Possible Causes');
    await tester.ensureVisible(altHeader);
    await tester.tap(altHeader);
    await tester.pumpAndSettle();
    expect(find.textContaining('typically also presents with High Fever, Cough'),
        findsOneWidget);

    expect(find.textContaining('R2_CardiacRedFlag'), findsNothing);
    final logicHeader = find.textContaining('Rule Logic & Symptom Weights');
    await tester.ensureVisible(logicHeader);
    await tester.tap(logicHeader);
    await tester.pumpAndSettle();
    expect(find.textContaining('R2_CardiacRedFlag'), findsOneWidget);
  });

  testWidgets('Search Enter shortcut, Undo Clear, Word export, and Model Audit work',
      (WidgetTester tester) async {
    String? savedName;
    int? savedLength;
    final client = VitalApiClient(httpClient: _buildMockHttp());
    await tester.pumpWidget(
      VitalAiApp(
        apiClient: client,
        onSaveDocx: (bytes, fileName) async {
          savedName = fileName;
          savedLength = bytes.length;
          return 'Saved $fileName';
        },
      ),
    );
    await tester.pumpAndSettle();

    // Alias search + Enter adds top match
    await tester.enterText(find.byType(TextField).first, 'dyspnea');
    await tester.pumpAndSettle();
    expect(find.text('Breathlessness (dyspnea)'), findsOneWidget);
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    expect(find.text('Selected (1)'), findsOneWidget);

    // Clear all + Undo restores symptom
    await tester.tap(find.text('Clear all'));
    await tester.pumpAndSettle();
    expect(find.text('Selected (1)'), findsNothing);
    await tester.tap(find.text('Undo'));
    await tester.pumpAndSettle();
    expect(find.text('Selected (1)'), findsOneWidget);

    // Filter pill scopes visible chips cleanly
    final filterPill = find.text('Fever & Systemic');
    await tester.ensureVisible(filterPill);
    await tester.tap(filterPill);
    await tester.pumpAndSettle();
    expect(find.text('Sweating'), findsOneWidget);
    expect(find.text('Chest Pain'), findsNothing);

    await tester.ensureVisible(find.text('Sweating'));
    await tester.tap(find.text('Sweating'));
    await tester.pumpAndSettle();

    final assessBtn = find.text('Assess Triage');
    await tester.ensureVisible(assessBtn);
    await tester.tap(assessBtn);
    await tester.pumpAndSettle();

    // In-session history chip appears
    expect(find.text('Recent:'), findsOneWidget);

    // Word .docx download workflow
    final exportBtn = find.text('Download Word (.docx)');
    await tester.ensureVisible(exportBtn);
    await tester.tap(exportBtn);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).last, 'John Doe');
    await tester.tap(find.text('Download .docx'));
    await tester.pumpAndSettle();

    expect(savedName, 'vitalai_consultation_note.docx');
    expect(savedLength, 7);
    expect(find.text('Saved vitalai_consultation_note.docx'), findsOneWidget);

    // Model Audit icon is removed from the clinical header
    expect(find.byIcon(Icons.analytics_outlined), findsNothing);
  });

  testWidgets('Dark theme is default (zero purple), toggles to light, and bulk parser works',
      (WidgetTester tester) async {
    final client = VitalApiClient(httpClient: _buildMockHttp());
    await tester.pumpWidget(VitalAiApp(apiClient: client));
    await tester.pumpAndSettle();

    // Dark mode is default -> light_mode icon is shown to switch to light
    final scaffoldCtx = tester.element(find.byType(Scaffold));
    final darkScheme = Theme.of(scaffoldCtx).colorScheme;
    expect(darkScheme.brightness, Brightness.dark);
    // Verify strictly zero purple hue (primary/secondary/tertiary are teal/sky/emerald)
    expect(darkScheme.primary, const Color(0xFF14B8A6));
    expect(darkScheme.secondary, const Color(0xFF38BDF8));
    expect(darkScheme.tertiary, const Color(0xFF10B981));

    expect(find.byIcon(Icons.light_mode_outlined), findsOneWidget);
    await tester.tap(find.byIcon(Icons.light_mode_outlined));
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.dark_mode_outlined), findsOneWidget);

    // Voice dictation controls are visible without noisy provider tags
    expect(find.text('Voice Input'), findsOneWidget);
    expect(find.text('Live Voice'), findsOneWidget);
    expect(find.text('Offline Voice'), findsOneWidget);
    expect(find.text('Paste note / bulk list'), findsOneWidget);

    // Open bulk paste extractor, extract & assess
    await tester.tap(find.text('Paste note / bulk list'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byType(TextField).last,
      'chest pain, sweaty, earache, no cough',
    );
    await tester.tap(find.text('Extract & Assess'));
    await tester.pumpAndSettle();

    expect(find.text('Selected (2)'), findsOneWidget);
    expect(find.text('Not in dataset: earache'), findsOneWidget);
    expect(find.text('Ignored negated: cough'), findsOneWidget);
    expect(find.text('CRITICAL URGENCY'), findsOneWidget);
  });

  testWidgets('NEWS2 vitals, safety alerts, Confirmed Absent, History save/restore, and Print Report work',
      (WidgetTester tester) async {
    Map<String, dynamic>? lastPredict;
    String? printedHtml;
    final historyStore = <Map<String, dynamic>>[
      {
        'id': 'REC-OLD',
        'timestamp': '2026-11-26 10:00',
        'patient_name': "O'Brien",
        'primary_disease': 'Cutaneous Fungal Infection',
        'primary_probability': 0.95,
        'urgency': 'Low',
        'specialist': 'Dermatologist',
        'symptoms': ['cough'],
        'absent_symptoms': [],
        'vitals': null,
        'demographics': {'name': "O'Brien", 'age': 32, 'sex': 'male', 'comorbidities': []},
        'chronology': {'onset': 'acute', 'duration': ''},
        'allergies': [],
        'contraindications': [],
        'news2_score': 0,
        'news2_tier': 'LOW',
      },
    ];

    final client = VitalApiClient(
      httpClient: _buildMockHttp(
        historyStore: historyStore,
        onPredictPayload: (body) => lastPredict = body,
      ),
    );

    await tester.pumpWidget(
      VitalAiApp(
        apiClient: client,
        onPrintReport: (html, fileName) async {
          printedHtml = html;
          return 'Printed $fileName';
        },
      ),
    );
    await tester.pumpAndSettle();

    // Expand Vitals & NEWS2 tab and enter shock vitals
    await tester.tap(find.text('Vitals & NEWS2'));
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextField, 'Heart Rate'), '125');
    await tester.enterText(find.widgetWithText(TextField, 'Systolic BP'), '85');
    await tester.enterText(find.widgetWithText(TextField, 'SpO2'), '93');
    await tester.pumpAndSettle();
    expect(find.text('NEWS2: 7 (CRITICAL)'), findsOneWidget);

    // Switch through Demographics & Chronology tabs (verifies zero dropdown overflow)
    await tester.tap(find.text('Demographics'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Chronology'));
    await tester.pumpAndSettle();
    expect(find.text('Symptom Onset Speed'), findsOneWidget);

    // Switch to Allergies & Safety tab and toggle Aspirin allergy
    await tester.tap(find.text('Allergies & Safety'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Aspirin / NSAID Allergy'));
    await tester.pumpAndSettle();

    // Select Chest Pain + Sweating and run triage
    await tester.ensureVisible(find.text('Chest Pain'));
    await tester.tap(find.text('Chest Pain'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Sweating'));
    await tester.tap(find.text('Sweating'));
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('Assess Triage'));
    await tester.tap(find.text('Assess Triage'));
    await tester.pumpAndSettle();

    expect(lastPredict?['vitals'], isNotNull);
    expect(find.text('NEWS2 SCORE: 7'), findsOneWidget);
    expect(find.textContaining('ASPIRIN / NSAID ALLERGY'), findsOneWidget);

    // Follow-Up Questions card is promoted ABOVE Top Differential Possibilities (zero scroll!)
    final followUpTitle = find.text('Quick Follow-Up Questions');
    final diffTitle = find.text('Top Differential Possibilities');
    expect(followUpTitle, findsOneWidget);
    expect(
      tester.getTopLeft(followUpTitle).dy,
      lessThan(tester.getTopLeft(diffTitle).dy),
    );

    // Mark follow-up symptom as Confirmed Absent via clear 'No' button
    await tester.ensureVisible(find.text('No'));
    await tester.tap(find.text('No'));
    await tester.pumpAndSettle();
    expect(lastPredict?['absent_symptoms'], contains('breathlessness'));
    expect(find.text('No Breathlessness'), findsOneWidget);

    // Print report generates clean HTML sheet
    await tester.ensureVisible(find.text('Print Report'));
    await tester.tap(find.text('Print Report'));
    await tester.pumpAndSettle();
    expect(printedHtml, contains('VitalAI — Clinical Decision Support'));
    expect(printedHtml, contains('NEWS2: 7'));

    // Save to persistent History
    await tester.ensureVisible(find.text('Save History'));
    await tester.tap(find.text('Save History'));
    await tester.pumpAndSettle();
    expect(find.text('History (2)'), findsOneWidget);

    // Open History drawer & load O'Brien (null vitals) -> MUST clear prior vitals (zero bleed!)
    await tester.tap(find.text('History (2)'));
    await tester.pumpAndSettle();
    expect(find.textContaining("O'Brien"), findsOneWidget);
    await tester.tap(find.text('Load').last);
    await tester.pumpAndSettle();

    // Stale NEWS2 badge must be gone after restoring a null-vitals record!
    expect(find.text('NEWS2: 7 (CRITICAL)'), findsNothing);
    expect(lastPredict?['vitals'], isNull);
  });

  testWidgets('Live follow-up questions appear immediately upon selecting a symptom before Assess Triage',
      (WidgetTester tester) async {
    Map<String, dynamic>? lastFollowUpReq;
    Map<String, dynamic>? lastPredictReq;
    final client = VitalApiClient(
      httpClient: _buildMockHttp(
        onSuggestFollowUpsPayload: (body) => lastFollowUpReq = body,
        onPredictPayload: (body) => lastPredictReq = body,
      ),
    );
    await tester.pumpWidget(VitalAiApp(apiClient: client));
    await tester.pumpAndSettle();

    // Empty state initially
    expect(find.text('Ready for Clinical Triage'), findsOneWidget);
    expect(find.text('Quick Follow-Up Questions'), findsNothing);

    // Select single symptom -> live follow-up questions appear immediately BEFORE pressing Assess Triage
    await tester.ensureVisible(find.text('Chest Pain'));
    await tester.tap(find.text('Chest Pain'));
    await tester.pumpAndSettle();

    expect(lastPredictReq, isNull);
    expect(lastFollowUpReq?['symptoms'], contains('chest_pain'));
    expect(find.text('Quick Follow-Up Questions'), findsOneWidget);
    expect(find.text('Guided Intake'), findsOneWidget);
    expect(find.text('Do you also have cough?'), findsOneWidget);
    expect(
      find.text('Repeated coughing, whether dry and hacking or wet.'),
      findsOneWidget,
    );
    expect(find.textContaining('Helps distinguish'), findsNothing);
    expect(find.text('Assess Triage Now'), findsOneWidget);

    // Answering No marks symptom absent and refreshes live follow-ups without forcing triage yet
    await tester.ensureVisible(find.text('No').first);
    await tester.tap(find.text('No').first);
    await tester.pumpAndSettle();

    expect(lastPredictReq, isNull);
    expect(lastFollowUpReq?['absent_symptoms'], contains('cough'));
    expect(find.text('No Cough'), findsOneWidget);
    expect(find.text('Do you also have cough?'), findsNothing);

    // Tapping Assess Triage Now submits selected + confirmed-absent symptoms
    await tester.ensureVisible(find.text('Assess Triage Now'));
    await tester.tap(find.text('Assess Triage Now'));
    await tester.pumpAndSettle();

    expect(lastPredictReq?['symptoms'], contains('chest_pain'));
    expect(lastPredictReq?['absent_symptoms'], contains('cough'));
    expect(find.text('CRITICAL URGENCY'), findsOneWidget);
  });

  testWidgets('Phone viewport (390x844) supports real PageView swipe navigation with zero overflow',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    final client = VitalApiClient(httpClient: _buildMockHttp());
    await tester.pumpWidget(VitalAiApp(apiClient: client));
    await tester.pumpAndSettle();

    // Compact mobile AppBar (no Model Audit) + collapsed Bedside Context + bottom NavigationBar
    expect(find.text('VitalAI'), findsOneWidget);
    expect(find.byIcon(Icons.analytics_outlined), findsNothing);
    expect(find.text('Bedside Context'), findsOneWidget);
    expect(find.byType(NavigationBar), findsOneWidget);
    expect(find.byType(PageView), findsOneWidget);
    // Dead voice buttons are hidden on compact native mobile; clean AI note CTA shown
    expect(find.text('Live Voice'), findsNothing);
    expect(find.text('Describe or paste symptoms (AI Note)'), findsOneWidget);

    // Select a symptom -> sticky bottom Assess Triage + Q&A buttons + swipe hint appear
    await tester.ensureVisible(find.text('Chest Pain'));
    await tester.tap(find.text('Chest Pain'));
    await tester.pumpAndSettle();
    expect(find.text('Assess Triage (1)'), findsOneWidget);
    expect(find.text('Q&A (2)'), findsOneWidget);
    expect(find.textContaining('swipe left or tap Q&A'), findsOneWidget);

    // Real horizontal swipe left transitions smoothly to Page 1 (Triage & Q&A)
    await tester.drag(find.byType(PageView), const Offset(-320, 0));
    await tester.pumpAndSettle();
    expect(find.text('Quick Follow-Up Questions'), findsOneWidget);
    expect(find.text('Do you also have cough?'), findsOneWidget);

    // Real horizontal swipe right returns smoothly to Page 0 (Symptoms)
    await tester.drag(find.byType(PageView), const Offset(320, 0));
    await tester.pumpAndSettle();
    expect(find.text('Patient Symptoms'), findsOneWidget);

    // Swipe left back to Q&A and run triage -> Urgency banner renders cleanly with zero overflow
    await tester.drag(find.byType(PageView), const Offset(-320, 0));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Assess Triage Now'));
    await tester.tap(find.text('Assess Triage Now'));
    await tester.pumpAndSettle();
    expect(find.text('CRITICAL URGENCY'), findsOneWidget);
  });

  testWidgets('Offline backend displays retry banner cleanly',
      (WidgetTester tester) async {
    final client = VitalApiClient(httpClient: _buildMockHttp(failConnection: true));
    await tester.pumpWidget(VitalAiApp(apiClient: client));
    await tester.pumpAndSettle();

    expect(find.textContaining('Cannot reach backend'), findsOneWidget);
    expect(find.text('Retry'), findsOneWidget);
  });
}
