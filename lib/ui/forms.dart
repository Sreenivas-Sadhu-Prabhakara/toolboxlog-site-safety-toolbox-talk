import 'package:flutter/material.dart';

import '../domain/count.dart';
import '../domain/incident_rules.dart';
import '../domain/names.dart';
import '../domain/register.dart';
import 'app_scope.dart';
import 'common.dart';
import 'theme.dart';

/// Shared chrome for a form page: a titled scaffold with a scrolling body, so
/// the keyboard never pushes a field off the screen.
class _FormPage extends StatelessWidget {
  const _FormPage({required this.title, required this.children});
  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
          children: children,
        ),
      ),
    );
  }
}

Widget _gap([double h = 16]) => SizedBox(height: h);

void _saved(BuildContext context, String what) {
  ScaffoldMessenger.of(context)
    ..clearSnackBars()
    ..showSnackBar(SnackBar(content: Text('$what recorded in the register.')));
}

// ------------------------------------------------------------------- worker

class AddWorkerPage extends StatefulWidget {
  /// When [editId] is set, the save appends a correction for that worker id,
  /// keeping the id stable so attendance and PPE stay attached.
  const AddWorkerPage({
    this.editId,
    this.initialName = '',
    this.initialTrade = '',
    this.initialIdRef = '',
    super.key,
  });
  final String? editId;
  final String initialName;
  final String initialTrade;
  final String initialIdRef;

  @override
  State<AddWorkerPage> createState() => _AddWorkerPageState();
}

class _AddWorkerPageState extends State<AddWorkerPage> {
  late final _name = TextEditingController(text: widget.initialName);
  late final _trade = TextEditingController(text: widget.initialTrade);
  late final _idRef = TextEditingController(text: widget.initialIdRef);

  @override
  void dispose() {
    _name.dispose();
    _trade.dispose();
    _idRef.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final store = RegisterScope.of(context);
    final state = store.register.replay(DateTime.now());
    final otherNames = state.workers
        .where((w) => w.workerId != widget.editId)
        .map((w) => w.name);
    final hits = lookAlikes(_name.text, otherNames);
    final canSave = _name.text.trim().isNotEmpty;

    return _FormPage(
      title: widget.editId == null ? 'Add a worker' : 'Correct a worker',
      children: [
        TextField(
          controller: _name,
          decoration: const InputDecoration(labelText: 'Name (as written)'),
          textCapitalization: TextCapitalization.words,
          onChanged: (_) => setState(() {}),
        ),
        if (hits.isNotEmpty) ...[
          _gap(8),
          Card(
            color: AppTheme.draftInk.withValues(alpha: 0.12),
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Text(
                'Already on the roster under: ${hits.join(", ")}. '
                'Adding again makes a second worker — use that one instead if it '
                'is the same person.',
                style: const TextStyle(color: AppTheme.draftInk, fontSize: 14),
              ),
            ),
          ),
        ],
        _gap(),
        TextField(
          controller: _trade,
          decoration: const InputDecoration(labelText: 'Trade (optional)'),
        ),
        _gap(),
        TextField(
          controller: _idRef,
          decoration: const InputDecoration(
            labelText: 'Site ID / badge number (optional)',
          ),
        ),
        _gap(24),
        FilledButton(
          onPressed: canSave
              ? () async {
                  await store.add(
                    workerEvent(
                      workerId: widget.editId ?? store.newWorkerId(),
                      name: _name.text,
                      trade: _trade.text,
                      idRef: _idRef.text,
                    ),
                  );
                  if (context.mounted) {
                    _saved(context, 'Worker');
                    Navigator.pop(context);
                  }
                }
              : null,
          child: Text(widget.editId == null ? 'Add worker' : 'Save correction'),
        ),
      ],
    );
  }
}

// ------------------------------------------------------- picking a worker

class _WorkerDropdown extends StatelessWidget {
  const _WorkerDropdown({
    required this.workers,
    required this.value,
    required this.onChanged,
    this.label = 'Worker',
  });
  final List<Worker> workers;
  final String? value;
  final ValueChanged<String?> onChanged;
  final String label;

  @override
  Widget build(BuildContext context) {
    return DropdownButtonFormField<String>(
      initialValue: value,
      isExpanded: true,
      decoration: InputDecoration(labelText: label),
      items: [
        for (final w in workers)
          DropdownMenuItem<String>(
            value: w.workerId, // explicit value, never the label text
            child: Text(
              w.trade.isEmpty ? w.name : '${w.name} · ${w.trade}',
              overflow: TextOverflow.ellipsis,
            ),
          ),
      ],
      onChanged: onChanged,
    );
  }
}

Widget _noWorkersYet() => const EmptyNote(
  'Add a worker first — attendance, PPE and inductions attach to a worker on '
  'the roster, so the counts stay exact.',
);

