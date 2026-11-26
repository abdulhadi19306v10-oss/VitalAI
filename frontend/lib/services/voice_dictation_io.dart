import 'dart:typed_data';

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

/// Non-web stub for hybrid voice dictation.
class VoiceDictationController {
  bool get supportsLiveSpeech => false;
  bool get supportsAudioRecording => false;
  bool get isListening => false;

  Future<void> startLiveSpeech({
    required void Function(String liveText) onTranscript,
    required void Function(String finalText) onCompleted,
    required void Function(String error) onError,
  }) async {
    onError(
      'Live browser speech is available on Chrome/Edge Web. On desktop, type or paste the note below.',
    );
  }

  Future<void> stopLiveSpeech() async {}

  Future<void> startAudioRecording({
    required void Function(String error) onError,
  }) async {
    onError(
      'Direct microphone recording is currently enabled on Chrome/Edge Web.',
    );
  }

  Future<RecordedAudioClip?> stopAudioRecording() async => null;

  void dispose() {}
}
