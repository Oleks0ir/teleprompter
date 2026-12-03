/// Maps recognized speech onto a position in the script so scrolling can
/// follow the speaker. Pure Dart, no platform dependencies.
class VoiceTracker {
  VoiceTracker(String script, {this.lookAhead = 40, this.window = 4}) {
    for (final m in _word.allMatches(script)) {
      words.add(m[0]!.toLowerCase());
      _starts.add(m.start);
    }
    _length = script.length;
  }

  static final _word = RegExp(r"[\p{L}\p{N}']+", unicode: true);

  /// Normalized script words.
  final List<String> words = [];
  final List<int> _starts = [];
  late final int _length;

  /// Character offset in the original script of the next word to be spoken.
  int get charOffset =>
      _position < _starts.length ? _starts[_position] : _length;

  /// How many words ahead of the current position to search.
  final int lookAhead;

  /// How many trailing spoken words are matched as a phrase.
  final int window;

  int _position = 0;

  /// Index of the next word the speaker is expected to say.
  int get position => _position;

  /// Fraction of the script already spoken, 0.0–1.0.
  double get progress => words.isEmpty ? 0 : _position / words.length;

  void reset([int position = 0]) =>
      _position = position.clamp(0, words.length);

  static List<String> tokenize(String text) =>
      _word.allMatches(text).map((m) => m[0]!.toLowerCase()).toList();

  /// Feeds a (possibly partial) recognition transcript. Returns the new
  /// position. The tracker only moves forward and only within [lookAhead].
  int update(String transcript) {
    final spoken = tokenize(transcript);
    if (spoken.isEmpty || words.isEmpty) return _position;
    final tail = spoken.sublist(
        spoken.length > window ? spoken.length - window : 0);

    final end = (_position + lookAhead).clamp(0, words.length);
    var bestScore = 0;
    var bestEnd = -1;
    // Candidate: the tail's last word aligns with script index i.
    for (var i = _position; i < end; i++) {
      var score = 0;
      for (var k = 0; k < tail.length; k++) {
        final si = i - (tail.length - 1 - k);
        if (si >= 0 && words[si] == tail[k]) score++;
      }
      // Prefer the nearest match on ties (strict >).
      if (score > bestScore) {
        bestScore = score;
        bestEnd = i;
      }
    }
    // Require a strict majority of the phrase to match.
    final needed = tail.length ~/ 2 + 1; // strict majority
    if (bestEnd >= 0 && bestScore >= needed) {
      _position = bestEnd + 1;
    }
    return _position;
  }
}
