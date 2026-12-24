// The CRM's assistant ("Ask Agent"), as on the website: type or talk in English or Urdu.
// It only changes something after the card it shows is approved.
import 'package:flutter/material.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:speech_to_text/speech_to_text.dart';
import 'package:wakelock_plus/wakelock_plus.dart';
import 'agent_orb.dart';
import 'api/api_client.dart';
import 'theme.dart';

const _at = '/web/admin/assistant';
const _chips = {
  'Aaj kaun kaun aaya hai?': 'Who is in today?',
  'Overdue tasks kaun se hain?': 'Overdue tasks',
  'Is mahine kitne leads aur deals hue?': 'Leads and deals this month',
  'Ek task dena hai': 'Give a task',
};

Map _m(dynamic v) => v is Map ? v : const {};

/// What the website's answer holds, whether or not the server wrapped it in "data".
Map answerOf(dynamic r) {
  final top = _m(r), data = _m(top['data']);
  return {...top, ...data};
}

final _yes = RegExp(r'^(haan|han|haa|ha|ji|jee|ji haan|yes|yeah|yep|ok|okay|theek|thik|theek hai|thik hai|kar do|kardo|kr do|krdo|approve|done|bilkul|ہاں|ہا|جی|جی ہاں|ٹھیک|ٹھیک ہے|کر دو|کردو|بالکل|اوکے|یس)[\s.!،,]*(hai|ہے|kar do|کر دو)?[\s.!]*$', caseSensitive: false);
final _no = RegExp(r'^(nahi|nahin|nai|na|no|nope|cancel|mat|mat karo|rehne do|rehnay do|نہیں|نہ|نا|مت|رہنے دو|کینسل)[\s.!،,]*$', caseSensitive: false);
bool saysYes(String s) => _yes.hasMatch(s.trim());
bool saysNo(String s) => _no.hasMatch(s.trim());

bool _urdu(String s) => RegExp('[\u0600-\u06FF]').hasMatch(s);

/// The most natural voice the phone offers for a language. The online ones sound far less robotic.
Map<String, String>? bestVoice(List voices, String locale) {
  const quality = {'very high': 4, 'high': 3, 'normal': 2, 'low': 1};
  final want = locale.toLowerCase(), language = want.split('-').first;
  Map<String, String>? best;
  var top = -1;
  for (final v in voices) {
    if (v is! Map) continue;
    final at = '${v['locale']}'.toLowerCase().replaceAll('_', '-');
    if (at.split('-').first != language) continue;
    final score = (at == want ? 100 : 0) + ('${v['network_required']}' == '1' ? 10 : 0) + (quality['${v['quality']}'] ?? 0);
    if (score > top) {
      top = score;
      best = {'name': '${v['name']}', 'locale': '${v['locale']}'};
    }
  }
  return best;
}

/// The phone's voices for one language ("ur" or "en"), the online ones first, for a person to choose from.
List<({Map<String, String> voice, String label})> voicesFor(List voices, String language) {
  const places = {'IN': 'India', 'PK': 'Pakistan', 'US': 'America', 'GB': 'Britain', 'AU': 'Australia', 'NG': 'Nigeria'};
  final found = [for (final v in voices) if (v is Map && '${v['locale']}'.toLowerCase().split(RegExp('[-_]')).first == language) v];
  int rank(Map v) => ('${v['network_required']}' == '1' ? 0 : 10) + (places.keys.toList().indexOf('${v['locale']}'.split(RegExp('[-_]')).last.toUpperCase()) + 10) % 10;
  found.sort((a, b) => rank(a) != rank(b) ? rank(a) - rank(b) : '${a['name']}'.compareTo('${b['name']}'));
  final count = <String, int>{};
  return [
    for (final v in found)
      (
        voice: {'name': '${v['name']}', 'locale': '${v['locale']}'},
        label: () {
          final place = places['${v['locale']}'.split(RegExp('[-_]')).last.toUpperCase()] ?? '${v['locale']}';
          final kind = '$place · ${'${v['network_required']}' == '1' ? 'online' : 'on the phone'}';
          return '$kind ${count[kind] = (count[kind] ?? 0) + 1}';
        }(),
      ),
  ];
}

