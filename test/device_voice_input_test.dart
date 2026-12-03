import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:plugin_platform_interface/plugin_platform_interface.dart';
import 'package:speech_to_text_platform_interface/speech_to_text_platform_interface.dart';
import 'package:teleprompter/src/voice_input.dart';

/// Behaves like speech_to_text_windows: one long session that never reports
/// 'done', delivering a final result at the end of each spoken phrase.
class FakeWindowsSpeech extends SpeechToTextPlatform
    with MockPlatformInterfaceMixin {
  int listenCalls = 0;
  bool listening = false;

  @override
  Future<bool> hasPermission() async => true;
  @override
  Future<bool> initialize({debugLogging = false, options}) async => true;
  @override
  Future<bool> listen(
      {String? localeId,
      partialResults = true,
      onDevice = false,
      int listenMode = 0,
      sampleRate = 0,
      SpeechListenOptions? options}) async {
    listenCalls++;
    listening = true;
    onStatus?.call('listening');
    return true;
  }

  @override
  Future<void> stop() async {
    listening = false;
    onStatus?.call('notListening');
  }

  @override
  Future<void> cancel() => stop();
  @override
  Future<List<dynamic>> locales() async => [];

  void say(String words, {required bool isFinal}) =>
      onTextRecognition?.call(jsonEncode({
        'recognizedWords': words,
        'finalResult': isFinal,
        'alternates': [
          {'recognizedWords': words, 'confidence': 0.85}
        ],
        'resultType': isFinal ? 2 : 1,
      }));
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('keeps receiving words after a phrase is finalized', () async {
    final platform = FakeWindowsSpeech();
    SpeechToTextPlatform.instance = platform;
    final heard = <String>[];
    final input = DeviceVoiceInput();

    expect(await input.start(heard.add), isTrue);
    platform.say('the quick brown', isFinal: true);
    await pumpEventQueue();
    platform.say('fox jumps', isFinal: false);
    platform.say('fox jumps over', isFinal: true);
    await pumpEventQueue();
    platform.say('the lazy dog', isFinal: true);
    await pumpEventQueue();

    expect(heard, containsAllInOrder(
        ['the quick brown', 'fox jumps over', 'the lazy dog']));
    expect(platform.listening, isTrue);

    await input.stop();
    await pumpEventQueue();
    expect(platform.listening, isFalse);
    final calls = platform.listenCalls;
    await Future<void>.delayed(const Duration(milliseconds: 50));
    expect(platform.listenCalls, calls, reason: 'no restart after stop');
  });
}
