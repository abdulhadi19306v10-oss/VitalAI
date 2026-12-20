export interface RecordedAudioClip {
  blob: Blob;
  filename: string;
  mimeType: string;
}

interface SpeechRecognitionResultAltLike {
  transcript: string;
}

interface SpeechRecognitionResultLike {
  isFinal: boolean;
  0: SpeechRecognitionResultAltLike;
}

interface SpeechRecognitionEventLike {
  results: ArrayLike<SpeechRecognitionResultLike>;
}

interface SpeechRecognitionErrorEventLike {
  error?: string;
}

interface SpeechRecognitionLike {
  continuous: boolean;
  interimResults: boolean;
  lang: string;
  onresult: ((event: SpeechRecognitionEventLike) => void) | null;
  onerror: ((event: SpeechRecognitionErrorEventLike) => void) | null;
  onend: (() => void) | null;
  start(): void;
  stop(): void;
  abort(): void;
}

type SpeechRecognitionCtor = new () => SpeechRecognitionLike;

function getSpeechRecognitionCtor(): SpeechRecognitionCtor | null {
  if (typeof window === 'undefined') return null;
  const win = window as unknown as {
    SpeechRecognition?: SpeechRecognitionCtor;
    webkitSpeechRecognition?: SpeechRecognitionCtor;
  };
  return win.SpeechRecognition ?? win.webkitSpeechRecognition ?? null;
}

function chooseMimeType(): { mimeType: string; ext: string } {
  if (typeof MediaRecorder === 'undefined') {
    return { mimeType: 'audio/webm', ext: 'webm' };
  }
  const candidates = [
    { mimeType: 'audio/webm;codecs=opus', ext: 'webm' },
    { mimeType: 'audio/webm', ext: 'webm' },
    { mimeType: 'audio/mp4', ext: 'm4a' },
    { mimeType: 'audio/ogg;codecs=opus', ext: 'ogg' },
    { mimeType: 'audio/ogg', ext: 'ogg' },
  ];
  for (const c of candidates) {
    if (MediaRecorder.isTypeSupported(c.mimeType)) {
      return c;
    }
  }
  return { mimeType: 'audio/webm', ext: 'webm' };
}

/**
 * Native browser voice controller supporting:
 * 1. Live Web Speech API (`SpeechRecognition` / `webkitSpeechRecognition`)
 * 2. Offline-capable `MediaRecorder` capture uploaded to FastAPI `/transcribe`
 */
export class VoiceDictationController {
  private recognition: SpeechRecognitionLike | null = null;
  private finalTranscript = '';
  private latestTranscript = '';
  private liveActive = false;

  private recorder: MediaRecorder | null = null;
  private stream: MediaStream | null = null;
  private chunks: Blob[] = [];
  private activeMime = 'audio/webm';
  private activeExt = 'webm';
  private recordingActive = false;

  get supportsLiveSpeech(): boolean {
    return getSpeechRecognitionCtor() !== null;
  }

  get supportsAudioRecording(): boolean {
    return (
      typeof navigator !== 'undefined' &&
      typeof navigator.mediaDevices?.getUserMedia === 'function' &&
      typeof MediaRecorder !== 'undefined'
    );
  }

  get isListening(): boolean {
    return this.liveActive || this.recordingActive;
  }