/// The server replies in Roman Urdu whatever "script" says, so English is asked for in the message itself.
String asSent(String text, String language) => language == 'en' ? '$text\n(Reply in English only.)' : text;

class _Item {
  final bool me;
  final String text;
  final Map? card;
  String? outcome; // of a card: approved, cancelled or replaced
  _Item(this.me, this.text, {this.card});
}

class AssistantScreen extends StatefulWidget {
  final ApiClient client;
  const AssistantScreen(this.client, {super.key});
  @override
  State<AssistantScreen> createState() => _AssistantState();
}

class _AssistantState extends State<AssistantScreen> with HidesOrb {
  final items = <_Item>[];
  final history = <Map<String, String>>[];
  final input = TextEditingController();
  final speech = SpeechToText();
  final voice = FlutterTts();
  List voices = const [];
  final chosen = <String, Map<String, String>>{}; // the voice picked for "en" and for "ur"
  _Item? waiting; // the card that has not been answered
  String language = 'ur', heard = '';
  bool busy = false, inCall = false, listening = false, urduVoice = false;
  int quiet = 0;

  @override
  void initState() {
    super.initState();
    voice.awaitSpeakCompletion(true).catchError((_) => null);
    _voices();
  }

  Future<void> _voices() async {
    try {
      final found = await voice.getVoices;
      if (found is List) voices = found;
      final saved = await SharedPreferences.getInstance();
      final last = saved.getString('assistant.language');
      if (last != null && mounted) setState(() => language = last);
      for (final group in const ['en', 'ur']) {
        final name = saved.getString('assistant.voice.$group'), locale = saved.getString('assistant.locale.$group');
        if (name != null && locale != null) chosen[group] = {'name': name, 'locale': locale};
      }
      urduVoice = bestVoice(voices, 'ur-PK') != null || await voice.isLanguageAvailable('ur-PK') == true;
    } catch (_) {}
  }

  Future<void> _use(Map<String, String>? picked, String locale) async {
    await voice.setLanguage(picked?['locale'] ?? locale);
    final one = picked ?? bestVoice(voices, locale);
    if (one != null) await voice.setVoice(one);
  }

  /// Tap a voice to hear it; the last one tapped is the one used.
  Future<void> _pickVoice() async {
    _hangUp();
    if (voices.isEmpty) await _voices();
    if (!mounted) return;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (_) => StatefulBuilder(
        builder: (context, redraw) => SizedBox(
          height: MediaQuery.of(context).size.height * 0.7,
          child: ListView(padding: const EdgeInsets.all(16), children: [
            const Text('Voice', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
            const Text('Tap one to hear it. The last one you tap is used.', style: TextStyle(color: Colors.black54)),
            for (final group in const [('en', 'English and Roman Urdu', 'Assalam o alaikum. Aaj ki attendance tayyar hai.'), ('ur', 'Urdu', 'السلام علیکم۔ آج کی حاضری تیار ہے۔')]) ...[
              Padding(padding: const EdgeInsets.only(top: 14, bottom: 4), child: Text(group.$2, style: const TextStyle(fontWeight: FontWeight.w800))),
              if (voicesFor(voices, group.$1).isEmpty) const Text('No voice for this language is installed on the phone.'),
              for (final v in voicesFor(voices, group.$1))
                ListTile(
                  dense: true,
                  title: Text(v.label),
                  trailing: Icon(chosen[group.$1]?['name'] == v.voice['name'] ? Icons.check_circle : Icons.volume_up_outlined, color: brand),
                  onTap: () async {
                    redraw(() => chosen[group.$1] = v.voice);
                    final saved = await SharedPreferences.getInstance();
                    await saved.setString('assistant.voice.${group.$1}', v.voice['name']!);
                    await saved.setString('assistant.locale.${group.$1}', v.voice['locale']!);
                    try {
                      await voice.stop();
                      await _use(v.voice, v.voice['locale']!);
                      await voice.speak(group.$3);
                    } catch (_) {}
                  },
                ),
            ],
          ]),
        ),
      ),
    );
    await voice.stop();
  }

