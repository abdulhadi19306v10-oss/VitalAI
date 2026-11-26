// Strongly-typed clinical data models matching VitalAI FastAPI v2 schemas.

class SymptomItem {
  final String key;
  final String displayName;
  final List<String> aliases;
  final String category;

  const SymptomItem({
    required this.key,
    required this.displayName,
    this.aliases = const [],
    this.category = 'General',
  });

  factory SymptomItem.fromJson(Map<String, dynamic> json) {
    return SymptomItem(
      key: json['key'] as String,
      displayName: json['display_name'] as String,
      aliases: List<String>.from(json['aliases'] as List? ?? const []),
      category: json['category'] as String? ?? 'General',
    );
  }
}

class News2Summary {
  final int score;
  final String riskLevel;
  final String tier; // LOW, MODERATE, HIGH, CRITICAL
  final List<String> alerts;
  final bool hasVitals;
  final bool hasRedScore;
  final Map<String, int> parameterScores;

  const News2Summary({
    this.score = 0,
    this.riskLevel = 'Normal Physiological Range',
    this.tier = 'LOW',
    this.alerts = const [],
    this.hasVitals = false,
    this.hasRedScore = false,
    this.parameterScores = const {},
  });

  factory News2Summary.fromJson(Map<String, dynamic> json) {
    final rawParams = json['parameter_scores'] as Map? ?? const {};
    return News2Summary(
      score: (json['score'] as num? ?? 0).toInt(),
      riskLevel: json['risk_level'] as String? ?? 'Normal Physiological Range',
      tier: json['tier'] as String? ?? 'LOW',
      alerts: List<String>.from(json['alerts'] as List? ?? const []),
      hasVitals: json['has_vitals'] as bool? ?? false,
      hasRedScore: json['has_red_score'] as bool? ?? false,
      parameterScores: {
        for (final e in rawParams.entries)
          e.key.toString(): (e.value as num).toInt(),
      },
    );
  }
}

class VitalsData {
  final double? hr;
  final double? bpSys;
  final double? bpDia;
  final double? spo2;
  final double? temp;
  final double? rr;

  const VitalsData({
    this.hr,
    this.bpSys,
    this.bpDia,
    this.spo2,
    this.temp,
    this.rr,
  });

  bool get hasAny =>
      hr != null ||
      bpSys != null ||
      bpDia != null ||
      spo2 != null ||
      temp != null ||
      rr != null;

  Map<String, dynamic> toJson() => {
        if (hr != null) 'hr': hr,
        if (bpSys != null) 'bp_sys': bpSys,
        if (bpDia != null) 'bp_dia': bpDia,
        if (spo2 != null) 'spo2': spo2,
        if (temp != null) 'temp': temp,
        if (rr != null) 'rr': rr,
      };

  factory VitalsData.fromJson(Map<String, dynamic>? json) {
    if (json == null) return const VitalsData();
    double? numVal(dynamic v) {
      if (v == null) return null;
      if (v is num) return v.toDouble();
      return double.tryParse(v.toString());
    }

    return VitalsData(
      hr: numVal(json['hr']),
      bpSys: numVal(json['bp_sys']),
      bpDia: numVal(json['bp_dia']),
      spo2: numVal(json['spo2']),
      temp: numVal(json['temp']),
      rr: numVal(json['rr']),
    );
  }