  async startLiveSpeech(callbacks: {
    onTranscript: (liveText: string) => void;
    onCompleted: (finalText: string) => void;
    onError: (error: string) => void;
  }): Promise<void> {
    const Ctor = getSpeechRecognitionCtor();
    if (!Ctor) {
      callbacks.onError(
        'Live voice is not supported in this browser. Switch to Offline Voice mode.',
      );
      return;
    }

    this.stopLiveSpeech(true);
    this.finalTranscript = '';
    this.latestTranscript = '';

    const rec = new Ctor();
    rec.continuous = true;
    rec.interimResults = true;
    rec.lang = 'en-US';

    rec.onresult = (event) => {
      const finals: string[] = [];
      const interims: string[] = [];
      for (let i = 0; i < event.results.length; i++) {
        const item = event.results[i];
        const text = item[0]?.transcript?.trim() ?? '';
        if (!text) continue;
        if (item.isFinal) {
          finals.push(text);
        } else {
          interims.push(text);
        }
      }
      this.finalTranscript = finals.join(' ');
      const combined = [this.finalTranscript, interims.join(' ')]
        .filter(Boolean)
        .join(' ')
        .trim();
      this.latestTranscript = combined;
      callbacks.onTranscript(combined);
    };

    rec.onerror = (event) => {
      const code = event.error ?? 'speech_error';
      this.liveActive = false;
      if (code === 'not-allowed' || code === 'service-not-allowed') {
        callbacks.onError(
          'Microphone permission denied. Allow microphone access in browser settings.',
        );
      } else if (code === 'network') {
        callbacks.onError('Live voice needs internet — switch to Offline Voice mode.');
      } else if (code !== 'aborted' && code !== 'no-speech') {
        callbacks.onError(`Voice capture error (${code}). Try Offline Voice mode.`);
      }
    };

    rec.onend = () => {
      const wasActive = this.liveActive;
      this.liveActive = false;
      if (wasActive) {
        callbacks.onCompleted(this.latestTranscript || this.finalTranscript);
      }
    };

    this.recognition = rec;
    this.liveActive = true;
    try {
      rec.start();
    } catch {
      this.liveActive = false;
      callbacks.onError('Could not start live voice recognition. Try Offline Voice mode.');
    }
  }

  stopLiveSpeech(abort = false): void {
    const rec = this.recognition;
    if (!rec) return;
    if (abort) {
      this.liveActive = false;
      try {
        rec.abort();
      } catch {
        // Ignore abort errors
      }
    } else {
      try {
        rec.stop();
      } catch {
        this.liveActive = false;
      }
    }
    if (abort) {
      this.recognition = null;
    }
  }

  async startAudioRecording(onError: (error: string) => void): Promise<boolean> {
    if (!this.supportsAudioRecording) {
      onError('Microphone recording is not supported in this browser.');
      return false;
    }

    try {
      const stream = await navigator.mediaDevices.getUserMedia({ audio: true });
      const chosen = chooseMimeType();
      this.stream = stream;
      this.activeMime = chosen.mimeType;
      this.activeExt = chosen.ext;
      this.chunks = [];

      const recorder = new MediaRecorder(stream, {
        mimeType: MediaRecorder.isTypeSupported(chosen.mimeType)
          ? chosen.mimeType
          : undefined,
      });

      recorder.ondataavailable = (ev) => {
        if (ev.data && ev.data.size > 0) {
          this.chunks.push(ev.data);
        }
      };

      this.recorder = recorder;
      this.recordingActive = true;
      recorder.start(250);
      return true;
    } catch (err) {
      this.cleanupStream();
      const message =
        err instanceof DOMException && err.name === 'NotAllowedError'
          ? 'Microphone permission denied. Allow microphone access in browser settings.'
          : 'Unable to access microphone. Check that a mic is connected.';
      onError(message);
      return false;
    }
  }

  async stopAudioRecording(): Promise<RecordedAudioClip | null> {
    const recorder = this.recorder;
    if (!recorder || !this.recordingActive) {
      this.cleanupStream();
      return null;
    }

    this.recordingActive = false;
    return await new Promise<RecordedAudioClip | null>((resolve) => {
      recorder.onstop = () => {
        const mimeType = recorder.mimeType || this.activeMime;
        const blob = new Blob(this.chunks, { type: mimeType });
        this.chunks = [];
        this.recorder = null;
        this.cleanupStream();
        if (blob.size === 0) {
          resolve(null);
          return;
        }
        resolve({
          blob,
          filename: `recording.${this.activeExt}`,
          mimeType,
        });
      };
      try {
        recorder.stop();
      } catch {
        this.cleanupStream();
        resolve(null);
      }
    });
  }

  private cleanupStream(): void {
    if (this.stream) {
      for (const track of this.stream.getTracks()) {
        track.stop();
      }
      this.stream = null;
    }
  }

  dispose(): void {
    this.stopLiveSpeech(true);
    if (this.recorder && this.recordingActive) {
      this.recordingActive = false;
      try {
        this.recorder.stop();
      } catch {
        // Ignore
      }
    }
    this.cleanupStream();
  }
}