  @override
  void dispose() {
    inCall = false;
    speech.cancel();
    voice.stop();
    WakelockPlus.disable().catchError((_) {});
    input.dispose();
    super.dispose();
  }

  String get _script => language == 'en' ? 'english' : urduVoice ? 'urdu' : 'roman';

  void _add(_Item item) {
    if (mounted) setState(() => items.add(item));
  }

  Future<void> _say(String text) async {
    text = text.trim();
    if (text.isEmpty || busy) return;
    input.clear();
    if (waiting != null && saysYes(text)) {
      _add(_Item(true, text));
      return _approve();
    }
    if (waiting != null && saysNo(text)) {
      _add(_Item(true, text));
      return _cancel();
    }
    _add(_Item(true, text));
    final before = history.length > 30 ? history.sublist(history.length - 30) : List.of(history);
    history.add({'role': 'user', 'text': text});
    setState(() => busy = true);
    var reply = '';
    try {
      final d = answerOf(await widget.client.post('$_at/talk', {'message': asSent(text, language), 'history': before, 'script': _script}));
      reply = '${d['reply'] ?? ''}';
      if (reply.isNotEmpty) {
        _add(_Item(false, reply));
        history.add({'role': 'model', 'text': reply});
      }
      if (d['card'] is Map) {
        waiting?.outcome = 'Replaced';
        final card = _Item(false, '', card: d['card'] as Map);
        waiting = card;
        _add(card);
      }
    } on ApiException catch (e) {
      reply = e.status == 404 ? 'The assistant is not open to the app on the server yet.' : e.message;
      _add(_Item(false, reply));
      if (e.status == 404 || e.status == 403) inCall = false;
    }
    if (mounted) setState(() => busy = false);
    await _speak(reply);
  }

  Future<void> _approve() async {
    final card = waiting;
    if (card == null || busy) return;
    waiting = null;
    setState(() => busy = true);
    String message;
    var done = false;
    try {
      final d = answerOf(await widget.client.post('$_at/approve', {'id': card.card!['id']}));
      done = d['ok'] != false;
      message = '${d['message'] ?? (done ? 'Done.' : 'That did not go through.')}';
    } on ApiException catch (e) {
      message = e.message;
    }
    card.outcome = done ? 'Approved' : 'Did not go through';
    history.add({'role': 'model', 'text': '${done ? 'Done: ' : 'It did not go through: '}$message'});
    _add(_Item(false, '${done ? '✓ ' : ''}$message'));
    if (mounted) setState(() => busy = false);
    await _speak(done ? {'urdu': 'ہو گیا۔', 'english': 'Done.', 'roman': 'Ho gaya.'}[_script]! : message);
  }

  Future<void> _cancel() async {
    final card = waiting;
    if (card == null || busy) return;
    waiting = null;
    setState(() => card.outcome = 'Cancelled');
    widget.client.post('$_at/cancel', {}).catchError((_) => null);
    history.add({'role': 'model', 'text': 'Cancelled; nothing was done.'});
    _add(_Item(false, 'Cancelled. Nothing was done.'));
    await _speak({'urdu': 'ٹھیک ہے، کچھ نہیں کیا۔', 'english': 'Cancelled.', 'roman': 'Theek hai, cancel kar diya.'}[_script]!);
  }

  /// In a call the answer is read out, then the phone listens again.
  Future<void> _speak(String text) async {
    if (!inCall || !mounted) return;
    if (text.isNotEmpty) {
      try {
        final locale = _urdu(text) ? 'ur-PK' : language == 'en' ? 'en-US' : 'en-IN';
        await _use(chosen[_urdu(text) ? 'ur' : 'en'], locale);
        // lists read better with a pause than with their symbols spoken
        await voice.speak(text.replaceAll(RegExp(r'[✓*#_`]|\p{Extended_Pictographic}', unicode: true), '').replaceAll(RegExp(r'\n\s*[-•]?\s*'), '. '));
      } catch (_) {}
    }
    if (inCall && mounted) await _listen();
  }

