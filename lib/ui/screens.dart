import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data/register_store.dart';
import '../domain/cshp.dart';
import '../domain/incident_rules.dart';
import '../domain/register.dart';
import 'app_scope.dart';
import 'common.dart';
import 'forms.dart';
import 'theme.dart';

Future<void> _push(BuildContext context, Widget page) =>
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));

// =========================================================== Overview

class OverviewScreen extends StatelessWidget {
  const OverviewScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final store = RegisterScope.of(context);
    final now = DateTime.now();
    final summary = SafetySummary.of(store.register, now);
    final scheme = Theme.of(context).colorScheme;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
      children: [
        if (store.isDamaged) _DamagedBanner(store: store),
        if (!store.isPersistent)
          const _Banner(
            color: AppTheme.draftInk,
            text:
                'This device would not give the app storage. The register '
                'works but cannot be kept — copy the file out before closing.',
          ),
        _IntegrityBanner(intact: summary.chainIntact),
        _gap(),
        Text(
          store.register.projectName.isEmpty
              ? 'Unnamed project'
              : store.register.projectName,
          style: Theme.of(context).textTheme.headlineMedium,
        ),
        Text(
          store.register.jurisdiction.label,
          style: TextStyle(color: scheme.onSurfaceVariant),
        ),
        _gap(),
        if (summary.isEmpty)
          const EmptyNote(
            'Nothing recorded yet. This is not evidence of a safe site — it '
            'means the register is empty. Start by adding your workers.',
          )
        else
          _SummaryGrid(summary: summary),
        _gap(8),
        const SectionTitle('Record'),
        _ActionTile(
          icon: Icons.groups_outlined,
          label: 'Toolbox talk',
          onTap: () => _push(context, const ToolboxTalkPage()),
        ),
        _ActionTile(
          icon: Icons.shield_outlined,
          label: 'Issue PPE',
          onTap: () => _push(context, const PpeIssuePage()),
        ),
        _ActionTile(
          icon: Icons.school_outlined,
          label: 'Safety induction',
          onTap: () => _push(context, const InductionPage()),
        ),
        _ActionTile(
          icon: Icons.report_gmailerrorred_outlined,
          label: 'Near-miss',
          onTap: () => _push(context, const NearMissPage()),
        ),
      ],
    );
  }
}

class _SummaryGrid extends StatelessWidget {
  const _SummaryGrid({required this.summary});
  final SafetySummary summary;

  @override
  Widget build(BuildContext context) {
    final tiles = <Widget>[
      _stat('Workers', '${summary.workers}'),
      _stat('Toolbox talks', '${summary.talks}'),
      _stat('PPE issues', '${summary.ppeIssues}'),
      _stat('Inductions', '${summary.inductions}'),
      _stat('Near-misses', '${summary.nearMisses}'),
      _stat('Incidents', '${summary.incidents}'),
    ];
    return Column(
      children: [
        // Two per row, stacked label-over-number, so nothing is clipped on a
        // narrow phone.
        for (var i = 0; i < tiles.length; i += 2)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Row(
              children: [
                Expanded(child: tiles[i]),
                const SizedBox(width: 12),
                Expanded(
                  child: i + 1 < tiles.length ? tiles[i + 1] : const SizedBox(),
                ),
              ],
            ),
          ),
        if (summary.incidents > 0) _IncidentTallies(summary: summary),
      ],
    );
  }

  Widget _stat(String label, String value) => Builder(
    builder: (context) {
      final scheme = Theme.of(context).colorScheme;
      return Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: scheme.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: TextStyle(fontSize: 14, color: scheme.onSurfaceVariant),
            ),
            const SizedBox(height: 6),
            Text(
              value,
              style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w700),
            ),
          ],
        ),
      );
    },
  );
}

class _IncidentTallies extends StatelessWidget {
  const _IncidentTallies({required this.summary});
  final SafetySummary summary;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        if (summary.incidentsOverdue > 0)
          StatusChip(
            text: '${summary.incidentsOverdue} overdue',
            color: AppTheme.alertInk,
          ),
        if (summary.incidentsReported > 0)
          StatusChip(
            text: '${summary.incidentsReported} reported',
            color: AppTheme.okInk,
          ),
        if (summary.incidentsDraft > 0)
          StatusChip(
            text: '${summary.incidentsDraft} need a rule (DRAFT)',
            color: AppTheme.draftInk,
          ),
      ],
    );
  }
}