// -------------------------------------------------------------- toolbox talk

class ToolboxTalkPage extends StatefulWidget {
  const ToolboxTalkPage({super.key});
  @override
  State<ToolboxTalkPage> createState() => _ToolboxTalkPageState();
}

class _ToolboxTalkPageState extends State<ToolboxTalkPage> {
  final _topic = TextEditingController();
  final _by = TextEditingController();
  final _evidence = TextEditingController();
  DateTime _held = DateTime.now();
  final _present = <String>{};

  @override
  void dispose() {
    _topic.dispose();
    _by.dispose();
    _evidence.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final store = RegisterScope.of(context);
    final workers = store.register.replay(DateTime.now()).workers;
    final canSave =
        _topic.text.trim().isNotEmpty &&
        _by.text.trim().isNotEmpty &&
        _present.isNotEmpty;

    return _FormPage(
      title: 'Toolbox talk',
      children: [
        ListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Held on'),
          subtitle: Text(fmtDate(_held)),
          trailing: const Icon(Icons.calendar_today_outlined),
          onTap: () async {
            final d = await pickDate(context, initial: _held);
            if (d != null) setState(() => _held = d);
          },
        ),
        _gap(8),
        TextField(
          controller: _topic,
          decoration: const InputDecoration(labelText: 'Topic'),
          onChanged: (_) => setState(() {}),
        ),
        _gap(),
        TextField(
          controller: _by,
          decoration: const InputDecoration(labelText: 'Conducted by'),
          onChanged: (_) => setState(() {}),
        ),
        _gap(),
        const SectionTitle('Attendance'),
        if (workers.isEmpty)
          _noWorkersYet()
        else
          ...workers.map(
            (w) => CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              value: _present.contains(w.workerId),
              title: Text(w.name),
              subtitle: w.trade.isEmpty ? null : Text(w.trade),
              onChanged: (v) => setState(() {
                if (v == true) {
                  _present.add(w.workerId);
                } else {
                  _present.remove(w.workerId);
                }
              }),
            ),
          ),
        _gap(),
        TextField(
          controller: _evidence,
          decoration: const InputDecoration(
            labelText: 'Evidence note (e.g. "thumbprint sheet filed")',
          ),
        ),
        _gap(24),
        FilledButton(
          onPressed: canSave
              ? () async {
                  await store.add(
                    toolboxTalkEvent(
                      heldOn: _held,
                      topic: _topic.text,
                      conductedBy: _by.text,
                      attendeeIds: _present.toList(),
                      evidenceNote: _evidence.text,
                    ),
                  );
                  if (context.mounted) {
                    _saved(context, 'Toolbox talk');
                    Navigator.pop(context);
                  }
                }
              : null,
          child: const Text('Record talk'),
        ),
      ],
    );
  }
}

// --------------------------------------------------------------------- PPE

class PpeIssuePage extends StatefulWidget {
  const PpeIssuePage({super.key});
  @override
  State<PpeIssuePage> createState() => _PpeIssuePageState();
}

class _PpeIssuePageState extends State<PpeIssuePage> {
  final _item = TextEditingController();
  final _qty = TextEditingController(text: '1');
  String? _worker;
  DateTime _on = DateTime.now();

  @override
  void dispose() {
    _item.dispose();
    _qty.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final store = RegisterScope.of(context);
    final workers = store.register.replay(DateTime.now()).workers;
    final parsed = parseCount(_qty.text);
    final qtyError = parsed is CountError ? parsed.message : null;
    final canSave =
        _worker != null && _item.text.trim().isNotEmpty && parsed is int;

    return _FormPage(
      title: 'Issue PPE',
      children: [
        if (workers.isEmpty) _noWorkersYet(),
        if (workers.isNotEmpty) ...[
          _WorkerDropdown(
            workers: workers,
            value: _worker,
            onChanged: (v) => setState(() => _worker = v),
            label: 'Issued to',
          ),
          _gap(),
          TextField(
            controller: _item,
            decoration: const InputDecoration(
              labelText: 'Item (e.g. Hard hat, Safety boots, Harness)',
            ),
            onChanged: (_) => setState(() {}),
          ),
          _gap(),
          TextField(
            controller: _qty,
            keyboardType: TextInputType.number,
            decoration: InputDecoration(
              labelText: 'Quantity (pieces)',
              errorText: qtyError,
            ),
            onChanged: (_) => setState(() {}),
          ),
          _gap(8),
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Issued on'),
            subtitle: Text(fmtDate(_on)),
            trailing: const Icon(Icons.calendar_today_outlined),
            onTap: () async {
              final d = await pickDate(context, initial: _on);
              if (d != null) setState(() => _on = d);
            },
          ),
          _gap(24),
          FilledButton(
            onPressed: canSave
                ? () async {
                    await store.add(
                      ppeIssueEvent(
                        workerId: _worker!,
                        item: _item.text,
                        quantity: parsed,
                        issuedOn: _on,
                      ),
                    );
                    if (context.mounted) {
                      _saved(context, 'PPE issue');
                      Navigator.pop(context);
                    }
                  }
                : null,
            child: const Text('Record issue'),
          ),
        ],
      ],
    );
  }
}