  Future<bool> _ears() async {
    final ready = await speech.initialize();
    if (!ready) return false;
    // the phone keeps the first listeners it was given, so set them each time
    speech.statusListener = (s) {
      if (s == 'done') _heard();
    };
    speech.errorListener = (e) {
      if (e.permanent) _heard();
    };
    return true;
  }

  Future<void> _listen() async {
    if (busy || listening || !mounted) return;
    if (!await _ears()) {
      inCall = false;
      _add(_Item(false, 'Voice is not available. Allow the microphone, or type.'));
      return;
    }
    String? locale;
    for (final l in await speech.locales()) {
      if (l.localeId.toLowerCase().startsWith(language)) {
        locale = l.localeId;
        if (l.localeId.contains('PK') || l.localeId.contains('US')) break;
      }
    }
    if (!mounted) return;
    heard = '';
    setState(() => listening = true);
    await speech.listen(
      onResult: (r) {
        heard = r.recognizedWords;
        if (mounted) setState(() => input.text = heard);
        // the phone has the whole sentence: no need to sit out the silence
        if (r.finalResult) _heard();
      },
      listenOptions: SpeechListenOptions(localeId: locale, listenMode: ListenMode.dictation, partialResults: true, listenFor: const Duration(seconds: 60), pauseFor: const Duration(seconds: 8)),
    );
  }

  /// The person has stopped talking: send what was said.
  Future<void> _heard() async {
    if (!listening || !mounted) return;
    setState(() => listening = false);
    // the last words can arrive a moment after the phone says it is done
    await Future<void>.delayed(const Duration(milliseconds: 400));
    if (!mounted) return;
    final text = heard.trim();
    heard = '';
    input.clear();
    if (text.isNotEmpty) {
      quiet = 0;
      await _say(text);
    } else if (inCall) {
      if (++quiet > 6) {
        _hangUp();
        _add(_Item(false, 'Call ended: nobody spoke for a while.'));
      } else {
        // the recognizer refuses a restart that comes too quickly
        await Future<void>.delayed(const Duration(milliseconds: 500));
        if (inCall) await _listen();
      }
    }
  }

  Future<void> _call() async {
    if (inCall) return _hangUp();
    setState(() { inCall = true; quiet = 0; });
    WakelockPlus.enable().catchError((_) {});
    await voice.stop();
    await _listen();
  }

  void _hangUp() {
    setState(() => inCall = listening = false);
    speech.cancel();
    voice.stop();
    WakelockPlus.disable().catchError((_) {});
  }

  void _new() {
    _hangUp();
    if (waiting != null) widget.client.post('$_at/cancel', {}).catchError((_) => null);
    setState(() { items.clear(); history.clear(); waiting = null; });
  }