  /// Exact mirror of backend/logic/news2.py continuous thresholds for live preview.
  News2Summary computeNews2Preview() {
    if (!hasAny) return const News2Summary();
    var score = 0;
    final alerts = <String>[];
    final params = <String, int>{};
    var hasRed = false;
    var hasDiaCrisis = false;

    if (rr != null) {
      final v = rr!;
      int pts;
      if (v <= 8.0) {
        pts = 3;
        alerts.add('Critical Bradypnea (${v.toStringAsFixed(0)} /min)');
      } else if (v < 12.0) {
        pts = 1;
      } else if (v <= 20.0) {
        pts = 0;
      } else if (v <= 24.0) {
        pts = 2;
        alerts.add('Tachypnea (${v.toStringAsFixed(0)} /min)');
      } else {
        pts = 3;
        alerts.add('Severe Tachypnea (${v.toStringAsFixed(0)} /min)');
      }
      score += pts;
      params['rr'] = pts;
      if (pts == 3) hasRed = true;
    }

    if (spo2 != null) {
      final v = spo2!;
      int pts;
      if (v <= 91.0) {
        pts = 3;
        alerts.add('Critical Hypoxia (SpO2 ${v.toStringAsFixed(0)}%)');
      } else if (v <= 93.0) {
        pts = 2;
        alerts.add('Hypoxia (SpO2 ${v.toStringAsFixed(0)}%)');
      } else if (v <= 95.0) {
        pts = 1;
      } else {
        pts = 0;
      }
      score += pts;
      params['spo2'] = pts;
      if (pts == 3) hasRed = true;
    }

    if (bpSys != null) {
      final v = bpSys!;
      int pts;
      if (v <= 90.0) {
        pts = 3;
        alerts.add('Hypotensive Shock (${v.toStringAsFixed(0)} mmHg)');
      } else if (v <= 100.0) {
        pts = 2;
        alerts.add('Hypotension (${v.toStringAsFixed(0)} mmHg)');
      } else if (v <= 110.0) {
        pts = 1;
      } else if (v < 220.0) {
        pts = 0;
        if (v >= 180.0) {
          alerts.add('Severe Hypertension (${v.toStringAsFixed(0)} mmHg)');
        }
      } else {
        pts = 3;
        alerts.add('Hypertensive Crisis (${v.toStringAsFixed(0)} mmHg)');
      }
      score += pts;
      params['bp_sys'] = pts;
      if (pts == 3) hasRed = true;
    }

    if (bpDia != null) {
      final v = bpDia!;
      if (v >= 120.0) {
        hasDiaCrisis = true;
        alerts.add('Hypertensive Crisis (Diastolic ${v.toStringAsFixed(0)} mmHg)');
      } else if (v >= 110.0) {
        alerts.add('Severe Diastolic HTN (${v.toStringAsFixed(0)} mmHg)');
      }
    }

    if (hr != null) {
      final v = hr!;
      int pts;
      if (v <= 40.0) {
        pts = 3;
        alerts.add('Critical Bradycardia (${v.toStringAsFixed(0)} BPM)');
      } else if (v <= 50.0) {
        pts = 1;
      } else if (v <= 90.0) {
        pts = 0;
      } else if (v <= 110.0) {
        pts = 1;
      } else if (v <= 130.0) {
        pts = 2;
        alerts.add('Tachycardia (${v.toStringAsFixed(0)} BPM)');
      } else {
        pts = 3;
        alerts.add('Severe Tachycardia (${v.toStringAsFixed(0)} BPM)');
      }
      score += pts;
      params['hr'] = pts;
      if (pts == 3) hasRed = true;
    }

    if (temp != null) {
      final v = temp!;
      int pts;
      if (v <= 35.0) {
        pts = 3;
        alerts.add('Hypothermia (${v.toStringAsFixed(1)}°C)');
      } else if (v <= 36.0) {
        pts = 1;
      } else if (v <= 38.0) {
        pts = 0;
      } else if (v <= 39.0) {
        pts = 1;
      } else {
        pts = 2;
        alerts.add('High Fever (${v.toStringAsFixed(1)}°C)');
      }
      score += pts;
      params['temp'] = pts;
      if (pts == 3) hasRed = true;
    }

    String tier;
    String risk;
    if (score >= 7 || hasDiaCrisis) {
      tier = 'CRITICAL';
      risk = 'High Clinical Risk (Emergency Response)';
    } else if (score >= 5 || hasRed) {
      tier = 'HIGH';
      risk = 'Medium / Red-Score Clinical Risk (Urgent Medical Review)';
    } else if (score >= 1 || alerts.isNotEmpty) {
      tier = 'MODERATE';
      risk = 'Low-Medium Clinical Risk (Clinical Assessment)';
    } else {
      tier = 'LOW';
      risk = 'Normal Physiological Range';
    }

    return News2Summary(
      score: score,
      riskLevel: risk,
      tier: tier,
      alerts: alerts,
      hasVitals: true,
      hasRedScore: hasRed,
      parameterScores: params,
    );
  }
}