// --------------------------------------------------------------- induction

class InductionPage extends StatefulWidget {
  const InductionPage({super.key});
  @override
  State<InductionPage> createState() => _InductionPageState();
}

class _InductionPageState extends State<InductionPage> {
  final _by = TextEditingController();
  final _topics = TextEditingController();
  String? _worker;
  DateTime _on = DateTime.now();

  @override
  void dispose() {
    _by.dispose();
    _topics.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final store = RegisterScope.of(context);
    final workers = store.register.replay(DateTime.now()).workers;
    final canSave = _worker != null && _by.text.trim().isNotEmpty;

    return _FormPage(
      title: 'Safety induction',
      children: [
        if (workers.isEmpty) _noWorkersYet(),
        if (workers.isNotEmpty) ...[
          _WorkerDropdown(
            workers: workers,
            value: _worker,
            onChanged: (v) => setState(() => _worker = v),
            label: 'Worker inducted',
          ),
          _gap(8),
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Inducted on'),
            subtitle: Text(fmtDate(_on)),
            trailing: const Icon(Icons.calendar_today_outlined),
            onTap: () async {
              final d = await pickDate(context, initial: _on);
              if (d != null) setState(() => _on = d);
            },
          ),
          _gap(8),
          TextField(
            controller: _by,
            decoration: const InputDecoration(labelText: 'Conducted by'),
            onChanged: (_) => setState(() {}),
          ),
          _gap(),
          TextField(
            controller: _topics,
            maxLines: 3,
            decoration: const InputDecoration(
              labelText: 'Topics covered (optional)',
            ),
          ),
          _gap(24),
          FilledButton(
            onPressed: canSave
                ? () async {
                    await store.add(
                      inductionEvent(
                        workerId: _worker!,
                        inductedOn: _on,
                        conductedBy: _by.text,
                        topics: _topics.text,
                      ),
                    );
                    if (context.mounted) {
                      _saved(context, 'Induction');
                      Navigator.pop(context);
                    }
                  }
                : null,
            child: const Text('Record induction'),
          ),
        ],
      ],
    );
  }
}

// --------------------------------------------------------------- near-miss

class NearMissPage extends StatefulWidget {
  const NearMissPage({super.key});
  @override
  State<NearMissPage> createState() => _NearMissPageState();
}

class _NearMissPageState extends State<NearMissPage> {
  final _desc = TextEditingController();
  final _loc = TextEditingController();
  final _by = TextEditingController();
  DateTime _at = DateTime.now();

