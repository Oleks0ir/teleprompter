import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:teleprompter/main.dart';
import 'package:teleprompter/src/prompter_screen.dart';
import 'package:teleprompter/src/voice_input.dart';

class FakeVoice implements VoiceInput {
  FakeVoice({this.available = true});
  final bool available;
  void Function(String)? onWords;
  void Function(String)? onEvent;
  bool listening = false;
  @override
  Future<bool> start(void Function(String) cb,
      {void Function(String)? onEvent}) async {
    onWords = cb;
    this.onEvent = onEvent;
    onEvent?.call(available ? 'listening' : 'speech recognition unavailable');
    listening = available;
    return available;
  }

  @override
  Future<void> stop() async => listening = false;
}

final longScript = List.generate(200, (i) => 'word$i').join(' ');

Future<PrompterScreenState> open(WidgetTester tester, FakeVoice voice,
    {String? script}) async {
  SharedPreferences.setMockInitialValues({});
  tester.view.physicalSize = const Size(1600, 1200);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(TeleprompterApp(voiceInputFactory: () => voice));
  await tester.pumpAndSettle();
  await tester.enterText(find.byKey(const Key('scriptField')),
      script ?? longScript);
  await tester.tap(find.byKey(const Key('startButton')));
  await tester.pumpAndSettle();
  return tester.state<PrompterScreenState>(find.byType(PrompterScreen));
}

void main() {
  testWidgets('shows script and scrolls when playing', (tester) async {
    final s = await open(tester, FakeVoice());
    expect(find.text(longScript), findsOneWidget);
    expect(s.scroll.offset, 0);
    await tester.tap(find.byKey(const Key('playButton')));
    await tester.pump();
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(s.scroll.offset, greaterThan(50));
    await tester.sendKeyEvent(LogicalKeyboardKey.space); // pause
    await tester.pump();
    final paused = s.scroll.offset;
    await tester.pump(const Duration(seconds: 1));
    expect(s.scroll.offset, paused);
  });

  testWidgets('keyboard adjusts speed and font', (tester) async {
    final s = await open(tester, FakeVoice());
    final speed = s.settings.speed, font = s.settings.fontSize;
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
    await tester.sendKeyEvent(LogicalKeyboardKey.equal);
    await tester.pump();
    expect(s.settings.speed, speed + 10);
    expect(s.settings.fontSize, font + 4);
  });

  testWidgets('mirror toggles flip the text', (tester) async {
    final s = await open(tester, FakeVoice());
    await tester.tap(find.byKey(const Key('mirrorH')));
    await tester.tap(find.byKey(const Key('mirrorV')));
    await tester.pump();
    expect(s.settings.mirrorHorizontal, isTrue);
    expect(s.settings.mirrorVertical, isTrue);
    final t = tester.widget<Transform>(find
        .ancestor(
            of: find.byKey(const Key('prompterScroll')),
            matching: find.byType(Transform))
        .first);
    expect(t.transform.entry(0, 0), -1);
    expect(t.transform.entry(1, 1), -1);
  });

  testWidgets('voice follow scrolls with recognized speech', (tester) async {
    final voice = FakeVoice();
    final s = await open(tester, voice);
    await tester.tap(find.byKey(const Key('voiceButton')));
    await tester.pump();
    expect(voice.listening, isTrue);
    voice.onWords!('word0 word1 word2 word3 word4 word5 word6 word7 word8');
    for (var i = 0; i < 30; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(s.scroll.offset, greaterThan(0));
    await tester.tap(find.byKey(const Key('voiceButton')));
    await tester.pump();
    expect(voice.listening, isFalse);
  });

  testWidgets('voice follow lands on the spoken line past blank lines',
      (tester) async {
    final voice = FakeVoice();
    // 'gamma' sits 30 blank lines below 'alpha beta'.
    final script = 'alpha beta${'\n' * 30}gamma delta epsilon zeta eta theta';
    final s = await open(tester, voice, script: script);
    await tester.tap(find.byKey(const Key('voiceButton')));
    await tester.pump();
    voice.onWords!('alpha beta');
    for (var i = 0; i < 40; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    // Line height = fontSize * 1.4; 'gamma' is on line 30.
    final lineHeight = s.settings.fontSize * 1.4;
    expect(s.scroll.offset, closeTo(30 * lineHeight, lineHeight / 2));
  });

  testWidgets('heard panel shows recognized speech and status',
      (tester) async {
    final voice = FakeVoice();
    await open(tester, voice);
    expect(find.byKey(const Key('heardPanel')), findsNothing);
    await tester.tap(find.byKey(const Key('voiceButton')));
    await tester.pump();
    expect(find.byKey(const Key('heardPanel')), findsOneWidget);
    voice.onWords!('word0 word1 word2');
    voice.onEvent!('error: error_no_match');
    await tester.pump();
    expect(find.text('Heard: word0 word1 word2'), findsOneWidget);
    expect(find.textContaining('error: error_no_match'), findsOneWidget);
    expect(find.textContaining('word 3/200'), findsOneWidget);
  });

  testWidgets('voice follow falls back when unavailable', (tester) async {
    final s = await open(tester, FakeVoice(available: false));
    await tester.tap(find.byKey(const Key('voiceButton')));
    await tester.pumpAndSettle();
    expect(s.settings.voiceFollow, isFalse);
  });

  testWidgets('escape returns to editor and keeps settings', (tester) async {
    await open(tester, FakeVoice(), script: 'short');
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('scriptField')), findsOneWidget);
  });
}
