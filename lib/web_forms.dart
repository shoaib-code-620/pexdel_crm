// One form sheet for every save the website documents: describe the fields, say where they go.
import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'actions.dart';
import 'api/api_client.dart';

enum Kind { text, long, number, date, time, moment, yes, choice, many, file, secret }

class Field {
  final String name, label;
  final Kind kind;
  final bool required;
  final Map<String, String> options;
  final String? lookup; // 'users' or 'departments': the list comes from the server
  final String? from; // key on the record that pre-fills this field
  const Field(this.name, this.label, {this.kind = Kind.text, this.required = false, this.options = const {}, this.lookup, this.from});
}

typedef Upload = ({String name, Uint8List bytes});

Map<String, String> words(List<String> values) => {for (final v in values) v: _nice(v)};
String _nice(String v) => v.isEmpty ? v : '${v[0].toUpperCase()}${v.substring(1).replaceAll('_', ' ')}';

/// The first list of records found under [keys], or the first list of records at all.
List<Map> findRows(dynamic data, [List<String> keys = const []]) {
  if (data is List) return [for (final e in data) if (e is Map) e];
  if (data is! Map) return const [];
  for (final k in keys) {
    final v = data[k];
    if (v != null) return findRows(v is Map && v['data'] is List ? v['data'] : v);
  }
  if (keys.isEmpty) {
    for (final v in data.values) {
      if (v is List && v.isNotEmpty && v.first is Map) return findRows(v);
    }
  }
  return const [];
}

Future<Map<String, String>> lookup(ApiClient client, String what) async {
  // the lookups list is open to every signed-in person; people are listed there as employees
  final r = await client.get('/lookups');
  final data = r is Map ? r['data'] : null;
  return {for (final m in findRows(data, [what == 'users' ? 'employees' : what])) '${m['id'] ?? m['key']}': '${m['name'] ?? m['title'] ?? m['id'] ?? m['key']}'};
}

Future<Upload?> pickUpload() async {
  final f = await FilePicker.pickFile();
  return f == null ? null : (name: f.name, bytes: await f.readAsBytes());
}

/// Save an export or a stored file wherever the person chooses.
Future<void> saveDownload(BuildContext context, ApiClient client, String path, String fallback, {Map<String, String>? query, Object? body}) async {
  try {
    say(context, 'Getting the file…');
    final f = await client.download(path, query: query, body: body);
    final where = await FilePicker.saveFile(fileName: f.name ?? fallback, bytes: f.bytes);
    if (context.mounted) say(context, where == null ? 'Not saved' : 'Saved ${f.name ?? fallback}');
  } on ApiException catch (e) {
    if (context.mounted) say(context, e.message);
  }
}

Future<bool> confirm(BuildContext context, String question, {String yes = 'Yes'}) async =>
    await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(content: Text(question), actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
        TextButton(onPressed: () => Navigator.pop(ctx, true), child: Text(yes)),
      ]),
    ) ??
    false;

/// Shows the form and sends it. True when the website accepted it.
Future<bool> webForm(BuildContext context, ApiClient client, String title, String path, List<Field> fields,
        {Map record = const {}, Map<String, dynamic> fixed = const {}, bool put = false, Map<String, dynamic> Function(Map<String, dynamic>)? shape, void Function(dynamic)? answered}) async =>
    await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _Form(client, title, path, fields, record, fixed, put, shape, answered),
    ) ??
    false;

class _Form extends StatefulWidget {
  final ApiClient client;
  final String title, path;
  final List<Field> fields;
  final Map record;
  final Map<String, dynamic> fixed;
  final bool put;
  final Map<String, dynamic> Function(Map<String, dynamic>)? shape;
  final void Function(dynamic)? answered;
  const _Form(this.client, this.title, this.path, this.fields, this.record, this.fixed, this.put, this.shape, this.answered);
  @override
  State<_Form> createState() => _FormState();
}

class _FormState extends State<_Form> {
  final values = <String, dynamic>{};
  final files = <String, Upload>{};
  final options = <String, Map<String, String>>{};
  String? error;
  bool busy = false;

