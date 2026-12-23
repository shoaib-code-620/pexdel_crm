import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';
import 'actions.dart';
import 'api/module_plug.dart';
import 'crm_store.dart';
import 'modules.dart';
import 'profile.dart';
import 'theme.dart';

/// One generic list / search / filter / add / edit / delete screen for any CRM section.
class ModuleScreen extends StatefulWidget {
  final CrmStore crm;
  final ModuleConfig cfg;
  final String? title;
  final String? lockedStatus; // e.g. client pages show only one client status
  final String? lockedKey; // which field lockedStatus applies to (default: the status field)
  final Map<String, List<String>> dyn; // runtime option lists (employees, closers...)
  final String who; // current user name, stored as created_by
  final bool readOnly; // viewers can look but not add / edit / delete
  final Future<void> Function()? onRefresh; // pull-to-refresh (re-sync with the server)
  const ModuleScreen(this.crm, this.cfg, {this.title, this.lockedStatus, this.lockedKey, this.dyn = const {}, this.who = 'Admin', this.readOnly = false, this.onRefresh, super.key});
  @override
  State<ModuleScreen> createState() => _ModuleScreenState();
}

class _ModuleScreenState extends State<ModuleScreen> {
  String q = '';
  String? filter;
  bool board = false;

  @override
  void initState() {
    super.initState();
    // when this module is connected to the server, load the latest records
    WidgetsBinding.instance.addPostFrameCallback((_) => widget.crm.pull(cfg.id));
  }

  ModuleConfig get cfg => widget.cfg;
  bool get viewOnly => widget.readOnly || widget.crm.readOnly(cfg.id);
  bool get canAdd => !widget.readOnly && widget.crm.can(cfg.id, 'add');
  bool get canEdit => !widget.readOnly && widget.crm.can(cfg.id, 'edit');
  bool get canDelete => !widget.readOnly && widget.crm.can(cfg.id, 'delete');
  bool get canDecide => !widget.readOnly && widget.crm.can(cfg.id, 'decide');
  ModuleApi? get api => widget.crm.isLive(cfg.id) ? ModulePlug.endpoints[cfg.id] : null;

  /// On server lists the status words come from the records themselves.
  List<String> get statuses => !widget.crm.isLive(cfg.id) || cfg.statusKey == null
      ? cfg.statusOptions
      : {for (final r in widget.crm.list(cfg.id)) if ('${r[cfg.statusKey] ?? ''}'.isNotEmpty) '${r[cfg.statusKey]}'}.toList();
  num _n(dynamic v) => v is num ? v : num.tryParse('$v') ?? 0;

  List<Rec> get items {
    var l = widget.crm.list(cfg.id).toList();
    final key = widget.lockedKey ?? cfg.statusKey;
    final st = widget.lockedStatus ?? filter;
    if (st != null && key != null) l = l.where((r) => r[key] == st).toList();
    if (q.trim().isNotEmpty) {
      final s = q.toLowerCase();
      l = l.where((r) => r.values.any((v) => '$v'.toLowerCase().contains(s))).toList();
    }
    return widget.crm.inManualOrder(cfg.id, l);
  }