class _ActionTile extends StatelessWidget {
  const _ActionTile({
    required this.icon,
    required this.label,
    required this.onTap,
  });
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: ListTile(
        leading: Icon(icon),
        title: Text(label),
        trailing: const Icon(Icons.chevron_right),
        onTap: onTap,
      ),
    );
  }
}

// =========================================================== Workers

class WorkersScreen extends StatelessWidget {
  const WorkersScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final store = RegisterScope.of(context);
    final workers = store.register.replay(DateTime.now()).workers;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
      children: [
        FilledButton.icon(
          onPressed: store.isDamaged
              ? null
              : () => _push(context, const AddWorkerPage()),
          icon: const Icon(Icons.person_add_alt_1),
          label: const Text('Add a worker'),
        ),
        _gap(),
        if (workers.isEmpty)
          const EmptyNote('No workers on the roster yet.')
        else
          ...workers.map(
            (w) => Card(
              child: ListTile(
                title: Text(w.name),
                subtitle: Text(
                  [
                    if (w.trade.isNotEmpty) w.trade,
                    if (w.idRef.isNotEmpty) 'ID ${w.idRef}',
                  ].join(' · '),
                ),
                trailing: const Icon(Icons.edit_outlined),
                onTap: () => _push(
                  context,
                  AddWorkerPage(
                    editId: w.workerId,
                    initialName: w.name,
                    initialTrade: w.trade,
                    initialIdRef: w.idRef,
                  ),
                ),
              ),
            ),
          ),
        _gap(),
        Text(
          'A correction keeps the worker\'s place in the register: the old '
          'details stay in the log, the new ones apply from now.',
          style: TextStyle(
            color: Theme.of(context).colorScheme.onSurfaceVariant,
            fontSize: 13,
          ),
        ),
      ],
    );
  }
}

// =========================================================== Incidents