class DemographicsData {
  final String name;
  final int? age;
  final String sex;
  final String smoking;
  final bool pregnancy;
  final List<String> comorbidities;

  const DemographicsData({
    this.name = '',
    this.age,
    this.sex = 'male',
    this.smoking = 'never',
    this.pregnancy = false,
    this.comorbidities = const [],
  });

  bool get hasClinicalData =>
      name.trim().isNotEmpty ||
      age != null ||
      smoking != 'never' ||
      pregnancy ||
      comorbidities.isNotEmpty;

  Map<String, dynamic> toJson() => {
        'name': name.trim(),
        if (age != null) 'age': age,
        'sex': sex,
        'smoking': smoking,
        'pregnancy': pregnancy,
        'comorbidities': comorbidities,
      };

  factory DemographicsData.fromJson(Map<String, dynamic>? json) {
    if (json == null) return const DemographicsData();
    int? parseAge(dynamic v) {
      if (v == null) return null;
      if (v is int) return v;
      if (v is num) return v.toInt();
      return int.tryParse(v.toString());
    }

    return DemographicsData(
      name: json['name'] as String? ?? '',
      age: parseAge(json['age']),
      sex: json['sex'] as String? ?? 'male',
      smoking: json['smoking'] as String? ?? 'never',
      pregnancy: json['pregnancy'] as bool? ?? false,
      comorbidities: List<String>.from(json['comorbidities'] as List? ?? const []),
    );
  }
}

class ChronologyData {
  final String onset;
  final String duration;

  const ChronologyData({
    this.onset = 'acute',
    this.duration = '',
  });

  bool get hasCustomData => onset != 'acute' || duration.trim().isNotEmpty;

  Map<String, dynamic> toJson() => {
        'onset': onset,
        'duration': duration.trim(),
      };

  factory ChronologyData.fromJson(Map<String, dynamic>? json) {
    if (json == null) return const ChronologyData();
    return ChronologyData(
      onset: json['onset'] as String? ?? 'acute',
      duration: json['duration'] as String? ?? '',
    );
  }
}

class ClinicalIntakeData {
  final VitalsData vitals;
  final DemographicsData demographics;
  final ChronologyData chronology;
  final List<String> allergies;
  final List<String> contraindications;

  const ClinicalIntakeData({
    this.vitals = const VitalsData(),
    this.demographics = const DemographicsData(),
    this.chronology = const ChronologyData(),
    this.allergies = const [],
    this.contraindications = const [],
  });

  bool get hasAny =>
      vitals.hasAny ||
      demographics.hasClinicalData ||
      chronology.hasCustomData ||
      allergies.isNotEmpty ||
      contraindications.isNotEmpty;

  int get activeSectionCount {
    var count = 0;
    if (vitals.hasAny) count++;
    if (demographics.hasClinicalData) count++;
    if (chronology.hasCustomData) count++;
    if (allergies.isNotEmpty || contraindications.isNotEmpty) count++;
    return count;
  }

  ClinicalIntakeData copyWith({
    VitalsData? vitals,
    DemographicsData? demographics,
    ChronologyData? chronology,
    List<String>? allergies,
    List<String>? contraindications,
  }) {
    return ClinicalIntakeData(
      vitals: vitals ?? this.vitals,
      demographics: demographics ?? this.demographics,
      chronology: chronology ?? this.chronology,
      allergies: allergies ?? this.allergies,
      contraindications: contraindications ?? this.contraindications,
    );
  }
}

