import 'dart:async';

import 'package:speech_to_text/speech_to_text.dart';

/// Thin wrapper over speech_to_text so the UI can be tested without it.
abstract class VoiceInput {
  Future<bool> start(void Function(String transcript) onWords);
  Future<void> stop();
}

/// Continuous recognition on top of speech_to_text, which is built for
/// one-shot dictation: once a session delivers a final result it ignores
/// everything after it, and on Windows the session never ends by itself.
/// So every final result, 'done' status or error restarts the session.
class DeviceVoiceInput implements VoiceInput {
  DeviceVoiceInput([SpeechToText? stt]) : _stt = stt ?? SpeechToText();

  final SpeechToText _stt;
  bool _ready = false;
  bool _active = false;
  bool _restarting = false;
  void Function(String)? _onWords;

  @override
  Future<bool> start(void Function(String transcript) onWords) async {
    _onWords = onWords;
    try {
      _ready = _ready ||
          await _stt.initialize(
            onStatus: (s) {
              if (s == SpeechToText.doneStatus ||
                  s == SpeechToText.notListeningStatus) {
                _restart();
              }
            },
            onError: (_) => _restart(),
          );
    } catch (_) {
      _ready = false;
    }
    if (!_ready) return false;
    _active = true;
    await _listen();
    return true;
  }

  Future<void> _listen() async {
    if (!_active || _stt.isListening) return;
    await _stt.listen(
      onResult: (r) {
        if (!_active) return;
        _onWords?.call(r.recognizedWords);
        if (r.finalResult) _restart();
      },
      listenOptions: SpeechListenOptions(
        partialResults: true,
        listenMode: ListenMode.dictation,
        cancelOnError: false,
        pauseFor: const Duration(seconds: 30),
      ),
    );
  }

  /// Starts a new session (at most one restart in flight).
  void _restart() {
    if (!_active || _restarting) return;
    _restarting = true;
    scheduleMicrotask(() async {
      try {
        if (_stt.isListening) await _stt.stop();
        await _listen();
      } catch (_) {
        // Try again on the next status/error callback.
      } finally {
        _restarting = false;
      }
    });
  }

  @override
  Future<void> stop() async {
    _active = false;
    if (_ready) await _stt.stop();
  }
}