class IncidentsScreen extends StatelessWidget {
  const IncidentsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final store = RegisterScope.of(context);
    final now = DateTime.now();
    final state = store.register.replay(now);
    final scheme = Theme.of(context).colorScheme;
    final incidents = [...state.incidents]
      ..sort((a, b) => b.occurredAt.compareTo(a.occurredAt));
    final nearMisses = [...state.nearMisses]
      ..sort((a, b) => b.occurredAt.compareTo(a.occurredAt));

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
      children: [
        FilledButton.icon(
          onPressed: store.isDamaged
              ? null
              : () => _push(context, const IncidentPage()),
          icon: const Icon(Icons.add_alert_outlined),
          label: const Text('Log an incident'),
        ),
        _gap(),
        const SectionTitle('Incidents'),
        if (incidents.isEmpty)
          const EmptyNote(
            'No incidents recorded. This is not a statement that none '
            'occurred — only that none has been logged here.',
          )
        else
          ...incidents.map(
            (i) => _IncidentCard(
              incident: i,
              assessment: state.assess(i),
              state: state,
            ),
          ),
        _gap(),
        const SectionTitle('Near-misses'),
        if (nearMisses.isEmpty)
          const EmptyNote('No near-misses recorded yet.')
        else
          ...nearMisses.map(
            (n) => Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      fmtDateTime(n.occurredAt),
                      style: TextStyle(color: scheme.onSurfaceVariant),
                    ),
                    const SizedBox(height: 4),
                    Text(n.description),
                    if (n.location.isNotEmpty)
                      Text(
                        'at ${n.location}',
                        style: TextStyle(color: scheme.onSurfaceVariant),
                      ),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _IncidentCard extends StatelessWidget {
  const _IncidentCard({
    required this.incident,
    required this.assessment,
    required this.state,
  });
  final Incident incident;
  final DeadlineAssessment assessment;
  final RegisterState state;

  @override
  Widget build(BuildContext context) {
    final store = RegisterScope.of(context);
    final scheme = Theme.of(context).colorScheme;
    final s = statusLabel(assessment, scheme);
    final report = state.earliestReport(incident.entryIndex);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                StatusChip(text: s.label, color: s.color),
                if (assessment.draft)
                  const StatusChip(text: 'DRAFT', color: AppTheme.draftInk),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              '${incident.category.label} · ${fmtDateTime(incident.occurredAt)}',
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 4),
            Text(incident.description),
            if (incident.location.isNotEmpty)
              Text(
                'at ${incident.location}',
                style: TextStyle(color: scheme.onSurfaceVariant),
              ),
            const SizedBox(height: 8),
            Text(
              'Rule: ${assessment.rule.text}',
              style: TextStyle(fontSize: 13, color: scheme.onSurfaceVariant),
            ),
            if (report != null) ...[
              const SizedBox(height: 8),
              Text(
                'Reported ${fmtDateTime(report.reportedAt)}'
                '${report.formRef.isEmpty ? '' : ' · ${report.formRef}'}',
                style: const TextStyle(
                  color: AppTheme.okInk,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ] else ...[
              const SizedBox(height: 8),
              OutlinedButton.icon(
                onPressed: store.isDamaged
                    ? null
                    : () => _push(
                        context,
                        ReportIncidentPage(incidentIndex: incident.entryIndex),
                      ),
                icon: const Icon(Icons.assignment_turned_in_outlined),
                label: const Text('Record a report'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

// =========================================================== CSHP file

class FileScreen extends StatelessWidget {
  const FileScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final store = RegisterScope.of(context);
    final text = compileCshp(store.register, DateTime.now());

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
      children: [
        FilledButton.icon(
          onPressed: () async {
            await Clipboard.setData(ClipboardData(text: text));
            if (context.mounted) {
              ScaffoldMessenger.of(context)
                ..clearSnackBars()
                ..showSnackBar(
                  const SnackBar(
                    content: Text('CSHP working file copied to the clipboard.'),
                  ),
                );
            }
          },
          icon: const Icon(Icons.copy_all_outlined),
          label: const Text('Copy the file'),
        ),
        _gap(),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: SelectionArea(
              child: Text(
                text,
                style: const TextStyle(
                  fontFamily: 'monospace',
                  fontSize: 12,
                  height: 1.4,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

// =========================================================== Settings

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});
  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  late final TextEditingController _project = TextEditingController(
    text: RegisterScope.of(context).register.projectName,
  );

  @override
  void dispose() {
    _project.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final store = RegisterScope.of(context);
    final scheme = Theme.of(context).colorScheme;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
      children: [
        const SectionTitle('Project'),
        TextField(
          controller: _project,
          decoration: const InputDecoration(labelText: 'Project name'),
          onSubmitted: store.setProjectName,
          onTapOutside: (_) => store.setProjectName(_project.text),
        ),
        _gap(),
        DropdownButtonFormField<Jurisdiction>(
          initialValue: store.register.jurisdiction,
          isExpanded: true,
          decoration: const InputDecoration(labelText: 'Jurisdiction'),
          items: [
            for (final j in Jurisdiction.values)
              DropdownMenuItem<Jurisdiction>(
                value: j,
                child: Text(j.label, overflow: TextOverflow.ellipsis),
              ),
          ],
          onChanged: (j) {
            if (j != null) store.setJurisdiction(j);
          },
        ),
        _gap(),
        const SectionTitle('Incident notice deadlines'),
        Text(
          'These are editable parameters, not fixed law. India values are '
          'seeded from the OSH (Central) Rules, 2026; your State may differ. '
          'The Philippines values are left unset because DO 252-25 could not be '
          'confirmed — look them up and enter them. Changing a value here does '
          'NOT change the deadline of an incident already logged.',
          style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 13),
        ),
        _gap(8),
        ...IncidentCategory.values.map(
          (c) =>
              _RuleTile(jurisdiction: store.register.jurisdiction, category: c),
        ),
        _gap(),
        const SectionTitle('What this app does NOT do'),
        const _DoesNotDo(),
        _gap(),
        const SectionTitle('Data'),
        OutlinedButton.icon(
          onPressed: () => _confirmDelete(context, store),
          icon: const Icon(Icons.delete_outline, color: AppTheme.alertInk),
          label: const Text(
            'Delete all data on this device',
            style: TextStyle(color: AppTheme.alertInk),
          ),
        ),
        _gap(8),
        Text(
          'Part of Open MSME — open-source tools for MSMEs in India and the '
          'Philippines.',
          style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 13),
        ),
      ],
    );
  }

  Future<void> _confirmDelete(BuildContext context, RegisterStore store) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Delete everything?'),
        content: const Text(
          'This erases the whole register on this device. There is no backup '
          'and no undo. Copy the CSHP file out first if you need it.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (ok == true) {
      await store.startFresh();
      _project.text = '';
    }
  }
}

class _RuleTile extends StatelessWidget {
  const _RuleTile({required this.jurisdiction, required this.category});
  final Jurisdiction jurisdiction;
  final IncidentCategory category;

  @override
  Widget build(BuildContext context) {
    final store = RegisterScope.of(context);
    final rule = store.register.params.ruleFor(jurisdiction, category);
    final scheme = Theme.of(context).colorScheme;
    return Card(
      child: ListTile(
        title: Text(category.label),
        subtitle: Text(
          _summary(rule),
          style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 13),
        ),
        trailing: StatusChip(
          text: rule.verified ? 'verified' : 'DRAFT',
          color: rule.verified ? AppTheme.okInk : AppTheme.draftInk,
        ),
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) =>
                RuleEditPage(jurisdiction: jurisdiction, category: category),
          ),
        ),
      ),
    );
  }

  String _summary(DeadlineRule rule) {
    switch (rule.kind) {
      case DeadlineKind.immediate:
        return 'Report immediately.';
      case DeadlineKind.offsetHours:
        return 'Within ${rule.hours} hours of the event.';
      case DeadlineKind.none:
        return 'No notice deadline set.';
      case DeadlineKind.unset:
        return 'Not set — look up the rule.';
    }
  }
}

class RuleEditPage extends StatefulWidget {
  const RuleEditPage({
    required this.jurisdiction,
    required this.category,
    super.key,
  });
  final Jurisdiction jurisdiction;
  final IncidentCategory category;

  @override
  State<RuleEditPage> createState() => _RuleEditPageState();
}

class _RuleEditPageState extends State<RuleEditPage> {
  late DeadlineRule _rule;
  late final TextEditingController _hours;
  late final TextEditingController _text;
  late final TextEditingController _source;

  @override
  void initState() {
    super.initState();
    _rule = RegisterScope.of(
      context,
    ).register.params.ruleFor(widget.jurisdiction, widget.category);
    _hours = TextEditingController(text: _rule.hours?.toString() ?? '');
    _text = TextEditingController(text: _rule.text);
    _source = TextEditingController(text: _rule.source);
  }

  @override
  void dispose() {
    _hours.dispose();
    _text.dispose();
    _source.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final store = RegisterScope.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(widget.category.label)),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
          children: [
            DropdownButtonFormField<DeadlineKind>(
              initialValue: _rule.kind,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Deadline type'),
              items: const [
                DropdownMenuItem(
                  value: DeadlineKind.immediate,
                  child: Text('Immediate'),
                ),
                DropdownMenuItem(
                  value: DeadlineKind.offsetHours,
                  child: Text('Within N hours'),
                ),
                DropdownMenuItem(
                  value: DeadlineKind.none,
                  child: Text('No deadline'),
                ),
                DropdownMenuItem(
                  value: DeadlineKind.unset,
                  child: Text('Not set / unknown'),
                ),
              ],
              onChanged: (k) => setState(() => _rule = _rule.copyWith(kind: k)),
            ),
            if (_rule.kind == DeadlineKind.offsetHours) ...[
              _gap(),
              TextField(
                controller: _hours,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Hours after the event',
                ),
              ),
            ],
            _gap(),
            TextField(
              controller: _text,
              maxLines: 3,
              decoration: const InputDecoration(labelText: 'Rule text'),
            ),
            _gap(),
            TextField(
              controller: _source,
              decoration: const InputDecoration(
                labelText: 'Source (URL or citation)',
              ),
            ),
            _gap(),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              value: _rule.verified,
              title: const Text('I checked this against the source'),
              subtitle: const Text(
                'Off = shown as DRAFT and never judged as "on time".',
              ),
              onChanged: (v) =>
                  setState(() => _rule = _rule.copyWith(verified: v)),
            ),
            _gap(24),
            FilledButton(
              onPressed: () async {
                final hours = int.tryParse(_hours.text.trim());
                if (_rule.kind == DeadlineKind.offsetHours &&
                    (hours == null || hours <= 0)) {
                  ScaffoldMessenger.of(context)
                    ..clearSnackBars()
                    ..showSnackBar(
                      const SnackBar(
                        content: Text(
                          'Enter the number of hours as a whole number, '
                          '1 or more.',
                        ),
                      ),
                    );
                  return;
                }
                final next = _rule.copyWith(
                  hours: _rule.kind == DeadlineKind.offsetHours ? hours : null,
                  clearHours: _rule.kind != DeadlineKind.offsetHours,
                  text: _text.text.trim(),
                  source: _source.text.trim(),
                  sourceDate: fmtDate(DateTime.now()),
                );
                await store.setRule(widget.jurisdiction, widget.category, next);
                if (context.mounted) Navigator.pop(context);
              },
              child: const Text('Save rule'),
            ),
          ],
        ),
      ),
    );
  }
}

