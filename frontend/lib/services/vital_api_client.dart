import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;

import '../models/triage_models.dart';

class ApiException implements Exception {
  final String message;
  final int? statusCode;

  const ApiException(this.message, {this.statusCode});

  @override
  String toString() => message;
}

/// Lightweight REST client connecting Flutter UI to the VitalAI FastAPI backend.
class VitalApiClient {
  String baseUrl;
  final http.Client _http;

  VitalApiClient({
    this.baseUrl = 'http://127.0.0.1:8000',
    http.Client? httpClient,
  }) : _http = httpClient ?? http.Client();

  Uri _uri(String path) {
    final trimmed = baseUrl.trim().replaceAll(RegExp(r'/+$'), '');
    return Uri.parse('$trimmed$path');
  }

  Map<String, dynamic> _clinicalPayload(
    List<String> symptoms, {
    int topK = 3,
    List<String> absentSymptoms = const [],
    ClinicalIntakeData? context,
  }) {
    final body = <String, dynamic>{
      'symptoms': symptoms,
      'top_k': topK,
      if (absentSymptoms.isNotEmpty) 'absent_symptoms': absentSymptoms,
    };
    if (context != null) {
      if (context.vitals.hasAny) {
        body['vitals'] = context.vitals.toJson();
      }
      if (context.demographics.hasClinicalData) {
        body['demographics'] = context.demographics.toJson();
      }
      if (context.chronology.hasCustomData) {
        body['chronology'] = context.chronology.toJson();
      }
      if (context.allergies.isNotEmpty) {
        body['allergies'] = context.allergies;
      }
      if (context.contraindications.isNotEmpty) {
        body['contraindications'] = context.contraindications;
      }
    }
    return body;
  }

  Future<HealthStatus> fetchHealth() async {
    final response = await _http
        .get(_uri('/health'))
        .timeout(const Duration(seconds: 6));
    if (response.statusCode != 200) {
      throw ApiException(
        _extractError(utf8.decode(response.bodyBytes), 'Health check failed'),
        statusCode: response.statusCode,
      );
    }
    return HealthStatus.fromJson(
      jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>,
    );
  }

