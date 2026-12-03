import 'package:flutter_test/flutter_test.dart';
import 'package:teleprompter/src/voice_tracker.dart';

void main() {
  const script = 'The quick brown fox jumps over the lazy dog. '
      'Then the fox runs into the forest and hides.';

  test('tokenizes and normalizes punctuation/case', () {
    expect(VoiceTracker.tokenize('Hello, World! It\'s me.'),
        ['hello', 'world', "it's", 'me']);
  });

  test('advances as words are spoken', () {
    final t = VoiceTracker(script);
    expect(t.update('the quick brown'), 3);
    expect(t.update('the quick brown fox jumps'), 5);
  });

  test('never moves backward', () {
    final t = VoiceTracker(script);
    t.update('the quick brown fox jumps over the lazy dog');
    final p = t.position;
    t.update('the quick');
    expect(t.position, p);
  });

  test('tolerates misrecognized words', () {
    final t = VoiceTracker(script);
    t.update('the quick brown fox');
    expect(t.update('fox jumps over the hazy'), 8);
  });

  test('ignores unrelated speech', () {
    final t = VoiceTracker(script);
    expect(t.update('completely unrelated words here'), 0);
  });

  test('does not jump beyond the look-ahead window', () {
    final t = VoiceTracker(script, lookAhead: 5);
    expect(t.update('hides'), 0);
  });

  test('charOffset points at the next word in the original text', () {
    const text = 'Hello,\n\nworld!  Again';
    final t = VoiceTracker(text);
    expect(t.charOffset, 0);
    t.update('hello world');
    expect(text.substring(t.charOffset), 'Again');
    t.update('hello world again');
    expect(t.charOffset, text.length);
  });

  test('progress and reset', () {
    final t = VoiceTracker('one two three four');
    t.update('one two');
    expect(t.progress, 0.5);
    t.reset();
    expect(t.position, 0);
  });
}
