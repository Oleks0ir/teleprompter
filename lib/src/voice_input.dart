import 'package:speech_to_text/speech_to_text.dart';

/// Thin wrapper over speech_to_text so the UI can be tested without it.
abstract class VoiceInput {
  Future<bool> start(void Function(String transcript) onWords);
  Future<void> stop();
}

class DeviceVoiceInput implements VoiceInput {
  final _stt = SpeechToText();
  bool _ready = false;
  bool _active = false;
  void Function(String)? _onWords;

  @override
  Future<bool> start(void Function(String transcript) onWords) async {
    _onWords = onWords;
    try {
      _ready = _ready ||
          await _stt.initialize(onStatus: (s) {
            // Recognizer stops after pauses; restart while active.
            if (_active && (s == 'done' || s == 'notListening')) _listen();
          });
    } catch (_) {
      _ready = false;
    }
    if (!_ready) return false;
    _active = true;
    await _listen();
    return true;
  }

  Future<void> _listen() async {
    if (_stt.isListening) return;
    await _stt.listen(
      onResult: (r) => _onWords?.call(r.recognizedWords),
      listenOptions: SpeechListenOptions(
        partialResults: true,
        listenMode: ListenMode.dictation,
        pauseFor: const Duration(seconds: 30),
      ),
    );
  }

  @override
  Future<void> stop() async {
    _active = false;
    if (_ready) await _stt.stop();
  }
}