  @override
  void dispose() {
    _desc.dispose();
    _loc.dispose();
    _by.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final store = RegisterScope.of(context);
    final canSave = _desc.text.trim().isNotEmpty;

    return _FormPage(
      title: 'Near-miss',
      children: [
        ListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('When it happened'),
          subtitle: Text(fmtDateTime(_at)),
          trailing: const Icon(Icons.schedule_outlined),
          onTap: () async {
            final d = await pickDateTime(context, initial: _at);
            if (d != null) setState(() => _at = d);
          },
        ),
        _gap(8),
        TextField(
          controller: _desc,
          maxLines: 3,
          decoration: const InputDecoration(labelText: 'What happened'),
          onChanged: (_) => setState(() {}),
        ),
        _gap(),
        TextField(
          controller: _loc,
          decoration: const InputDecoration(labelText: 'Location (optional)'),
        ),
        _gap(),
        TextField(
          controller: _by,
          decoration: const InputDecoration(
            labelText: 'Reported by (optional)',
          ),
        ),
        _gap(24),
        FilledButton(
          onPressed: canSave
              ? () async {
                  await store.add(
                    nearMissEvent(
                      occurredAt: _at,
                      description: _desc.text,
                      location: _loc.text,
                      reportedBy: _by.text,
                    ),
                  );
                  if (context.mounted) {
                    _saved(context, 'Near-miss');
                    Navigator.pop(context);
                  }
                }
              : null,
          child: const Text('Record near-miss'),
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------- incident

class IncidentPage extends StatefulWidget {
  const IncidentPage({super.key});
  @override
  State<IncidentPage> createState() => _IncidentPageState();
}

class _IncidentPageState extends State<IncidentPage> {
  final _desc = TextEditingController();
  final _loc = TextEditingController();
  IncidentCategory _category = IncidentCategory.dangerousOccurrence;
  DateTime _at = DateTime.now();

  @override
  void dispose() {
    _desc.dispose();
    _loc.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final store = RegisterScope.of(context);
    final jur = store.register.jurisdiction;
    final rule = store.register.params.ruleFor(jur, _category);
    final scheme = Theme.of(context).colorScheme;
    final canSave = _desc.text.trim().isNotEmpty;

    return _FormPage(
      title: 'Log an incident',
      children: [
        Text(
          'Jurisdiction: ${jur.label}',
          style: TextStyle(color: scheme.onSurfaceVariant),
        ),
        _gap(8),
        DropdownButtonFormField<IncidentCategory>(
          initialValue: _category,
          isExpanded: true,
          decoration: const InputDecoration(labelText: 'Category'),
          items: [
            for (final c in IncidentCategory.values)
              DropdownMenuItem<IncidentCategory>(
                value: c,
                child: Text(c.label, overflow: TextOverflow.ellipsis),
              ),
          ],
          onChanged: (v) => setState(() => _category = v ?? _category),
        ),
        _gap(8),
        // The rule that will be used, shown BEFORE saving, with its source and a
        // DRAFT warning when it is unverified. Snapshotted into the entry.
        Card(
          color: (rule.verified ? AppTheme.okInk : AppTheme.draftInk)
              .withValues(alpha: 0.10),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    StatusChip(
                      text: rule.verified
                          ? 'verified rule'
                          : 'DRAFT — check rule',
                      color: rule.verified ? AppTheme.okInk : AppTheme.draftInk,
                    ),
                  ],
                ),
                _gap(8),
                Text(rule.text, style: const TextStyle(fontSize: 14)),
                if (rule.source.isNotEmpty) ...[
                  _gap(6),
                  Text(
                    'Source: ${rule.source}\nchecked ${rule.sourceDate}',
                    style: TextStyle(
                      fontSize: 12,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
        _gap(),
        ListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('When it happened'),
          subtitle: Text(fmtDateTime(_at)),
          trailing: const Icon(Icons.schedule_outlined),
          onTap: () async {
            final d = await pickDateTime(context, initial: _at);
            if (d != null) setState(() => _at = d);
          },
        ),
        _gap(8),
        TextField(
          controller: _desc,
          maxLines: 3,
          decoration: const InputDecoration(labelText: 'What happened'),
          onChanged: (_) => setState(() {}),
        ),
        _gap(),
        TextField(
          controller: _loc,
          decoration: const InputDecoration(labelText: 'Location (optional)'),
        ),
        _gap(24),
        FilledButton(
          onPressed: canSave
              ? () async {
                  await store.add(
                    incidentEvent(
                      occurredAt: _at,
                      category: _category,
                      description: _desc.text,
                      jurisdiction: jur,
                      ruleSnapshot: rule,
                      location: _loc.text,
                    ),
                  );
                  if (context.mounted) {
                    _saved(context, 'Incident');
                    Navigator.pop(context);
                  }
                }
              : null,
          child: const Text('Log incident'),
        ),
      ],
    );
  }
}

// ---------------------------------------------------- report an incident

class ReportIncidentPage extends StatefulWidget {
  const ReportIncidentPage({required this.incidentIndex, super.key});
  final int incidentIndex;

  @override
  State<ReportIncidentPage> createState() => _ReportIncidentPageState();
}

class _ReportIncidentPageState extends State<ReportIncidentPage> {
  final _form = TextEditingController();
  final _note = TextEditingController();
  DateTime _at = DateTime.now();

  @override
  void dispose() {
    _form.dispose();
    _note.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final store = RegisterScope.of(context);
    return _FormPage(
      title: 'Record a report',
      children: [
        const Text(
          'Recording that you reported this incident to the authority. This '
          'app does not file anything itself — report through the official '
          'channel, then record it here.',
        ),
        _gap(),
        ListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Reported at'),
          subtitle: Text(fmtDateTime(_at)),
          trailing: const Icon(Icons.schedule_outlined),
          onTap: () async {
            final d = await pickDateTime(context, initial: _at);
            if (d != null) setState(() => _at = d);
          },
        ),
        _gap(8),
        TextField(
          controller: _form,
          decoration: const InputDecoration(
            labelText: 'Form / reference number (optional)',
          ),
        ),
        _gap(),
        TextField(
          controller: _note,
          decoration: const InputDecoration(labelText: 'Note (optional)'),
        ),
        _gap(24),
        FilledButton(
          onPressed: () async {
            await store.add(
              incidentReportEvent(
                incidentIndex: widget.incidentIndex,
                reportedAt: _at,
                formRef: _form.text,
                note: _note.text,
              ),
            );
            if (context.mounted) {
              _saved(context, 'Report');
              Navigator.pop(context);
            }
          },
          child: const Text('Record report'),
        ),
      ],
    );
  }
}
