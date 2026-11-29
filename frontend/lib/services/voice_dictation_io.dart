import 'dart:io';

import 'package:flutter/services.dart';

class RecordedAudioClip {
  final Uint8List bytes;
  final String filename;
  final String mimeType;

  const RecordedAudioClip({
    required this.bytes,
    required this.filename,
    required this.mimeType,
  });
}

/// Native mobile/desktop voice dictation controller.
/// Uses Android's built-in MediaRecorder over a MethodChannel for offline/cloud
/// transcription via POST /transcribe (zero third-party native plugin risks).
class VoiceDictationController {
  static const MethodChannel _channel =
      MethodChannel('vital_ai/audio_recorder');

  bool _listening = false;

  bool get supportsLiveSpeech => false;
  bool get supportsAudioRecording => Platform.isAndroid;
  bool get isListening => _listening;

  Future<void> startLiveSpeech({
    required void Function(String liveText) onTranscript,
    required void Function(String finalText) onCompleted,
    required void Function(String error) onError,
  }) async {
    onError(
      'Live browser speech is available on Chrome/Edge Web. Use Record Voice on Android.',
    );
  }

  Future<void> stopLiveSpeech() async {}

  Future<void> startAudioRecording({
    required void Function(String error) onError,
  }) async {
    if (!supportsAudioRecording) {
      onError(
        'Direct microphone recording is available on Android and Chrome/Edge Web.',
      );
      return;
    }
    try {
      final started = await _channel.invokeMethod<bool>('startRecording');
      if (started == true) {
        _listening = true;
      } else {
        _listening = false;
        onError('Could not start microphone recording.');
      }
    } on PlatformException catch (e) {
      _listening = false;
      onError(e.message ?? 'Microphone recording error (${e.code}).');
    } catch (e) {
      _listening = false;
      onError('Microphone recording failed: $e');
    }
  }

  Future<RecordedAudioClip?> stopAudioRecording() async {
    _listening = false;
    if (!supportsAudioRecording) return null;
    try {
      final raw = await _channel.invokeMethod<Map<Object?, Object?>>(
        'stopRecording',
      );
      if (raw == null) return null;
      final bytes = raw['bytes'];
      if (bytes is! Uint8List || bytes.isEmpty) return null;
      return RecordedAudioClip(
        bytes: bytes,
        filename: (raw['filename'] as String?) ?? 'recording.m4a',
        mimeType: (raw['mimeType'] as String?) ?? 'audio/mp4',
      );
    } catch (_) {
      return null;
    }
  }

  void dispose() {
    if (_listening && supportsAudioRecording) {
      _listening = false;
      _channel.invokeMethod<void>('cancelRecording').catchError((_) {});
    }
  }
}
