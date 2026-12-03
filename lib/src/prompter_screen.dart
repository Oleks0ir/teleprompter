import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';

import 'settings.dart';
import 'voice_input.dart';
import 'voice_tracker.dart';

class PrompterScreen extends StatefulWidget {
  const PrompterScreen({
    super.key,
    required this.script,
    required this.settings,
    required this.voiceInput,
  });

  final String script;
  final PrompterSettings settings;
  final VoiceInput voiceInput;

  @override
  State<PrompterScreen> createState() => PrompterScreenState();
}

class PrompterScreenState extends State<PrompterScreen>
    with SingleTickerProviderStateMixin {
  final scroll = ScrollController();
  final _focus = FocusNode();
  late PrompterSettings settings = widget.settings;
  late final Ticker _ticker = createTicker(_onTick);
  late final VoiceTracker _tracker = VoiceTracker(widget.script);
  Duration _last = Duration.zero;
  bool playing = false;
  bool _controlsVisible = true;
  String? _voiceError;
  String _heard = '';
  String _voiceStatus = '';

  @override
  void initState() {
    super.initState();
    if (settings.voiceFollow) _startVoice();
    _updateTicker();
  }

  /// Run the frame ticker only while something is moving.
  void _updateTicker() {
    final want = playing || settings.voiceFollow;
    if (want && !_ticker.isActive) {
      _last = Duration.zero;
      _ticker.start();
    } else if (!want && _ticker.isActive) {
      _ticker.stop();
    }
  }

  @override
  void setState(VoidCallback fn) {
    super.setState(fn);
    _updateTicker();
  }

  @override
  void dispose() {
    _ticker.dispose();
    _painter?.dispose();
    widget.voiceInput.stop();
    scroll.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _onTick(Duration elapsed) {
    final dt = (elapsed - _last).inMicroseconds / 1e6;
    _last = elapsed;
    if (!scroll.hasClients) return;
    final pos = scroll.position;
    if (settings.voiceFollow) {
      // Ease towards the line holding the next word to be spoken.
      final target = _lineOffset(_tracker.charOffset)
          .clamp(0.0, pos.maxScrollExtent);
      final diff = target - pos.pixels;
      if (diff.abs() > 0.5) {
        scroll.jumpTo((pos.pixels + diff * (dt * 4).clamp(0, 1))
            .clamp(0, pos.maxScrollExtent));
      }
    } else if (playing) {
      final next = pos.pixels + settings.speed * dt;
      if (next >= pos.maxScrollExtent) {
        scroll.jumpTo(pos.maxScrollExtent);
        setState(() => playing = false);
      } else {
        scroll.jumpTo(next);
      }
    }
  }

  static const _sidePadding = 48.0;
  TextPainter? _painter;
  (double, double, TextScaler)? _painterKey;

  /// Scroll offset that puts the line containing [offset] on the reading line.
  /// The top padding equals the reading-line position, so this is just the
  /// caret's y within the laid-out text.
  double _lineOffset(int offset) {
    final width = context.size!.width - 2 * _sidePadding;
    final scaler = MediaQuery.textScalerOf(context);
    final key = (width, settings.fontSize, scaler);
    if (_painterKey != key) {
      _painter?.dispose();
      _painter = TextPainter(
        text: TextSpan(text: widget.script, style: _textStyle),
        textDirection: Directionality.of(context),
        textScaler: scaler,
      )..layout(maxWidth: width);
      _painterKey = key;
    }
    return _painter!
        .getOffsetForCaret(TextPosition(offset: offset), Rect.zero)
        .dy;
  }

  TextStyle get _textStyle => TextStyle(
        color: Colors.white,
        fontSize: settings.fontSize,
        height: 1.4,
      );

  Future<void> _startVoice() async {
    final ok = await widget.voiceInput.start(
      (t) {
        _tracker.update(t);
        if (mounted) setState(() => _heard = t);
      },
      onEvent: (e) {
        if (mounted) setState(() => _voiceStatus = e);
      },
    );
    if (!ok && mounted) {
      setState(() {
        _voiceError = 'Speech recognition unavailable';
        settings = settings.copyWith(voiceFollow: false);
      });
    }
  }

  void _toggleVoice() {
    setState(() {
      _voiceError = null;
      settings = settings.copyWith(voiceFollow: !settings.voiceFollow);
    });
    if (settings.voiceFollow) {
      playing = false;
      _syncTrackerToScroll();
      _startVoice();
    } else {
      widget.voiceInput.stop();
    }
  }

  /// Start listening from the first word on (or after) the reading line.
  void _syncTrackerToScroll() {
    if (!scroll.hasClients) return;
    _lineOffset(0); // ensure layout
    final caret = _painter!.getPositionForOffset(Offset(0, scroll.offset + 1));
    var i = 0;
    _tracker.reset();
    while (i < _tracker.words.length) {
      _tracker.reset(i);
      if (_tracker.charOffset >= caret.offset) break;
      i++;
    }
  }

  void togglePlay() => setState(() => playing = !playing);
  void _speed(double d) =>
      setState(() => settings = settings.copyWith(speed: settings.speed + d));
  void _font(double d) => setState(
      () => settings = settings.copyWith(fontSize: settings.fontSize + d));
  void _restart() {
    scroll.jumpTo(0);
    _tracker.reset();
  }

  void _exit() => Navigator.of(context).pop(settings);

  KeyEventResult _onKey(FocusNode _, KeyEvent e) {
    if (e is! KeyDownEvent && e is! KeyRepeatEvent) {
      return KeyEventResult.ignored;
    }
    final k = e.logicalKey;
    if (k == LogicalKeyboardKey.space) {
      togglePlay();
    } else if (k == LogicalKeyboardKey.arrowUp) {
      _speed(10);
    } else if (k == LogicalKeyboardKey.arrowDown) {
      _speed(-10);
    } else if (k == LogicalKeyboardKey.equal || k == LogicalKeyboardKey.add) {
      _font(4);
    } else if (k == LogicalKeyboardKey.minus) {
      _font(-4);
    } else if (k == LogicalKeyboardKey.keyM) {
      setState(() => settings =
          settings.copyWith(mirrorHorizontal: !settings.mirrorHorizontal));
    } else if (k == LogicalKeyboardKey.keyV) {
      _toggleVoice();
    } else if (k == LogicalKeyboardKey.home) {
      _restart();
    } else if (k == LogicalKeyboardKey.escape) {
      _exit();
    } else {
      return KeyEventResult.ignored;
    }
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) {
    final h = MediaQuery.sizeOf(context).height;
    return Scaffold(
      backgroundColor: Colors.black,
      body: Focus(
        focusNode: _focus,
        autofocus: true,
        onKeyEvent: _onKey,
        child: Stack(children: [
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => setState(() => _controlsVisible = !_controlsVisible),
            child: Transform(
              alignment: Alignment.center,
              transform: Matrix4.diagonal3Values(
                  settings.mirrorHorizontal ? -1 : 1,
                  settings.mirrorVertical ? -1 : 1,
                  1),
              child: SingleChildScrollView(
                key: const Key('prompterScroll'),
                controller: scroll,
                padding: EdgeInsets.fromLTRB(
                    _sidePadding, h * 0.4, _sidePadding, h * 0.6),
                child: Text(
                  widget.script,
                  key: const Key('prompterText'),
                  style: _textStyle,
                ),
              ),
            ),
          ),
          // Reading-line marker.
          Positioned(
            top: h * 0.4,
            left: 0,
            child: Icon(Icons.arrow_right,
                size: 48, color: Colors.redAccent.withValues(alpha: 0.8)),
          ),
          Align(
            alignment: Alignment.bottomCenter,
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              if (settings.voiceFollow || _voiceError != null)
                _heardPanel(),
              if (_controlsVisible) _controls(context),
            ]),
          ),
        ]),
      ),
    );
  }

  Widget _controls(BuildContext context) => SafeArea(
        child: Card(
          color: Colors.black87,
          margin: const EdgeInsets.all(12),
          child: Padding(
            padding: const EdgeInsets.all(8),
            child: Wrap(
              alignment: WrapAlignment.center,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 8,
              children: [
                IconButton(
                    tooltip: 'Back (Esc)',
                    icon: const Icon(Icons.arrow_back),
                    onPressed: _exit),
                IconButton(
                    tooltip: 'Restart (Home)',
                    icon: const Icon(Icons.replay),
                    onPressed: _restart),
                IconButton.filled(
                  key: const Key('playButton'),
                  tooltip: 'Play/Pause (Space)',
                  icon: Icon(playing ? Icons.pause : Icons.play_arrow),
                  onPressed: settings.voiceFollow ? null : togglePlay,
                ),
                _slider('Speed', Icons.speed, settings.speed,
                    PrompterSettings.minSpeed, PrompterSettings.maxSpeed,
                    (v) => settings = settings.copyWith(speed: v)),
                _slider('Size', Icons.format_size, settings.fontSize,
                    PrompterSettings.minFont, PrompterSettings.maxFont,
                    (v) => settings = settings.copyWith(fontSize: v)),
                IconButton(
                  key: const Key('mirrorH'),
                  tooltip: 'Mirror horizontally (M)',
                  isSelected: settings.mirrorHorizontal,
                  icon: const Icon(Icons.flip),
                  onPressed: () => setState(() => settings = settings
                      .copyWith(mirrorHorizontal: !settings.mirrorHorizontal)),
                ),
                IconButton(
                  key: const Key('mirrorV'),
                  tooltip: 'Mirror vertically',
                  isSelected: settings.mirrorVertical,
                  icon: const RotatedBox(
                      quarterTurns: 1, child: Icon(Icons.flip)),
                  onPressed: () => setState(() => settings = settings
                      .copyWith(mirrorVertical: !settings.mirrorVertical)),
                ),
                IconButton(
                  key: const Key('voiceButton'),
                  tooltip: _voiceError ?? 'Voice follow (V)',
                  isSelected: settings.voiceFollow,
                  icon: Icon(settings.voiceFollow ? Icons.mic : Icons.mic_none,
                      color: _voiceError != null ? Colors.redAccent : null),
                  onPressed: _toggleVoice,
                ),
              ],
            ),
          ),
        ),
      );

  /// Shows what the recognizer hears, so you can see whether it's working.
  Widget _heardPanel() => SafeArea(
        bottom: !_controlsVisible,
        child: Container(
          key: const Key('heardPanel'),
          constraints: const BoxConstraints(maxWidth: 700),
          margin: const EdgeInsets.fromLTRB(12, 12, 12, 0),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: Colors.black87,
            border: Border.all(color: Colors.white24),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Heard: ${_heard.isEmpty ? '…' : _heard}',
                key: const Key('heardText'),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: Colors.white, fontSize: 16),
              ),
              Text(
                [
                  if (_voiceStatus.isNotEmpty) _voiceStatus,
                  'word ${_tracker.position}/${_tracker.words.length}',
                ].join(' · '),
                key: const Key('voiceStatus'),
                style: TextStyle(
                    color: _voiceStatus.startsWith('error') ||
                            _voiceError != null
                        ? Colors.redAccent
                        : Colors.white54,
                    fontSize: 12),
              ),
            ],
          ),
        ),
      );

  Widget _slider(String label, IconData icon, double value, double min,
          double max, void Function(double) set) =>
      Row(mainAxisSize: MainAxisSize.min, children: [
        Tooltip(message: label, child: Icon(icon, size: 20)),
        SizedBox(
          width: 140,
          child: Slider(
            value: value,
            min: min,
            max: max,
            onChanged: (v) => setState(() => set(v)),
          ),
        ),
      ]);
}