  @override
  void initState() {
    super.initState();
    for (final f in widget.fields) {
      final had = f.from == null ? null : widget.record[f.from];
      if (had != null) values[f.name] = f.kind == Kind.yes ? (had == true || had == 1 || had == '1') : '$had';
      if (f.kind == Kind.many) values[f.name] = <String>[];
      if (f.lookup != null) _fill(f);
    }
  }

  Future<void> _fill(Field f) async {
    try {
      final o = await lookup(widget.client, f.lookup!);
      if (mounted) setState(() => options[f.name] = o);
    } on ApiException catch (e) {
      if (mounted) setState(() => error = '${f.label}: ${e.message}');
    }
  }

  Future<void> _save() async {
    for (final f in widget.fields) {
      final v = f.kind == Kind.file ? files[f.name] : values[f.name];
      if (f.required && (v == null || (v is String && v.trim().isEmpty) || (v is List && v.isEmpty))) {
        return setState(() => error = '${f.label} is needed');
      }
    }
    var body = <String, dynamic>{
      ...widget.fixed,
      for (final e in values.entries)
        if (e.value != null && !(e.value is String && (e.value as String).trim().isEmpty) && !(e.value is List && (e.value as List).isEmpty)) e.key: e.value,
    };
    if (widget.shape != null) body = widget.shape!(body);
    setState(() { busy = true; error = null; });
    try {
      final dynamic r = files.isNotEmpty
          ? await widget.client.upload(widget.path, {...body, if (widget.put) '_method': 'PUT'}, files)
          : widget.put
              ? await widget.client.put(widget.path, body)
              : await widget.client.post(widget.path, body);
      if (!mounted) return;
      widget.answered?.call(r);
      final said = r is Map ? '${r['message'] ?? ''}' : '';
      say(context, said.isEmpty ? 'Saved on the website' : said);
      Navigator.pop(context, true);
    } on ApiException catch (e) {
      if (mounted) setState(() { error = e.message; busy = false; });
    }
  }

  Widget _input(Field f) {
    final list = f.lookup != null ? options[f.name] ?? const <String, String>{} : f.options;
    final deco = InputDecoration(labelText: f.required ? '${f.label} *' : f.label);
    switch (f.kind) {
      case Kind.yes:
        return SwitchListTile(contentPadding: EdgeInsets.zero, title: Text(f.label), value: values[f.name] == true, onChanged: (v) => setState(() => values[f.name] = v));
      case Kind.choice:
        return DropdownButtonFormField<String>(
          key: ValueKey('${f.name}${list.length}'),
          initialValue: list.containsKey(values[f.name]) ? values[f.name] as String : null,
          isExpanded: true,
          decoration: deco,
          items: [for (final e in list.entries) DropdownMenuItem(value: e.key, child: Text(e.value))],
          onChanged: (v) => values[f.name] = v,
        );
      case Kind.many:
        final chosen = values[f.name] as List<String>;
        return InputDecorator(
          decoration: deco,
          child: Wrap(spacing: 6, children: [
            for (final e in list.entries)
              FilterChip(label: Text(e.value), selected: chosen.contains(e.key), onSelected: (on) => setState(() => on ? chosen.add(e.key) : chosen.remove(e.key))),
          ]),
        );
      case Kind.file:
        return OutlinedButton.icon(
          icon: const Icon(Icons.attach_file),
          label: Text(files[f.name]?.name ?? 'Choose ${f.label.toLowerCase()}'),
          onPressed: () async {
            final u = await pickUpload();
            if (u != null && mounted) setState(() => files[f.name] = u);
          },
        );
      case Kind.date || Kind.time || Kind.moment:
        return OutlinedButton.icon(
          icon: Icon(f.kind == Kind.time ? Icons.schedule : Icons.event),
          label: Text(values[f.name] == null ? (f.required ? '${f.label} *' : f.label) : '${f.label}: ${values[f.name]}'),
          onPressed: () async {
            String? picked;
            if (f.kind == Kind.moment) {
              picked = await pickDateTime(context);
            } else if (f.kind == Kind.time) {
              final t = await showTimePicker(context: context, initialTime: TimeOfDay.now());
              if (t != null) picked = '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';
            } else {
              final now = DateTime.now();
              final d = await showDatePicker(context: context, firstDate: DateTime(1950), lastDate: DateTime(now.year + 5), initialDate: DateTime.tryParse('${values[f.name]}') ?? now);
              if (d != null) picked = DateFormat('yyyy-MM-dd').format(d);
            }
            if (picked != null && mounted) setState(() => values[f.name] = picked);
          },
        );
      default:
        return TextFormField(
          initialValue: values[f.name] as String?,
          obscureText: f.kind == Kind.secret,
          minLines: f.kind == Kind.long ? 3 : 1,
          maxLines: f.kind == Kind.long ? 8 : 1,
          keyboardType: f.kind == Kind.number ? TextInputType.number : null,
          decoration: deco,
          onChanged: (v) => values[f.name] = v,
        );
    }
  }

