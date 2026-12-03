import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'src/prompter_screen.dart';
import 'src/settings.dart';
import 'src/voice_input.dart';

void main() => runApp(const TeleprompterApp());

const sampleScript = 'Welcome to Teleprompter.\n\n'
    'Paste or type your script on the edit screen, then press Start. '
    'Use the controls to change the scroll speed and text size, mirror the '
    'text for a beam-splitter rig, or turn on voice follow so the script '
    'scrolls as you speak.';

class TeleprompterApp extends StatelessWidget {
  const TeleprompterApp({super.key, this.voiceInputFactory});

  /// Overridable for tests.
  final VoiceInput Function()? voiceInputFactory;

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'Teleprompter',
        debugShowCheckedModeBanner: false,
        theme: ThemeData(
          colorSchemeSeed: Colors.indigo,
          brightness: Brightness.dark,
          useMaterial3: true,
        ),
        home: EditorScreen(
            voiceInputFactory: voiceInputFactory ?? DeviceVoiceInput.new),
      );
}

class EditorScreen extends StatefulWidget {
  const EditorScreen({super.key, required this.voiceInputFactory});
  final VoiceInput Function() voiceInputFactory;

  @override
  State<EditorScreen> createState() => _EditorScreenState();
}

class _EditorScreenState extends State<EditorScreen> {
  final _text = TextEditingController(text: sampleScript);
  PrompterSettings _settings = const PrompterSettings();
  SharedPreferences? _prefs;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final p = await SharedPreferences.getInstance();
      _prefs = p;
      final script = p.getString('script');
      final s = p.getString('settings');
      if (!mounted) return;
      setState(() {
        if (script != null) _text.text = script;
        if (s != null) {
          _settings = PrompterSettings.fromJson(
              (jsonDecode(s) as Map).cast<String, Object?>());
        }
      });
    } catch (_) {/* storage unavailable: keep defaults */}
  }

  void _save() {
    _prefs?.setString('script', _text.text);
    _prefs?.setString('settings', jsonEncode(_settings.toJson()));
  }

  Future<void> _start() async {
    _save();
    final result = await Navigator.of(context).push<PrompterSettings>(
      MaterialPageRoute(
        builder: (_) => PrompterScreen(
          script: _text.text,
          settings: _settings,
          voiceInput: widget.voiceInputFactory(),
        ),
      ),
    );
    if (result != null) {
      setState(() => _settings = result);
      _save();
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          title: const Text('Teleprompter'),
          actions: [
            IconButton(
              tooltip: 'Clear',
              icon: const Icon(Icons.delete_outline),
              onPressed: () => setState(() => _text.clear()),
            ),
          ],
        ),
        body: Padding(
          padding: const EdgeInsets.all(16),
          child: TextField(
            key: const Key('scriptField'),
            controller: _text,
            maxLines: null,
            expands: true,
            textAlignVertical: TextAlignVertical.top,
            decoration: const InputDecoration(
              border: OutlineInputBorder(),
              hintText: 'Paste or type your script here',
            ),
          ),
        ),
        floatingActionButton: FloatingActionButton.extended(
          key: const Key('startButton'),
          onPressed: _start,
          icon: const Icon(Icons.play_arrow),
          label: const Text('Start'),
        ),
      );
}
