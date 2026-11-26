import 'dart:async';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';
import 'dart:typed_data';

import 'package:web/web.dart' as web;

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

/// Hybrid Web voice controller supporting:
///  1. Live Browser Web Speech API (`SpeechRecognition` / `webkitSpeechRecognition`)
///  2. Raw microphone recording via `MediaRecorder` for offline `faster-whisper` `/transcribe`
class VoiceDictationController {
  JSObject? _recognition;
  String _finalTranscript = '';
  String _latestTranscript = '';
  bool _liveActive = false;

  web.MediaRecorder? _recorder;
  web.MediaStream? _stream;
  final List<web.Blob> _chunks = [];
  Completer<RecordedAudioClip?>? _recordCompleter;
  bool _recordingActive = false;
  String _activeMime = 'audio/webm';

  bool get supportsLiveSpeech =>
      globalContext.has('SpeechRecognition') ||
      globalContext.has('webkitSpeechRecognition');

  bool get supportsAudioRecording => true;

  bool get isListening => _liveActive || _recordingActive;

  Future<void> startLiveSpeech({
    required void Function(String liveText) onTranscript,
    required void Function(String finalText) onCompleted,
    required void Function(String error) onError,
  }) async {
    if (!supportsLiveSpeech) {
      onError(
        'Live voice is not supported in this browser. Switch to Offline Voice mode.',
      );
      return;
    }

    await stopLiveSpeech();
    _finalTranscript = '';
    _latestTranscript = '';

    final ctor = globalContext.has('SpeechRecognition')
        ? globalContext.getProperty<JSFunction>('SpeechRecognition'.toJS)
        : globalContext.getProperty<JSFunction>('webkitSpeechRecognition'.toJS);
    final rec = ctor.callAsConstructor<JSObject>();
    rec.setProperty('continuous'.toJS, true.toJS);
    rec.setProperty('interimResults'.toJS, true.toJS);
    rec.setProperty('lang'.toJS, 'en-US'.toJS);

    rec.setProperty(
      'onresult'.toJS,
      ((JSObject event) {
        final results = event.getProperty<JSObject>('results'.toJS);
        final length =
            results.getProperty<JSNumber>('length'.toJS).toDartInt;
        final finals = StringBuffer();
        final interims = StringBuffer();
        for (var i = 0; i < length; i++) {
          final item = results.getProperty<JSObject>(i.toJS);
          final isFinal =
              item.getProperty<JSBoolean>('isFinal'.toJS).toDart;
          final alt0 = item.getProperty<JSObject>(0.toJS);
          final text =
              alt0.getProperty<JSString>('transcript'.toJS).toDart.trim();
          if (text.isEmpty) continue;
          if (isFinal) {
            if (finals.isNotEmpty) finals.write(' ');
            finals.write(text);
          } else {
            if (interims.isNotEmpty) interims.write(' ');
            interims.write(text);
          }
        }
        _finalTranscript = finals.toString();
        final combined = [
          if (_finalTranscript.isNotEmpty) _finalTranscript,
          if (interims.isNotEmpty) interims.toString(),
        ].join(' ').trim();
        _latestTranscript = combined;
        onTranscript(combined);
      }).toJS,
    );

    rec.setProperty(
      'onerror'.toJS,
      ((JSObject event) {
        final errCode = event.has('error')
            ? event.getProperty<JSString>('error'.toJS).toDart
            : 'speech_error';
        _liveActive = false;
        if (errCode == 'not-allowed' || errCode == 'service-not-allowed') {
          onError('Microphone permission denied. Allow microphone access in browser settings.');
        } else if (errCode == 'network') {
          onError('Live voice needs internet — switch to Offline Voice mode.');
        } else if (errCode != 'aborted' && errCode != 'no-speech') {
          onError('Voice capture error ($errCode). Try Offline Voice mode.');
        }
      }).toJS,
    );

    rec.setProperty(
      'onend'.toJS,
      (() {
        final wasActive = _liveActive;
        _liveActive = false;
        final text = _latestTranscript.trim().isNotEmpty
            ? _latestTranscript.trim()
            : _finalTranscript.trim();
        if (wasActive || text.isNotEmpty) {
          onCompleted(text);
        }
      }).toJS,
    );

    _recognition = rec;
    _liveActive = true;
    rec.callMethod<JSAny?>('start'.toJS);
  }

  Future<void> stopLiveSpeech() async {
    final rec = _recognition;
    if (rec != null && _liveActive) {
      rec.callMethod<JSAny?>('stop'.toJS);
    }
    _recognition = null;
  }

  Future<void> startAudioRecording({
    required void Function(String error) onError,
  }) async {
    try {
      await stopAudioRecording();
      _chunks.clear();
      final stream = await web.window.navigator.mediaDevices
          .getUserMedia(web.MediaStreamConstraints(audio: true.toJS))
          .toDart;
      _stream = stream;

      _activeMime = web.MediaRecorder.isTypeSupported('audio/webm;codecs=opus')
          ? 'audio/webm;codecs=opus'
          : (web.MediaRecorder.isTypeSupported('audio/webm')
              ? 'audio/webm'
              : 'audio/ogg');

      final recorder = web.MediaRecorder(
        stream,
        web.MediaRecorderOptions(mimeType: _activeMime),
      );
      _recorder = recorder;
      _recordCompleter = Completer<RecordedAudioClip?>();

      recorder.ondataavailable = ((web.BlobEvent event) {
        if (event.data.size > 0) {
          _chunks.add(event.data);
        }
      }).toJS;

      recorder.onstop = ((web.Event _) {
        _finalizeRecording();
      }).toJS;

      recorder.start(250);
      _recordingActive = true;
    } catch (err) {
      _stopTracks();
      _recordingActive = false;
      onError('Could not access microphone: $err');
    }
  }

  Future<void> _finalizeRecording() async {
    _stopTracks();
    _recordingActive = false;
    final completer = _recordCompleter;
    _recordCompleter = null;
    if (completer == null || completer.isCompleted) return;
    if (_chunks.isEmpty) {
      completer.complete(null);
      return;
    }
    try {
      final merged = web.Blob(
        _chunks.toJS,
        web.BlobPropertyBag(type: _activeMime),
      );
      final buf = (await merged.arrayBuffer().toDart).toDart;
      final ext = _activeMime.contains('ogg') ? 'ogg' : 'webm';
      completer.complete(
        RecordedAudioClip(
          bytes: Uint8List.view(buf),
          filename: 'voice_intake.$ext',
          mimeType: _activeMime.split(';').first,
        ),
      );
    } catch (err) {
      completer.completeError(err);
    }
  }

  Future<RecordedAudioClip?> stopAudioRecording() async {
    final rec = _recorder;
    final completer = _recordCompleter;
    if (rec == null || !_recordingActive) {
      _stopTracks();
      return null;
    }
    rec.stop();
    _recorder = null;
    if (completer != null) {
      return completer.future.timeout(
        const Duration(seconds: 6),
        onTimeout: () => null,
      );
    }
    return null;
  }

  void _stopTracks() {
    final stream = _stream;
    if (stream != null) {
      final tracks = stream.getTracks().toDart;
      for (final track in tracks) {
        track.stop();
      }
      _stream = null;
    }
  }

  void dispose() {
    stopLiveSpeech();
    _stopTracks();
  }
}