  @override
  Widget build(BuildContext context) => Padding(
        padding: EdgeInsets.fromLTRB(20, 16, 20, MediaQuery.of(context).viewInsets.bottom + 20),
        child: SafeArea(
          child: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text(widget.title, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
              for (final f in widget.fields) Padding(padding: const EdgeInsets.only(top: 10), child: _input(f)),
              if (error != null) Padding(padding: const EdgeInsets.only(top: 8), child: Text(error!, style: const TextStyle(color: Colors.red))),
              const SizedBox(height: 14),
              FilledButton(onPressed: busy ? null : _save, child: Text(busy ? 'Saving…' : 'Save')),
            ]),
          ),
        ),
      );
}

/// Draw a signature. Returns it as the data-URL picture the website stores.
class SignaturePad extends StatefulWidget {
  const SignaturePad({super.key});
  @override
  State<SignaturePad> createState() => _SignatureState();
}

class _SignatureState extends State<SignaturePad> {
  final strokes = <List<Offset>>[];
  Size size = Size.zero;

  Future<void> _done() async {
    if (strokes.isEmpty) return say(context, 'Draw your signature first');
    final rec = ui.PictureRecorder();
    final canvas = Canvas(rec)..drawColor(Colors.white, BlendMode.src);
    _Ink(strokes).paint(canvas, size);
    final image = await rec.endRecording().toImage(size.width.round(), size.height.round());
    final png = await image.toByteData(format: ui.ImageByteFormat.png);
    if (mounted && png != null) Navigator.pop(context, 'data:image/png;base64,${base64Encode(png.buffer.asUint8List())}');
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Sign here'), actions: [
          TextButton(onPressed: () => setState(strokes.clear), child: const Text('Clear')),
          TextButton(onPressed: _done, child: const Text('Done')),
        ]),
        body: Center(
          child: AspectRatio(
            aspectRatio: 2,
            child: LayoutBuilder(builder: (_, box) {
              size = box.biggest;
              return GestureDetector(
                onPanStart: (d) => setState(() => strokes.add([d.localPosition])),
                onPanUpdate: (d) => setState(() => strokes.last.add(d.localPosition)),
                child: ClipRect(child: ColoredBox(color: Colors.white, child: CustomPaint(size: size, painter: _Ink(strokes)))),
              );
            }),
          ),
        ),
      );
}

class _Ink extends CustomPainter {
  final List<List<Offset>> strokes;
  _Ink(this.strokes);
  @override
  void paint(Canvas canvas, Size size) {
    final pen = Paint()
      ..color = Colors.black
      ..strokeWidth = 2.5
      ..strokeCap = StrokeCap.round;
    for (final s in strokes) {
      for (var i = 1; i < s.length; i++) {
        canvas.drawLine(s[i - 1], s[i], pen);
      }
    }
  }

  @override
  bool shouldRepaint(_Ink old) => true;
}
