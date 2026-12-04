import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'crm_store.dart';
import 'modules.dart';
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
  const ModuleScreen(this.crm, this.cfg, {this.title, this.lockedStatus, this.lockedKey, this.dyn = const {}, this.who = 'Admin', this.readOnly = false, super.key});
  @override
  State<ModuleScreen> createState() => _ModuleScreenState();
}

class _ModuleScreenState extends State<ModuleScreen> {
  String q = '';
  String? filter;

  ModuleConfig get cfg => widget.cfg;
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
    return l;
  }

  void openForm([Rec? rec]) {
    final ctrls = {for (final f in cfg.fields) f.key: TextEditingController(text: '${rec?[f.key] ?? ''}')};
    List<String> opts(Fld f) => f.optionsKey != null ? (widget.dyn[f.optionsKey] ?? const <String>[]) : f.options;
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
                for (final f in cfg.fields) ...[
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
                      validator: f.required ? (v) => (v == null || v.trim().isEmpty) ? 'Required' : null : null,
                    ),
                  const SizedBox(height: 10),
                ],
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: () {
                      if (!formKey.currentState!.validate()) return;
                      final out = rec ?? <String, dynamic>{};
                      for (final f in cfg.fields) {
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

  @override
  Widget build(BuildContext context) {
    final l = items;
    final all = widget.crm.list(cfg.id);
    final total = cfg.amountKey == null ? null : l.fold<num>(0, (a, r) => a + _n(r[cfg.amountKey]));
    final isViewrec = cfg.id == 'viewrec';
    final today = isViewrec ? all.where((r) => DateFormat('yyyy-MM-dd').format(DateTime.tryParse('${r['createdAt']}') ?? DateTime(2000)) == DateFormat('yyyy-MM-dd').format(DateTime.now())).length : 0;

    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: topBar(context, widget.title ?? cfg.title),
      floatingActionButton: widget.readOnly ? null : FloatingActionButton.extended(
                onPressed: () {
          openForm();
        },
        icon: const Icon(Icons.add), label: Text('New ${cfg.singular.toLowerCase()}'),
      ),
      body: ListView(padding: const EdgeInsets.fromLTRB(16, 0, 16, 140), children: [
        TextField(
          onChanged: (v) => setState(() => q = v),
          decoration: const InputDecoration(hintText: 'Search…', prefixIcon: Icon(Icons.search), isDense: true),
        ),
        if (cfg.statusKey != null && widget.lockedStatus == null && cfg.statusOptions.isNotEmpty)
          SizedBox(
            height: 48,
            child: ListView(scrollDirection: Axis.horizontal, children: [
              Padding(padding: const EdgeInsets.only(right: 8, top: 8), child: ChoiceChip(label: const Text('All'), selected: filter == null, onSelected: (_) => setState(() => filter = null))),
              for (final s in cfg.statusOptions)
                Padding(padding: const EdgeInsets.only(right: 8, top: 8), child: ChoiceChip(label: Text(s), selected: filter == s, onSelected: (_) => setState(() => filter = filter == s ? null : s))),
            ]),
          ),
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: Text(
            '${l.length} ${l.length == 1 ? cfg.singular.toLowerCase() : '${cfg.singular.toLowerCase()}s'}'
            '${total != null ? ' · ${cfg.id == 'team' ? 'goal ' : ''}${money(total)}' : ''}'
            '${isViewrec ? ' · $today/${widget.crm.rules['free_signups_per_day']} today' : ''}',
            style: const TextStyle(color: Colors.black54, fontWeight: FontWeight.w600),
          ),
        ),
        if (l.isEmpty) EmptyState(cfg.icon, cfg.emptyText),
        for (final r in l)
          Dismissible(
            key: ValueKey(r['id']),
            direction: widget.readOnly ? DismissDirection.none : DismissDirection.endToStart,
            background: Container(
              alignment: Alignment.centerRight, padding: const EdgeInsets.only(right: 24),
              color: const Color(0xFFB83A2E),
              child: const Icon(Icons.delete_outline, color: Colors.white),
            ),
            onDismissed: (_) {
              widget.crm.remove(cfg.id, r);
              ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                content: const Text('Moved to Recycle Bin'),
                action: SnackBarAction(label: 'Undo', onPressed: () => widget.crm.restore(widget.crm.bin.first)),
              ));
            },
            child: Container(
              color: paper,
              child: Column(children: [
                InkWell(
                  onTap: widget.readOnly ? null : () => openForm(r),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 2),
                    child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Container(width: 4, height: 40, margin: const EdgeInsets.only(right: 12, top: 2), decoration: BoxDecoration(color: cfg.statusKey != null && '${r[cfg.statusKey] ?? ''}'.isNotEmpty ? statusColor('${r[cfg.statusKey]}') : ink, borderRadius: BorderRadius.circular(4))),
                      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text('${r[cfg.titleKey] ?? ''}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15, letterSpacing: -.2)),
                        const SizedBox(height: 3),
                        Text(cfg.subKeys.map((k) => '${r[k] ?? ''}').where((x) => x.isNotEmpty).join('  ·  '), maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.black54, fontSize: 12.5)),
                      ])),
                      const SizedBox(width: 10),
                      Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                        if (cfg.amountKey != null) Text(money(_n(r[cfg.amountKey])), style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15, letterSpacing: -.3)),
                        if (cfg.statusKey != null && '${r[cfg.statusKey] ?? ''}'.isNotEmpty) ...[const SizedBox(height: 6), StatusChip('${r[cfg.statusKey]}')],
                      ]),
                    ]),
                  ),
                ),
                const Divider(),
              ]),
            ),
          ),
      ]),
    );
  }
}