class _DoesNotDo extends StatelessWidget {
  const _DoesNotDo();
  @override
  Widget build(BuildContext context) {
    const points = [
      'It does not capture photos, thumbprints or GPS. Attendance is recorded '
          'by name from the roster; keep your signed or thumbprinted paper '
          'sheets as the biometric evidence and note where they are filed.',
      'It does not sync between devices and has no server. The register lives '
          'on this one device.',
      'It does not file anything with any authority. It prepares your record; '
          'you report through the official channel yourself.',
      'It does not decide that you are compliant. It shows the rule and the '
          'deadline; the judgement and the filing are yours.',
    ];
    final scheme = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final p in points)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('•  '),
                Expanded(
                  child: Text(
                    p,
                    style: TextStyle(
                      color: scheme.onSurfaceVariant,
                      fontSize: 14,
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

// =========================================================== banners

class _Banner extends StatelessWidget {
  const _Banner({required this.color, required this.text});
  final Color color;
  final String text;
  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.4)),
      ),
      child: Text(
        text,
        style: TextStyle(color: color, fontWeight: FontWeight.w600),
      ),
    );
  }
}

class _IntegrityBanner extends StatelessWidget {
  const _IntegrityBanner({required this.intact});
  final bool intact;
  @override
  Widget build(BuildContext context) {
    if (intact) {
      return const _Banner(
        color: AppTheme.okInk,
        text: 'Register verified — every entry matches its hash chain.',
      );
    }
    return const _Banner(
      color: AppTheme.alertInk,
      text:
          'WARNING: the register does not verify. An entry was changed '
          'after it was recorded. Do not rely on this register until the '
          'change is explained.',
    );
  }
}

class _DamagedBanner extends StatelessWidget {
  const _DamagedBanner({required this.store});
  final RegisterStore store;
  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        _Banner(color: AppTheme.alertInk, text: store.damagedMessage!),
        OutlinedButton(
          onPressed: () async {
            final ok = await showDialog<bool>(
              context: context,
              builder: (_) => AlertDialog(
                title: const Text('Start a new register?'),
                content: const Text(
                  'The unreadable file will be discarded and a fresh, empty '
                  'register started. This cannot be undone.',
                ),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.pop(context, false),
                    child: const Text('Cancel'),
                  ),
                  FilledButton(
                    onPressed: () => Navigator.pop(context, true),
                    child: const Text('Start fresh'),
                  ),
                ],
              ),
            );
            if (ok == true) await store.startFresh();
          },
          child: const Text('Start a new register'),
        ),
        _gap(),
      ],
    );
  }
}

Widget _gap([double h = 16]) => SizedBox(height: h);