  Future<List<SymptomItem>> fetchSymptoms() async {
    final response = await _http
        .get(_uri('/symptoms'))
        .timeout(const Duration(seconds: 6));
    if (response.statusCode != 200) {
      throw ApiException(
        _extractError(
            utf8.decode(response.bodyBytes), 'Unable to load symptom catalog'),
        statusCode: response.statusCode,
      );
    }
    final data =
        jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>;
    final items = data['symptoms'] as List? ?? const [];
    return items
        .map((e) => SymptomItem.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<PredictResponse> predict(
    List<String> symptoms, {
    int topK = 3,
    List<String> absentSymptoms = const [],
    ClinicalIntakeData? context,
  }) async {
    final payload = _clinicalPayload(
      symptoms,
      topK: topK,
      absentSymptoms: absentSymptoms,
      context: context,
    );
    final response = await _http
        .post(
          _uri('/predict'),
          headers: const {'Content-Type': 'application/json'},
          body: jsonEncode(payload),
        )
        .timeout(const Duration(seconds: 8));
    if (response.statusCode != 200) {
      throw ApiException(
        _extractError(
            utf8.decode(response.bodyBytes), 'Prediction request failed'),
        statusCode: response.statusCode,
      );
    }
    return PredictResponse.fromJson(
      jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>,
    );
  }

  Future<List<FollowUpSymptom>> suggestFollowUps(
    List<String> symptoms, {
    List<String> absentSymptoms = const [],
    int maxQuestions = 4,
  }) async {
    final response = await _http
        .post(
          _uri('/suggest-followups'),
          headers: const {'Content-Type': 'application/json'},
          body: jsonEncode({
            'symptoms': symptoms,
            if (absentSymptoms.isNotEmpty) 'absent_symptoms': absentSymptoms,
            'max_questions': maxQuestions,
          }),
        )
        .timeout(const Duration(seconds: 6));
    if (response.statusCode != 200) {
      throw ApiException(
        _extractError(
          utf8.decode(response.bodyBytes),
          'Unable to load follow-up questions',
        ),
        statusCode: response.statusCode,
      );
    }
    final data =
        jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>;
    final list = data['follow_up_symptoms'] as List? ?? const [];
    return list
        .map((e) => FollowUpSymptom.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<Uint8List> exportDocx(
    List<String> symptoms, {
    String patientName = '',
    int topK = 3,
    List<String> absentSymptoms = const [],
    ClinicalIntakeData? context,
  }) async {
    final payload = _clinicalPayload(
      symptoms,
      topK: topK,
      absentSymptoms: absentSymptoms,
      context: context,
    );
    payload['patient_name'] = patientName;

    final response = await _http
        .post(
          _uri('/export-docx'),
          headers: const {'Content-Type': 'application/json'},
          body: jsonEncode(payload),
        )
        .timeout(const Duration(seconds: 10));
    if (response.statusCode != 200) {
      throw ApiException(
        _extractError(
            utf8.decode(response.bodyBytes), 'Word report export failed'),
        statusCode: response.statusCode,
      );
    }
    return response.bodyBytes;
  }

  Future<List<SavedConsultationRecord>> fetchHistory() async {
    final response = await _http
        .get(_uri('/history'))
        .timeout(const Duration(seconds: 6));
    if (response.statusCode != 200) {
      throw ApiException(
        _extractError(
            utf8.decode(response.bodyBytes), 'Unable to load consultation history'),
        statusCode: response.statusCode,
      );
    }
    final list = jsonDecode(utf8.decode(response.bodyBytes)) as List? ?? const [];
    return list
        .map((e) => SavedConsultationRecord.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<SavedConsultationRecord> saveHistory(
      SavedConsultationRecord record) async {
    final response = await _http
        .post(
          _uri('/history'),
          headers: const {'Content-Type': 'application/json'},
          body: jsonEncode(record.toJson()),
        )
        .timeout(const Duration(seconds: 6));
    if (response.statusCode != 200) {
      throw ApiException(
        _extractError(
            utf8.decode(response.bodyBytes), 'Unable to save consultation'),
        statusCode: response.statusCode,
      );
    }
    return SavedConsultationRecord.fromJson(
      jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>,
    );
  }

  Future<void> deleteHistory(String id) async {
    final response = await _http
        .delete(_uri('/history/$id'))
        .timeout(const Duration(seconds: 6));
    if (response.statusCode != 200) {
      throw ApiException(
        _extractError(
            utf8.decode(response.bodyBytes), 'Unable to delete consultation'),
        statusCode: response.statusCode,
      );
    }
  }

  Future<Map<String, dynamic>> fetchMetrics() async {
    final response = await _http
        .get(_uri('/metrics?compact=true'))
        .timeout(const Duration(seconds: 6));
    if (response.statusCode != 200) {
      throw ApiException(
        _extractError(
            utf8.decode(response.bodyBytes), 'Unable to load model metrics'),
        statusCode: response.statusCode,
      );
    }
    return jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>;
  }

  Future<ParseSymptomsResponse> parseSymptoms(
    String text, {
    String? apiKey,
    String provider = 'auto',
  }) async {
    final response = await _http
        .post(
          _uri('/parse-symptoms'),
          headers: const {'Content-Type': 'application/json'},
          body: jsonEncode({
            'text': text,
            'provider': provider,
            if (apiKey != null && apiKey.trim().isNotEmpty)
              'api_key': apiKey.trim(),
          }),
        )
        .timeout(const Duration(seconds: 15));
    if (response.statusCode != 200) {
      throw ApiException(
        _extractError(
            utf8.decode(response.bodyBytes), 'Unable to parse symptoms'),
        statusCode: response.statusCode,
      );
    }
    return ParseSymptomsResponse.fromJson(
      jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>,
    );
  }

  Future<TranscribeResponse> transcribeAudio(
    Uint8List audioBytes, {
    String filename = 'voice_intake.webm',
    String engine = 'auto',
    String? apiKey,
  }) async {
    final request = http.MultipartRequest('POST', _uri('/transcribe'))
      ..fields['engine'] = engine
      ..files.add(
        http.MultipartFile.fromBytes(
          'file',
          audioBytes,
          filename: filename,
        ),
      );
    if (apiKey != null && apiKey.trim().isNotEmpty) {
      request.fields['api_key'] = apiKey.trim();
    }

    final streamed = await _http
        .send(request)
        .timeout(const Duration(seconds: 45));
    final response = await http.Response.fromStream(streamed);
    if (response.statusCode != 200) {
      throw ApiException(
        _extractError(
          utf8.decode(response.bodyBytes),
          'Audio transcription failed',
        ),
        statusCode: response.statusCode,
      );
    }
    return TranscribeResponse.fromJson(
      jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>,
    );
  }

  static String _extractError(String body, String fallback) {
    try {
      final parsed = jsonDecode(body);
      if (parsed is Map<String, dynamic> && parsed['detail'] != null) {
        final detail = parsed['detail'];
        if (detail is String) return detail;
        if (detail is Map && detail['message'] is String) {
          return detail['message'] as String;
        }
      }
    } catch (_) {
      // Fall back to default message when response body is non-JSON.
    }
    return fallback;
  }
}