  Widget _card(_Item item) {
    final card = item.card!;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('${card['kind'] ?? ''}'.toUpperCase(), style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: Colors.black54, letterSpacing: 1)),
          Text('${card['title'] ?? ''}', style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
          const SizedBox(height: 6),
          for (final line in _m(card['lines']).entries) Padding(padding: const EdgeInsets.only(top: 3), child: Text('${line.key}: ${line.value}')),
          const SizedBox(height: 10),
          if (item.outcome != null)
            Text(item.outcome!, style: const TextStyle(fontWeight: FontWeight.w800))
          else
            Row(mainAxisAlignment: MainAxisAlignment.end, children: [
              TextButton(onPressed: busy ? null : _cancel, child: const Text('Cancel')),
              const SizedBox(width: 8),
              FilledButton(onPressed: busy ? null : _approve, child: const Text('Approve')),
            ]),
        ]),
      ),
    );
  }

  Widget _bubble(_Item item) => item.card != null
      ? _card(item)
      : Align(
          alignment: item.me ? Alignment.centerRight : Alignment.centerLeft,
          child: Container(
            constraints: const BoxConstraints(maxWidth: 300),
            margin: const EdgeInsets.symmetric(vertical: 4),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(color: item.me ? brand : card, borderRadius: BorderRadius.circular(18), border: item.me ? null : Border.all(color: hair)),
            child: SelectableText(item.text, textDirection: _urdu(item.text) ? TextDirection.rtl : TextDirection.ltr, style: TextStyle(color: item.me ? Colors.white : ink, fontSize: 15)),
          ),
        );

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: Colors.transparent,
        appBar: topBar(context, 'Ask Agent'),
        body: Column(children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(children: [
              SegmentedButton<String>(
                segments: const [ButtonSegment(value: 'ur', label: Text('اردو')), ButtonSegment(value: 'en', label: Text('English'))],
                selected: {language},
                onSelectionChanged: (v) {
                  setState(() => language = v.first);
                  SharedPreferences.getInstance().then((p) => p.setString('assistant.language', language));
                },
              ),
              const Spacer(),
              IconButton(tooltip: 'Choose a voice', onPressed: _pickVoice, icon: const Icon(Icons.record_voice_over_outlined)),
              IconButton(tooltip: 'New chat', onPressed: items.isEmpty ? null : _new, icon: const Icon(Icons.add_comment_outlined)),
              IconButton.filled(tooltip: inCall ? 'End the call' : 'Start a voice call', style: IconButton.styleFrom(backgroundColor: inCall ? Colors.red : brand), onPressed: _call, icon: Icon(inCall ? Icons.call_end : Icons.call, color: Colors.white)),
            ]),
          ),
          if (inCall || listening) Padding(padding: const EdgeInsets.only(top: 6), child: Text(listening ? 'Listening…' : busy ? 'Thinking…' : 'Speaking…', style: const TextStyle(fontWeight: FontWeight.w700))),
          Expanded(
            child: items.isEmpty
                ? ListView(padding: const EdgeInsets.all(24), children: [
                    const Icon(Icons.smart_toy_outlined, size: 56, color: brand),
                    const SizedBox(height: 12),
                    const Text('What should I do?', textAlign: TextAlign.center, style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
                    const SizedBox(height: 8),
                    const Text('I can tell you what is going on in the CRM, give tasks, post announcements and add leads. Nothing is changed until you approve it.', textAlign: TextAlign.center, style: TextStyle(color: Colors.black54)),
                    const SizedBox(height: 16),
                    Wrap(alignment: WrapAlignment.center, spacing: 8, runSpacing: 8, children: [for (final c in _chips.entries) ActionChip(label: Text(c.value), onPressed: () => _say(language == 'en' ? c.value : c.key))]),
                  ])
                : ListView.builder(
                    reverse: true,
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    itemCount: items.length,
                    itemBuilder: (_, i) => _bubble(items[items.length - 1 - i]),
                  ),
          ),
          if (busy) const LinearProgressIndicator(color: brand),
          Padding(
            padding: EdgeInsets.fromLTRB(12, 6, 12, MediaQuery.of(context).viewInsets.bottom > 0 || (ModalRoute.of(context)?.canPop ?? false) ? 12 : 96),
            child: Row(children: [
              Expanded(child: TextField(controller: input, minLines: 1, maxLines: 4, onSubmitted: _say, textInputAction: TextInputAction.send, decoration: const InputDecoration(hintText: 'Type or speak'))),
              IconButton(tooltip: 'Speak', onPressed: listening || busy ? null : _listen, icon: Icon(listening ? Icons.graphic_eq : Icons.mic_none)),
              IconButton.filled(tooltip: 'Send', onPressed: busy ? null : () => _say(input.text), icon: const Icon(Icons.send_rounded)),
            ]),
          ),
        ]),
      );
}