class SavedConsultationRecord {
  final String id;
  final String timestamp;
  final String patientName;
  final String primaryDisease;
  final double primaryProbability;
  final String urgency;
  final String specialist;
  final List<String> symptoms;
  final List<String> absentSymptoms;
  final VitalsData vitals;
  final DemographicsData demographics;
  final ChronologyData chronology;
  final List<String> allergies;
  final List<String> contraindications;
  final int news2Score;
  final String news2Tier;

  const SavedConsultationRecord({
    this.id = '',
    this.timestamp = '',
    this.patientName = 'Patient',
    required this.primaryDisease,
    this.primaryProbability = 0.0,
    required this.urgency,
    required this.specialist,
    required this.symptoms,
    this.absentSymptoms = const [],
    this.vitals = const VitalsData(),
    this.demographics = const DemographicsData(),
    this.chronology = const ChronologyData(),
    this.allergies = const [],
    this.contraindications = const [],
    this.news2Score = 0,
    this.news2Tier = 'LOW',
  });

  Map<String, dynamic> toJson() => {
        if (id.isNotEmpty) 'id': id,
        if (timestamp.isNotEmpty) 'timestamp': timestamp,
        'patient_name': patientName.trim().isEmpty ? 'Patient' : patientName.trim(),
        'primary_disease': primaryDisease,
        'primary_probability': primaryProbability,
        'urgency': urgency,
        'specialist': specialist,
        'symptoms': symptoms,
        'absent_symptoms': absentSymptoms,
        'vitals': vitals.hasAny ? vitals.toJson() : null,
        'demographics': demographics.toJson(),
        'chronology': chronology.toJson(),
        'allergies': allergies,
        'contraindications': contraindications,
        'news2_score': news2Score,
        'news2_tier': news2Tier,
      };

  factory SavedConsultationRecord.fromJson(Map<String, dynamic> json) {
    return SavedConsultationRecord(
      id: json['id'] as String? ?? '',
      timestamp: json['timestamp'] as String? ?? '',
      patientName: json['patient_name'] as String? ?? 'Patient',
      primaryDisease: json['primary_disease'] as String? ?? 'Unknown',
      primaryProbability: (json['primary_probability'] as num? ?? 0).toDouble(),
      urgency: json['urgency'] as String? ?? 'Low',
      specialist: json['specialist'] as String? ?? 'General Physician',
      symptoms: List<String>.from(json['symptoms'] as List? ?? const []),
      absentSymptoms:
          List<String>.from(json['absent_symptoms'] as List? ?? const []),
      vitals: VitalsData.fromJson(json['vitals'] as Map<String, dynamic>?),
      demographics:
          DemographicsData.fromJson(json['demographics'] as Map<String, dynamic>?),
      chronology:
          ChronologyData.fromJson(json['chronology'] as Map<String, dynamic>?),
      allergies: List<String>.from(json['allergies'] as List? ?? const []),
      contraindications:
          List<String>.from(json['contraindications'] as List? ?? const []),
      news2Score: (json['news2_score'] as num? ?? 0).toInt(),
      news2Tier: json['news2_tier'] as String? ?? 'LOW',
    );
  }
}

class ConsultationEntry {
  final DateTime timestamp;
  final Set<String> symptoms;
  final Set<String> absentSymptoms;
  final ClinicalIntakeData context;
  final PredictResponse response;

  const ConsultationEntry({
    required this.timestamp,
    required this.symptoms,
    this.absentSymptoms = const {},
    this.context = const ClinicalIntakeData(),
    required this.response,
  });
}

class HealthStatus {
  final String status;
  final bool modelLoaded;
  final String? modelType;
  final int nFeatures;
  final int nClasses;
  final bool llmTranslatorConfigured;
  final String? llmProvider;
  final String? llmModel;
  final bool localSttAvailable;

  const HealthStatus({
    required this.status,
    required this.modelLoaded,
    this.modelType,
    required this.nFeatures,
    required this.nClasses,
    this.llmTranslatorConfigured = false,
    this.llmProvider,
    this.llmModel,
    this.localSttAvailable = false,
  });