  void openDetail(Rec r) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => DraggableScrollableSheet(
        expand: false, initialChildSize: .6, maxChildSize: .92, minChildSize: .35,
        builder: (ctx, sc) => ListView(controller: sc, padding: const EdgeInsets.fromLTRB(20, 0, 20, 28), children: [
          Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
            Avatar('${r[cfg.titleKey] ?? cfg.singular}', size: 56),
            const SizedBox(width: 14),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('${r[cfg.titleKey] ?? cfg.singular}', style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w800, letterSpacing: -.4)),
              if (cfg.statusKey != null && '${r[cfg.statusKey] ?? ''}'.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 6), child: StatusChip('${r[cfg.statusKey]}')),
            ])),
            if (cfg.amountKey != null && '${r[cfg.amountKey] ?? ''}'.isNotEmpty)
              Text(money(_n(r[cfg.amountKey])), style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800, letterSpacing: -.5)),
          ]),
          ..._quickActions(r),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
            decoration: BoxDecoration(color: paper, borderRadius: BorderRadius.circular(18), border: Border.all(color: hair)),
            child: Column(children: [
              for (final f in cfg.fields)
                if ('${r[f.key] ?? ''}'.isNotEmpty && f.key != cfg.titleKey && f.key != cfg.statusKey && f.key != cfg.amountKey)
                  InkWell(
                    onTap: () {
                      HapticFeedback.selectionClick();
                      Clipboard.setData(ClipboardData(text: '${r[f.key]}'));
                      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('${f.label} copied')));
                    },
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Container(
                          width: 32, height: 32, alignment: Alignment.center, margin: const EdgeInsets.only(right: 12),
                          decoration: BoxDecoration(color: card, borderRadius: BorderRadius.circular(10), border: Border.all(color: hair)),
                          child: Icon(_fieldIcon(f), size: 17, color: ink),
                        ),
                        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(f.label.toUpperCase(), style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w800, letterSpacing: 1, color: Colors.black45)),
                          const SizedBox(height: 2),
                          Text(_isMoney(f) ? money(_n(r[f.key])) : '${r[f.key]}', style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
                        ])),
                      ]),
                    ),
                  ),
            ]),
          ),
          if (r['created_by'] != null) _meta('Added by', '${r['created_by']}'),
          if ('${r['createdAt'] ?? ''}'.isNotEmpty) _meta('Added', DateFormat('d MMM y · h:mm a').format(DateTime.tryParse('${r['createdAt']}')?.toLocal() ?? DateTime.now())),
          const SizedBox(height: 14),
          Row(children: [
            Expanded(child: OutlinedButton.icon(
              style: OutlinedButton.styleFrom(minimumSize: const Size(0, 50), foregroundColor: ink, side: const BorderSide(color: ink, width: 1.4), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16))),
              onPressed: () { Clipboard.setData(ClipboardData(text: [for (final f in cfg.fields) if ('${r[f.key] ?? ''}'.isNotEmpty) '${f.label}: ${r[f.key]}'].join('\n'))); Navigator.pop(ctx); ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Copied'))); },
              icon: const Icon(Icons.copy_rounded, size: 18), label: const Text('Copy', style: TextStyle(fontWeight: FontWeight.w700)))),
            if (canEdit) ...[
              const SizedBox(width: 10),
              Expanded(child: FilledButton.icon(onPressed: () { Navigator.pop(ctx); openForm(r); }, icon: const Icon(Icons.edit_outlined, size: 18), label: const Text('Edit'))),
            ],
          ]),
          if (!widget.readOnly && recordActions(cfg.id, r, widget.crm).isNotEmpty) ActionButtons(recordActions(cfg.id, r, widget.crm), context),
          if (canDecide && '${r[cfg.statusKey] ?? ''}'.toLowerCase() == 'pending') ...[
            const SizedBox(height: 10),
            Row(children: [
              for (final a in cfg.actions)
                Expanded(child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: FilledButton(
                    onPressed: () { Navigator.pop(ctx); r[a.key] = a.value; widget.crm.update(cfg.id, r, user: widget.who); },
                    child: Text(a.label),
                  ),
                )),
            ]),
          ],
        ]),
      ),
    );
  }

  bool _isMoney(Fld f) => f.type == FT.number && (cfg.amountKey == f.key || RegExp(r'payment|amount|value|price|salary').hasMatch(f.key));

  IconData _fieldIcon(Fld f) => switch (f.type) {
        FT.phone => Icons.phone_outlined,
        FT.email => Icons.alternate_email_rounded,
        FT.number => Icons.payments_outlined,
        FT.date => Icons.event_outlined,
        FT.multiline => Icons.notes_rounded,
        FT.select => Icons.label_outline_rounded,
        _ => Icons.short_text_rounded,
      };

  /// Call, WhatsApp and email buttons for the first phone and email on the record.
  List<Widget> _quickActions(Rec r) {
    String? first(FT t) {
      for (final f in cfg.fields) {
        if (f.type == t && '${r[f.key] ?? ''}'.trim().isNotEmpty) return '${r[f.key]}'.trim();
      }
      return null;
    }

    final phone = first(FT.phone), email = first(FT.email);
    if (phone == null && email == null) return const [];
    final digits = phone?.replaceAll(RegExp(r'[^\d+]'), '');
    Widget btn(IconData i, String label, Uri uri) => Expanded(
          child: Padding(
            padding: const EdgeInsets.only(right: 8),
            child: OutlinedButton.icon(
              style: OutlinedButton.styleFrom(minimumSize: const Size(0, 44), foregroundColor: ink, side: const BorderSide(color: hair), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))),
              onPressed: () {
                HapticFeedback.selectionClick();
                launchUrl(uri, mode: LaunchMode.externalApplication).catchError((_) => false);
              },
              icon: Icon(i, size: 17),
              label: Text(label, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
            ),
          ),
        );
    return [
      const SizedBox(height: 14),
      Row(children: [
        if (phone != null) btn(Icons.call_outlined, 'Call', Uri.parse('tel:$digits')),
        if (phone != null) btn(Icons.chat_outlined, 'WhatsApp', Uri.parse('https://wa.me/${digits!.replaceAll('+', '')}')),
        if (email != null) btn(Icons.mail_outline_rounded, 'Email', Uri.parse('mailto:$email')),
      ]),
    ];
  }

  Widget _meta(String k, String v) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Text('$k  ·  $v', style: const TextStyle(color: Colors.black45, fontSize: 12.5, fontWeight: FontWeight.w600)),
      );

  void openForm([Rec? rec]) {
    final server = api;
    final fields = [for (final f in cfg.fields) if (server?.form == null || server!.form!.contains(f.key)) f];
    final ctrls = {for (final f in cfg.fields) f.key: TextEditingController(text: '${rec?[f.key] ?? ''}')};
    // on the website an untouched dropdown must stay empty, not silently take the first choice
    List<String> opts(Fld f) => server?.options[f.key] ?? (f.optionsKey != null ? [if (server != null) '', ...?widget.dyn[f.optionsKey]] : f.options);
    final lk = widget.lockedKey ?? cfg.statusKey;
    final selects = {
      for (final f in cfg.fields.where((f) => f.type == FT.select))
        f.key: '${rec?[f.key] ?? ((widget.lockedStatus != null && f.key == lk) ? widget.lockedStatus : (opts(f).isEmpty ? '' : opts(f).first))}'
    };
    final formKey = GlobalKey<FormState>();
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, set) => Padding(
          padding: EdgeInsets.fromLTRB(20, 0, 20, MediaQuery.of(ctx).viewInsets.bottom + 20),
          child: Form(
            key: formKey,
            child: SingleChildScrollView(
              child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(rec == null ? 'New ${cfg.singular.toLowerCase()}' : 'Edit ${cfg.singular.toLowerCase()}', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
                const SizedBox(height: 14),
                for (final f in fields) ...[
                  if (f.type == FT.select)
                    DropdownButtonFormField<String>(
                      initialValue: (opts(f).contains(selects[f.key])) ? selects[f.key] : (opts(f).isEmpty ? null : opts(f).first),
                      isExpanded: true, decoration: InputDecoration(labelText: f.label),
                      items: [for (final o in opts(f)) DropdownMenuItem(value: o, child: Text(o))],
                      onChanged: (v) => set(() => selects[f.key] = v ?? ''),
                    )
                  else
                    TextFormField(
                      controller: ctrls[f.key],
                      maxLines: f.type == FT.multiline ? 3 : 1,
                      keyboardType: f.type == FT.number ? TextInputType.number : f.type == FT.phone ? TextInputType.phone : f.type == FT.email ? TextInputType.emailAddress : null,
                      decoration: InputDecoration(labelText: f.label),
                      validator: (f.required && server?.form == null) || (server?.need.contains(f.key) ?? false) || (server != null && f.required) ? (v) => (v == null || v.trim().isEmpty) ? 'Required' : null : null,
                    ),
                  const SizedBox(height: 10),
                ],
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: () {
                      if (!formKey.currentState!.validate()) return;
                      final out = rec ?? <String, dynamic>{};
                      for (final f in fields) {
                        if (f.type == FT.select) {
                          out[f.key] = selects[f.key];
                        } else if (f.type == FT.number) {
                          out[f.key] = num.tryParse(ctrls[f.key]!.text) ?? 0;
                        } else {
                          out[f.key] = ctrls[f.key]!.text.trim();
                        }
                      }
                      rec == null ? widget.crm.add(cfg.id, out, user: widget.who) : widget.crm.update(cfg.id, out, user: widget.who);
                      Navigator.pop(ctx);
                    },
                    child: Text(rec == null ? 'Save' : 'Save changes'),
                  ),
                ),
                if (rec != null && cfg.actions.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Row(children: [
                    for (final a in cfg.actions)
                      Expanded(child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                        child: OutlinedButton(
                          style: OutlinedButton.styleFrom(minimumSize: const Size(0, 50), foregroundColor: ink, side: const BorderSide(color: ink, width: 1.4), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16))),
                          onPressed: () { rec[a.key] = a.value; widget.crm.update(cfg.id, rec, user: widget.who); Navigator.pop(ctx); },
                          child: Text(a.label, style: const TextStyle(fontWeight: FontWeight.w700)),
                        ),
                      )),
                  ]),
                ],
              ]),
            ),
          ),
        ),
      ),
    );
  }

  bool get _canBoard => !widget.crm.isLive(cfg.id) && !viewOnly && widget.lockedStatus == null && cfg.statusKey != null && cfg.statusOptions.length > 1;

  String _sub(Rec r) => [for (final k in cfg.subKeys) if ('${r[k] ?? ''}'.isNotEmpty) '${r[k]}'].take(2).join(' · ');

  Widget _miniCard(Rec r, {double? width}) => Container(
        width: width,
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(color: card, borderRadius: BorderRadius.circular(16), border: Border.all(color: hair)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Avatar('${r[cfg.titleKey] ?? ''}', size: 32),
            const SizedBox(width: 10),
            Expanded(child: Text('${r[cfg.titleKey] ?? cfg.singular}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14))),
          ]),
          if (_sub(r).isNotEmpty) Padding(padding: const EdgeInsets.only(top: 6), child: Text(_sub(r), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.black54, fontSize: 12))),
          if (cfg.amountKey != null && '${r[cfg.amountKey] ?? ''}'.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 6), child: Text(money(_n(r[cfg.amountKey])), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14))),
        ]),
      );

  /// Columns by status. Hold a card and drop it on another column to change its status.
  Widget _boardView(List<Rec> l) {
    final key = cfg.statusKey!;
    final options = cfg.statusOptions;
    return SizedBox(
      height: math.max(360, MediaQuery.of(context).size.height - 330),
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: options.length,
        separatorBuilder: (_, __) => const SizedBox(width: 10),
        itemBuilder: (_, ci) {
          final st = options[ci];
          final rows = l.where((r) => r[key] == st).toList();
          return DragTarget<Rec>(
            onWillAcceptWithDetails: (d) => d.data[key] != st,
            onAcceptWithDetails: (d) {
              HapticFeedback.mediumImpact();
              d.data[key] = st;
              widget.crm.update(cfg.id, d.data, user: widget.who);
              ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Moved to $st')));
              setState(() {});
            },
            builder: (_, hover, __) => AnimatedContainer(
              duration: const Duration(milliseconds: 160),
              width: 250,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(color: hover.isNotEmpty ? butter.withValues(alpha: .6) : paper, borderRadius: BorderRadius.circular(20), border: Border.all(color: hover.isNotEmpty ? ink : hair, width: hover.isNotEmpty ? 1.6 : 1)),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(4, 2, 4, 10),
                  child: Row(children: [
                    Expanded(child: StatusChip(st)),
                    Text('${rows.length}', style: const TextStyle(fontWeight: FontWeight.w800, color: Colors.black54)),
                  ]),
                ),
                Expanded(child: rows.isEmpty
                    ? Center(child: Text(hover.isNotEmpty ? 'Drop here' : 'Nothing here', style: const TextStyle(color: Colors.black38, fontWeight: FontWeight.w600)))
                    : ListView(children: [
                        for (final r in rows)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: LongPressDraggable<Rec>(
                              data: r,
                              delay: const Duration(milliseconds: 220),
                              onDragStarted: () => HapticFeedback.mediumImpact(),
                              feedback: Material(color: Colors.transparent, child: Transform.rotate(angle: .03, child: _miniCard(r, width: 230))),
                              childWhenDragging: Opacity(opacity: .3, child: _miniCard(r)),
                              child: GestureDetector(onTap: () => openDetail(r), child: _miniCard(r)),
                            ),
                          ),
                      ])),
              ]),
            ),
          );
        },
      ),
    );
  }

  Widget _rowOf(Rec r, List<Rec> l) => FadeIn(index: l.indexOf(r), child: Dismissible(
            key: ValueKey(r['id']),
            direction: canDelete ? DismissDirection.endToStart : DismissDirection.none,
            confirmDismiss: api == null ? null : (_) async => await showDialog<bool>(
                  context: context,
                  builder: (ctx) => AlertDialog(
                    title: Text('Delete this ${cfg.singular.toLowerCase()}?'),
                    content: Text('“${r[cfg.titleKey] ?? ''}” will be deleted on the website too.'),
                    actions: [
                      TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
                      TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Delete')),
                    ],
                  ),
                ) == true,
            background: Container(
              alignment: Alignment.centerRight, padding: const EdgeInsets.only(right: 24), margin: const EdgeInsets.symmetric(vertical: 5),
              decoration: BoxDecoration(color: const Color(0xFFB83A2E), borderRadius: BorderRadius.circular(18)),
              child: const Icon(Icons.delete_outline, color: Colors.white),
            ),
            onDismissed: (_) {
              final live = api != null;
              widget.crm.remove(cfg.id, r);
              if (live) return;
              ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                content: const Text('Moved to Recycle Bin'),
                action: SnackBarAction(label: 'Undo', onPressed: () => widget.crm.restore(widget.crm.bin.first)),
              ));
            },
            child: Container(
              margin: const EdgeInsets.symmetric(vertical: 5),
              decoration: BoxDecoration(color: card, borderRadius: BorderRadius.circular(18), border: Border.all(color: hair)),
              child: Column(children: [
                InkWell(
                  borderRadius: BorderRadius.circular(18),
                  onTap: () => openDetail(r),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(12, 12, 14, 12),
                    child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Padding(padding: const EdgeInsets.only(right: 12), child: Avatar('${r[cfg.titleKey] ?? ''}')),
                      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text('${r[cfg.titleKey] ?? ''}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15, letterSpacing: -.2)),
                        const SizedBox(height: 3),
                        Text(cfg.subKeys.map((k) => '${r[k] ?? ''}').where((x) => x.isNotEmpty).map((x) => RegExp(r'^[\d\s()+\-]+$').hasMatch(x) ? x.replaceAll(' ', '\u00A0') : x).join('  ·  '), maxLines: 3, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.black54, fontSize: 12.5)),
                      ])),
                      const SizedBox(width: 10),
                      Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                        if (cfg.amountKey != null) Text(money(_n(r[cfg.amountKey])), style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15, letterSpacing: -.3)),
                        if (cfg.statusKey != null && '${r[cfg.statusKey] ?? ''}'.isNotEmpty) ...[const SizedBox(height: 6), StatusChip('${r[cfg.statusKey]}')],
                      ]),
                    ]),
                  ),
                ),
              ]),
            ),
          ));

  @override
  Widget build(BuildContext context) {
    final l = items;
    final all = widget.crm.list(cfg.id);
    final total = cfg.amountKey == null ? null : l.fold<num>(0, (a, r) => a + _n(r[cfg.amountKey]));
    final isViewrec = cfg.id == 'viewrec';
    final today = isViewrec ? all.where((r) => DateFormat('yyyy-MM-dd').format(DateTime.tryParse('${r['createdAt']}') ?? DateTime(2000)) == DateFormat('yyyy-MM-dd').format(DateTime.now())).length : 0;

    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: topBar(context, widget.title ?? cfg.title, actions: [
        if (moduleTools(cfg.id, widget.crm).isNotEmpty)
          PopupMenuButton<RecordAction>(
            icon: const Icon(Icons.more_vert),
            onSelected: (a) async {
              await a.run(context);
              if (mounted) setState(() {});
            },
            itemBuilder: (_) => [for (final a in moduleTools(cfg.id, widget.crm)) PopupMenuItem(value: a, child: Text(a.label))],
          ),
        if (_canBoard)
          IconButton(tooltip: board ? 'List view' : 'Board view: drag cards between statuses', icon: Icon(board ? Icons.view_agenda_outlined : Icons.view_kanban_outlined), onPressed: () => setState(() => board = !board)),
        IconButton(
          tooltip: 'Copy as CSV',
          icon: const Icon(Icons.file_download_outlined),
          onPressed: () => copyCsv(context, widget.title ?? cfg.title, [
            [for (final f in cfg.fields) f.label],
            for (final r in l) [for (final f in cfg.fields) r[f.key]],
          ]),
        ),
      ]),
      floatingActionButton: !canAdd ? null : FloatingActionButton.extended(
                onPressed: () {
          openForm();
        },
        icon: const Icon(Icons.add), label: Text('New ${cfg.singular.toLowerCase()}'),
      ),
      body: RefreshIndicator(color: brand, onRefresh: widget.onRefresh ?? () async { await widget.crm.pull(cfg.id, quiet: false); if (mounted) setState(() {}); }, child: ListView(physics: const AlwaysScrollableScrollPhysics(), padding: const EdgeInsets.fromLTRB(16, 0, 16, 140), children: [
        TextField(
          onChanged: (v) => setState(() => q = v),
          decoration: const InputDecoration(hintText: 'Search…', prefixIcon: Icon(Icons.search), isDense: true),
        ),
        if (!board && cfg.statusKey != null && widget.lockedStatus == null && statuses.isNotEmpty)
          SizedBox(
            height: 48,
            child: ListView(scrollDirection: Axis.horizontal, children: [
              Padding(padding: const EdgeInsets.only(right: 8, top: 8), child: ChoiceChip(label: const Text('All'), selected: filter == null, onSelected: (_) => setState(() => filter = null))),
              for (final s in statuses)
                Padding(padding: const EdgeInsets.only(right: 8, top: 8), child: ChoiceChip(label: Text(s), selected: filter == s, onSelected: (_) => setState(() => filter = filter == s ? null : s))),
            ]),
          ),
        if (widget.crm.denied[cfg.id] != null)
          Padding(padding: const EdgeInsets.only(top: 10), child: Text(widget.crm.denied[cfg.id]!, style: const TextStyle(fontWeight: FontWeight.w700)))
        else if (widget.crm.loading.contains(cfg.id))
          const Padding(padding: EdgeInsets.only(top: 10), child: LinearProgressIndicator(color: brand)),
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: Text(
            '${l.length} ${l.length == 1 ? cfg.singular.toLowerCase() : '${cfg.singular.toLowerCase()}s'}'
            '${total != null ? ' · ${cfg.id == 'team' ? 'goal ' : ''}${money(total)}' : ''}'
            '${isViewrec ? ' · $today/${widget.crm.rules['free_signups_per_day']} today' : ''}',
            style: const TextStyle(color: Colors.black54, fontWeight: FontWeight.w600),
          ),
        ),
        if (l.isEmpty && widget.crm.loading.contains(cfg.id)) const SkeletonList() else if (l.isEmpty) EmptyState(cfg.icon, cfg.emptyText),
        if (board && l.isNotEmpty) _boardView(l),
        if (!board && l.isNotEmpty)
          ReorderableListView(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            buildDefaultDragHandles: false,
            onReorderStart: (_) => HapticFeedback.mediumImpact(),
            proxyDecorator: (child, _, __) => Material(color: Colors.transparent, child: Transform.scale(scale: 1.02, child: child)),
            onReorderItem: viewOnly ? (_, __) {} : (o, n) {
              HapticFeedback.selectionClick();
              final visible = [for (final r in l) '${r['id']}'];
              visible.insert(n, visible.removeAt(o));
              final all = [for (final r in widget.crm.inManualOrder(cfg.id, widget.crm.list(cfg.id).toList())) '${r['id']}'];
              final slots = [for (var i = 0; i < all.length; i++) if (visible.contains(all[i])) i];
              for (var i = 0; i < slots.length; i++) { all[slots[i]] = visible[i]; }
              widget.crm.setManualOrder(cfg.id, all);
            },
            children: [
              for (var i = 0; i < l.length; i++)
                ReorderableDelayedDragStartListener(key: ValueKey('row${l[i]['id']}'), index: i, enabled: !viewOnly, child: _rowOf(l[i], l)),
            ],
          ),
      ])),
    );
  }
}
