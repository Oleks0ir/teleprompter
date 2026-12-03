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
      // Ease towards the spoken position.
      final target = _tracker.progress * pos.maxScrollExtent;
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

  Future<void> _startVoice() async {
    final ok = await widget.voiceInput.start((t) => _tracker.update(t));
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

  void _syncTrackerToScroll() {
    if (!scroll.hasClients || scroll.position.maxScrollExtent == 0) return;
    final f = scroll.offset / scroll.position.maxScrollExtent;
    _tracker.reset((f * _tracker.words.length).round());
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
                padding: EdgeInsets.fromLTRB(48, h * 0.4, 48, h * 0.6),
                child: Text(
                  widget.script,
                  key: const Key('prompterText'),
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: settings.fontSize,
                    height: 1.4,
                  ),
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
          if (_controlsVisible)
            Align(
                alignment: Alignment.bottomCenter, child: _controls(context)),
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