  factory HealthStatus.fromJson(Map<String, dynamic> json) {
    return HealthStatus(
      status: json['status'] as String,
      modelLoaded: json['model_loaded'] as bool? ?? false,
      modelType: json['model_type'] as String?,
      nFeatures: json['n_features'] as int? ?? 0,
      nClasses: json['n_classes'] as int? ?? 0,
      llmTranslatorConfigured:
          json['llm_translator_configured'] as bool? ?? false,
      llmProvider: json['llm_provider'] as String?,
      llmModel: json['llm_model'] as String?,
      localSttAvailable: json['local_stt_available'] as bool? ?? false,
    );
  }
}

class TranscribeResponse {
  final String transcript;
  final String mode;
  final String language;
  final String note;

  const TranscribeResponse({
    required this.transcript,
    required this.mode,
    this.language = 'en',
    this.note = '',
  });

  factory TranscribeResponse.fromJson(Map<String, dynamic> json) {
    return TranscribeResponse(
      transcript: json['transcript'] as String? ?? '',
      mode: json['mode'] as String? ?? '',
      language: json['language'] as String? ?? 'en',
      note: json['note'] as String? ?? '',
    );
  }
}

class ParseSymptomsResponse {
  final List<SymptomItem> matchedSymptoms;
  final List<String> unmappedTerms;
  final List<String> negatedTerms;
  final String mode;
  final String note;

  const ParseSymptomsResponse({
    required this.matchedSymptoms,
    required this.unmappedTerms,
    required this.negatedTerms,
    required this.mode,
    required this.note,
  });

  factory ParseSymptomsResponse.fromJson(Map<String, dynamic> json) {
    return ParseSymptomsResponse(
      matchedSymptoms: (json['matched_symptoms'] as List? ?? const [])
          .map((e) => SymptomItem.fromJson(e as Map<String, dynamic>))
          .toList(),
      unmappedTerms:
          List<String>.from(json['unmapped_terms'] as List? ?? const []),
      negatedTerms:
          List<String>.from(json['negated_terms'] as List? ?? const []),
      mode: json['mode'] as String? ?? 'local_parser',
      note: json['note'] as String? ?? '',
    );
  }
}

class DiseaseCandidate {
  final String disease;
  final String displayName;
  final double probability;
  final int rank;
  final String category;
  final String baseUrgency;
  final List<String> supportingSymptoms;
  final List<String> missingHallmarks;
  final String reasoningSummary;

  const DiseaseCandidate({
    required this.disease,
    required this.displayName,
    required this.probability,
    required this.rank,
    required this.category,
    required this.baseUrgency,
    this.supportingSymptoms = const [],
    this.missingHallmarks = const [],
    this.reasoningSummary = '',
  });

  factory DiseaseCandidate.fromJson(Map<String, dynamic> json) {
    return DiseaseCandidate(
      disease: json['disease'] as String,
      displayName: json['display_name'] as String,
      probability: (json['probability'] as num).toDouble(),
      rank: json['rank'] as int,
      category: json['category'] as String,
      baseUrgency: json['base_urgency'] as String,
      supportingSymptoms:
          List<String>.from(json['supporting_symptoms'] as List? ?? const []),
      missingHallmarks:
          List<String>.from(json['missing_hallmarks'] as List? ?? const []),
      reasoningSummary: json['reasoning_summary'] as String? ?? '',
    );
  }
}

class AlternativeCause {
  final String disease;
  final String displayName;
  final double probability;
  final String baseUrgency;
  final List<String> matchedSymptoms;
  final List<String> missingHallmarks;
  final String whyPossible;

  const AlternativeCause({
    required this.disease,
    required this.displayName,
    required this.probability,
    required this.baseUrgency,
    required this.matchedSymptoms,
    required this.missingHallmarks,
    required this.whyPossible,
  });

