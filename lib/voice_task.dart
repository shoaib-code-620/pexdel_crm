// A task from a voice note: the phone writes down what is said, a draft is read out of the words,
// and the boss checks it before it is assigned.
import 'package:flutter/material.dart';
import 'package:speech_to_text/speech_to_text.dart';
import 'theme.dart';

class TaskDraft {
  final String title, details, priority;
  final Object? person;
  final Map? team;
  final DateTime? due;
  const TaskDraft({required this.title, required this.details, this.priority = 'normal', this.person, this.team, this.due});
}

const _days = ['monday', 'tuesday', 'wednesday', 'thursday', 'friday', 'saturday', 'sunday'];
const _numbers = {'one': 1, 'two': 2, 'three': 3, 'four': 4, 'five': 5, 'six': 6, 'seven': 7, 'eight': 8, 'nine': 9, 'ten': 10};

bool _says(String text, String words) => RegExp('\\b(?:$words)\\b').hasMatch(text);

DateTime? dueFrom(String said, DateTime now) {
  final t = said.toLowerCase(), today = DateTime(now.year, now.month, now.day);
  DateTime ahead(int days) => DateTime(today.year, today.month, today.day + days);
  if (_says(t, 'day after tomorrow')) return ahead(2);
  if (_says(t, 'tomorrow')) return ahead(1);
  if (_says(t, 'today|tonight')) return today;
  final count = RegExp(r'\b(?:in|within) (\d+|one|two|three|four|five|six|seven|eight|nine|ten) (day|week)s?\b').firstMatch(t);
  if (count != null) return ahead((int.tryParse(count[1]!) ?? _numbers[count[1]]!) * (count[2] == 'week' ? 7 : 1));
  if (_says(t, 'next week')) return ahead(7);
  for (var i = 0; i < 7; i++) {
    if (_says(t, _days[i])) return ahead((i + 1 - today.weekday + 6) % 7 + 1);
  }
  return null;
}

/// The one person named. Two people answering to the same name is left for the boss to pick.
Map? personIn(String said, List<Map> workers) {
  final t = said.toLowerCase();
  String name(Map w) => '${w['name'] ?? ''}'.toLowerCase().trim();
  var found = workers.where((w) => name(w).isNotEmpty && _says(t, RegExp.escape(name(w)))).toList();
  if (found.isEmpty) {
    found = workers.where((w) => name(w).split(RegExp(r'\s+')).any((part) => part.length > 2 && _says(t, RegExp.escape(part)))).toList();
  }
  return found.length == 1 ? found.first : null;
}

Map? teamFor(Map? worker, String said, List<Map> teams) {
  if (worker != null) {
    final own = worker['department'] is Map ? (worker['department'] as Map)['id'] : worker['department_id'] ?? worker['department'] ?? worker['team'];
    for (final team in teams) {
      if (own != null && [team['id'], team['code'], team['name']].any((v) => '$v'.toLowerCase() == '$own'.toLowerCase())) return team;
    }
  }
  final t = said.toLowerCase();
  final named = teams.where((team) => '${team['name'] ?? ''}'.isNotEmpty && _says(t, '${RegExp.escape('${team['name']}'.toLowerCase())} team')).toList();
  return named.length == 1 ? named.first : null;
}

String titleFrom(String said, Map? worker) {
  var t = said.trim();
  final full = '${worker?['name'] ?? ''}';
  final names = full.isEmpty ? '' : [full, ...full.split(RegExp(r'\s+'))].map(RegExp.escape).join('|');
  final who = names.isEmpty ? r'\w+' : '(?:$names)';
  t = t.replaceFirst(RegExp('^(?:(?:please|hey|ok|okay)[, ]+)?(?:(?:assign|give)(?: a| this)?(?: task| work)? to $who|(?:ask|tell) $who|assign $who)(?:[, ]+(?:to|that))?[, ]+', caseSensitive: false), '');
  if (names.isNotEmpty) t = t.replaceFirst(RegExp('^(?:$names)[, ]+(?:please[, ]+)?', caseSensitive: false), '');
  t = t.split(RegExp(r'[.!?\n۔]')).first.trim();
  if (t.length > 80) t = '${t.substring(0, 80).replaceFirst(RegExp(r'\s+\S*$'), '')}…';
  return t.isEmpty ? '' : '${t[0].toUpperCase()}${t.substring(1)}';
}