  factory AlternativeCause.fromJson(Map<String, dynamic> json) {
    return AlternativeCause(
      disease: json['disease'] as String,
      displayName: json['display_name'] as String,
      probability: (json['probability'] as num).toDouble(),
      baseUrgency: json['base_urgency'] as String,
      matchedSymptoms:
          List<String>.from(json['matched_symptoms'] as List? ?? const []),
      missingHallmarks:
          List<String>.from(json['missing_hallmarks'] as List? ?? const []),
      whyPossible: json['why_possible'] as String? ?? '',
    );
  }
}

class SymptomCauseGroup {
  final String symptom;
  final String displayName;
  final List<String> possibleDiseases;

  const SymptomCauseGroup({
    required this.symptom,
    required this.displayName,
    required this.possibleDiseases,
  });

  factory SymptomCauseGroup.fromJson(Map<String, dynamic> json) {
    return SymptomCauseGroup(
      symptom: json['symptom'] as String,
      displayName: json['display_name'] as String,
      possibleDiseases:
          List<String>.from(json['possible_diseases'] as List? ?? const []),
    );
  }
}

class SymptomContribution {
  final String symptom;
  final String displayName;
  final double logLikelihoodLift;

  const SymptomContribution({
    required this.symptom,
    required this.displayName,
    required this.logLikelihoodLift,
  });

  factory SymptomContribution.fromJson(Map<String, dynamic> json) {
    return SymptomContribution(
      symptom: json['symptom'] as String,
      displayName: json['display_name'] as String,
      logLikelihoodLift: (json['log_likelihood_lift'] as num).toDouble(),
    );
  }
}

class FollowUpSymptom {
  final String symptom;
  final String displayName;
  final double separationScore;
  final String favors;
  final String clinicalQuestion;
  final String differentialContext;
  final String symptomDescription;

  const FollowUpSymptom({
    required this.symptom,
    required this.displayName,
    required this.separationScore,
    required this.favors,
    this.clinicalQuestion = '',
    this.differentialContext = '',
    this.symptomDescription = '',
  });

  factory FollowUpSymptom.fromJson(Map<String, dynamic> json) {
    final disp = json['display_name'] as String;
    return FollowUpSymptom(
      symptom: json['symptom'] as String,
      displayName: disp,
      separationScore: (json['separation_score'] as num).toDouble(),
      favors: json['favors'] as String,
      clinicalQuestion: json['clinical_question'] as String? ??
          'Do you also have ${disp.toLowerCase()}?',
      differentialContext: json['differential_context'] as String? ?? '',
      symptomDescription: json['symptom_description'] as String? ?? '',
    );
  }
}

class UncertaintySummary {
  final double normalizedEntropy;
  final double confidenceMargin;
  final bool lowConfidence;

  const UncertaintySummary({
    required this.normalizedEntropy,
    required this.confidenceMargin,
    required this.lowConfidence,
  });

  factory UncertaintySummary.fromJson(Map<String, dynamic> json) {
    return UncertaintySummary(
      normalizedEntropy: (json['normalized_entropy'] as num).toDouble(),
      confidenceMargin: (json['confidence_margin'] as num).toDouble(),
      lowConfidence: json['low_confidence'] as bool? ?? false,
    );
  }
}

class TriageOutcome {
  final String urgency;
  final String specialist;
  final String category;
  final List<String> redFlags;
  final List<String> immediateActions;
  final List<String> precautions;
  final List<String> warnings;
  final bool differentialAlert;
  final News2Summary? news2;
  final List<String> demographicAlerts;
  final List<String> contraindications;

  const TriageOutcome({
    required this.urgency,
    required this.specialist,
    required this.category,
    required this.redFlags,
    required this.immediateActions,
    required this.precautions,
    required this.warnings,
    required this.differentialAlert,
    this.news2,
    this.demographicAlerts = const [],
    this.contraindications = const [],
  });