TaskDraft draftFrom(String said, List<Map> workers, List<Map> teams, DateTime now) {
  final t = said.toLowerCase(), worker = personIn(said, workers);
  return TaskDraft(
    title: titleFrom(said, worker),
    details: said.trim(),
    person: worker?['id'] as Object?,
    team: teamFor(worker, said, teams),
    due: dueFrom(said, now),
    priority: _says(t, 'urgent|urgently|asap|immediately')
        ? 'urgent'
        : _says(t, 'high priority|important')
            ? 'high'
            : _says(t, 'low priority|no rush')
                ? 'low'
                : 'normal',
  );
}

/// Records the words. Returns what was said (which can be corrected first), or null.
class VoiceNoteSheet extends StatefulWidget {
  const VoiceNoteSheet({super.key});
  @override
  State<VoiceNoteSheet> createState() => _VoiceState();
}

class _VoiceState extends State<VoiceNoteSheet> {
  final speech = SpeechToText();
  final text = TextEditingController();
  String before = '', language = 'en';
  bool listening = false, wanted = false;
  String? error;

  @override
  void dispose() {
    wanted = false;
    speech.cancel();
    text.dispose();
    super.dispose();
  }

  Future<void> _start() async {
    final ready = await speech.initialize();
    // the phone keeps the first listeners it was given, so set them each time
    speech.statusListener = (s) {
      if (!mounted) return;
      // the phone stops at every pause: carry on until the person says stop
      if (s == 'done' && wanted) {
        _listen();
      } else {
        setState(() => listening = speech.isListening);
      }
    };
    speech.errorListener = (e) {
      if (!mounted || (wanted && (e.errorMsg == 'error_no_match' || e.errorMsg == 'error_speech_timeout'))) return;
      setState(() { wanted = false; listening = false; error = 'Could not hear you (${e.errorMsg}). You can type instead.'; });
    };
    if (!mounted) return;
    if (!ready) return setState(() => error = 'Voice typing is not available. Allow the microphone, or type instead.');
    setState(() { wanted = true; error = null; });
    _listen();
  }

  Future<void> _listen() async {
    before = text.text.trim();
    String? locale;
    for (final l in await speech.locales()) {
      if (l.localeId.toLowerCase().startsWith(language)) {
        locale = l.localeId;
        if (l.localeId.contains('PK') || l.localeId.contains('US')) break;
      }
    }
    if (!mounted || !wanted) return;
    await speech.listen(
      onResult: (r) {
        if (mounted) setState(() => text.text = [before, r.recognizedWords].where((s) => s.isNotEmpty).join(' '));
      },
      listenOptions: SpeechListenOptions(localeId: locale, listenMode: ListenMode.dictation, partialResults: true, listenFor: const Duration(minutes: 2), pauseFor: const Duration(seconds: 6)),
    );
    if (mounted) setState(() => listening = true);
  }

  Future<void> _stop() async {
    wanted = false;
    await speech.stop();
    if (mounted) setState(() => listening = false);
  }

  @override
  Widget build(BuildContext context) => Padding(
        padding: EdgeInsets.fromLTRB(20, 16, 20, MediaQuery.of(context).viewInsets.bottom + 20),
        child: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Text('Voice task', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
            const SizedBox(height: 6),
            const Text('Say who, what and by when. For example: "Ask Faizan to fix the home page by Friday, urgent."', textAlign: TextAlign.center, style: TextStyle(color: Colors.black54)),
            const SizedBox(height: 14),
            SegmentedButton<String>(
              segments: const [ButtonSegment(value: 'en', label: Text('English')), ButtonSegment(value: 'ur', label: Text('اردو'))],
              selected: {language},
              onSelectionChanged: wanted ? null : (v) => setState(() => language = v.first),
            ),
            const SizedBox(height: 14),
            IconButton.filled(
              iconSize: 40,
              padding: const EdgeInsets.all(20),
              tooltip: wanted ? 'Stop' : 'Speak',
              style: IconButton.styleFrom(backgroundColor: wanted ? Colors.red : brand),
              onPressed: wanted ? _stop : _start,
              icon: Icon(wanted ? Icons.stop : Icons.mic, color: Colors.white),
            ),
            const SizedBox(height: 6),
            Text(listening ? 'Listening…' : wanted ? 'One moment…' : 'Tap to speak'),
            const SizedBox(height: 12),
            TextField(controller: text, minLines: 3, maxLines: 8, onChanged: (_) => setState(() {}), decoration: const InputDecoration(hintText: 'Your words appear here')),
            if (error != null) Padding(padding: const EdgeInsets.only(top: 8), child: Text(error!, style: const TextStyle(color: Colors.red))),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: text.text.trim().isEmpty
                    ? null
                    : () async {
                        await _stop();
                        if (context.mounted) Navigator.pop(context, text.text.trim());
                      },
                child: const Text('Review the task'),
              ),
            ),
          ]),
        ),
      );
}