  factory TriageOutcome.fromJson(Map<String, dynamic> json) {
    return TriageOutcome(
      urgency: json['urgency'] as String,
      specialist: json['specialist'] as String,
      category: json['category'] as String,
      redFlags: List<String>.from(json['red_flags'] as List? ?? const []),
      immediateActions:
          List<String>.from(json['immediate_actions'] as List? ?? const []),
      precautions: List<String>.from(json['precautions'] as List? ?? const []),
      warnings: List<String>.from(json['warnings'] as List? ?? const []),
      differentialAlert: json['differential_alert'] as bool? ?? false,
      news2: json['news2'] != null
          ? News2Summary.fromJson(json['news2'] as Map<String, dynamic>)
          : null,
      demographicAlerts:
          List<String>.from(json['demographic_alerts'] as List? ?? const []),
      contraindications:
          List<String>.from(json['contraindications'] as List? ?? const []),
    );
  }
}

class InferenceStep {
  final int iteration;
  final String ruleName;
  final List<String> matchedFacts;
  final List<String> assertedFacts;
  final String explanation;

  const InferenceStep({
    required this.iteration,
    required this.ruleName,
    required this.matchedFacts,
    required this.assertedFacts,
    required this.explanation,
  });

  factory InferenceStep.fromJson(Map<String, dynamic> json) {
    return InferenceStep(
      iteration: json['iteration'] as int,
      ruleName: json['rule_name'] as String,
      matchedFacts: List<String>.from(json['matched_facts'] as List? ?? const []),
      assertedFacts:
          List<String>.from(json['asserted_facts'] as List? ?? const []),
      explanation: json['explanation'] as String,
    );
  }
}

class PredictResponse {
  final List<String> normalizedSymptoms;
  final List<DiseaseCandidate> predictions;
  final String primaryReasoning;
  final List<AlternativeCause> alternativeCauses;
  final List<SymptomCauseGroup> symptomCauses;
  final UncertaintySummary uncertainty;
  final List<SymptomContribution> symptomContributions;
  final List<FollowUpSymptom> followUpSymptoms;
  final TriageOutcome triage;
  final List<InferenceStep> inferenceTrace;
  final String disclaimer;

  const PredictResponse({
    required this.normalizedSymptoms,
    required this.predictions,
    this.primaryReasoning = '',
    this.alternativeCauses = const [],
    this.symptomCauses = const [],
    required this.uncertainty,
    required this.symptomContributions,
    required this.followUpSymptoms,
    required this.triage,
    required this.inferenceTrace,
    required this.disclaimer,
  });

  factory PredictResponse.fromJson(Map<String, dynamic> json) {
    return PredictResponse(
      normalizedSymptoms:
          List<String>.from(json['normalized_symptoms'] as List? ?? const []),
      predictions: (json['predictions'] as List)
          .map((e) => DiseaseCandidate.fromJson(e as Map<String, dynamic>))
          .toList(),
      primaryReasoning: json['primary_reasoning'] as String? ?? '',
      alternativeCauses: (json['alternative_causes'] as List? ?? const [])
          .map((e) => AlternativeCause.fromJson(e as Map<String, dynamic>))
          .toList(),
      symptomCauses: (json['symptom_causes'] as List? ?? const [])
          .map((e) => SymptomCauseGroup.fromJson(e as Map<String, dynamic>))
          .toList(),
      uncertainty: UncertaintySummary.fromJson(
          json['uncertainty'] as Map<String, dynamic>),
      symptomContributions: (json['symptom_contributions'] as List? ?? const [])
          .map((e) => SymptomContribution.fromJson(e as Map<String, dynamic>))
          .toList(),
      followUpSymptoms: (json['follow_up_symptoms'] as List? ?? const [])
          .map((e) => FollowUpSymptom.fromJson(e as Map<String, dynamic>))
          .toList(),
      triage: TriageOutcome.fromJson(json['triage'] as Map<String, dynamic>),
      inferenceTrace: (json['inference_trace'] as List? ?? const [])
          .map((e) => InferenceStep.fromJson(e as Map<String, dynamic>))
          .toList(),
      disclaimer: json['disclaimer'] as String? ?? '',
    );
  }
}
