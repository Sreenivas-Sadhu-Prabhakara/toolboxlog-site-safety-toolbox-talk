/// Compiles the register into a Construction Safety & Health Program (CSHP)
/// file: one plain-text document a safety officer can copy out, print and keep
/// for an audit.
///
/// This is deliberately this tool's OWN working layout, not a reproduction of
/// any prescribed government form. The document says so at the top, every time,
/// so no one files it believing it is the official CSHP format. The figures in
/// it are replayed from the append-only log, and the integrity line states
/// whether the log verifies.
///
/// Pure Dart: nothing in `lib/domain/` imports Flutter.
library;

import 'incident_rules.dart';
import 'register.dart';

/// A short honest tally for the dashboard and the file header. It never reports
/// an empty register as a safe one.
class SafetySummary {
  const SafetySummary({
    required this.workers,
    required this.talks,
    required this.ppeIssues,
    required this.inductions,
    required this.nearMisses,
    required this.incidents,
    required this.incidentsReported,
    required this.incidentsOverdue,
    required this.incidentsDraft,
    required this.chainIntact,
  });

  final int workers;
  final int talks;
  final int ppeIssues;
  final int inductions;
  final int nearMisses;
  final int incidents;
  final int incidentsReported;

  /// Incidents past their deadline and not reported. Only ever counted from a
  /// verified rule; see [incidentsDraft] for the rest.
  final int incidentsOverdue;

  /// Incidents whose deadline could not be judged (rule unset or unverified).
  /// These are DRAFT: not "clear", just un-assessable here.
  final int incidentsDraft;

  final bool chainIntact;

  /// True when nothing at all has been logged. Used so the UI can say "nothing
  /// recorded yet" rather than showing a reassuring row of zeroes.
  bool get isEmpty =>
      workers == 0 &&
      talks == 0 &&
      ppeIssues == 0 &&
      inductions == 0 &&
      nearMisses == 0 &&
      incidents == 0;

  static SafetySummary of(Register register, DateTime now) {
    final state = register.replay(now);
    var reported = 0, overdue = 0, draft = 0;
    for (final i in state.incidents) {
      final a = state.assess(i);
      if (a.draft) {
        draft++;
      } else if (a.status == DeadlineStatus.overdue) {
        overdue++;
      }
      if (a.status == DeadlineStatus.reportedOnTime ||
          a.status == DeadlineStatus.reportedLate) {
        reported++;
      }
    }
    return SafetySummary(
      workers: state.workers.length,
      talks: state.talks.length,
      ppeIssues: state.ppeIssues.length,
      inductions: state.inductions.length,
      nearMisses: state.nearMisses.length,
      incidents: state.incidents.length,
      incidentsReported: reported,
      incidentsOverdue: overdue,
      incidentsDraft: draft,
      chainIntact: register.verify().intact,
    );
  }
}

String _d(DateTime t) =>
    '${t.year.toString().padLeft(4, '0')}-'
    '${t.month.toString().padLeft(2, '0')}-${t.day.toString().padLeft(2, '0')}';

String _dt(DateTime t) =>
    '${_d(t)} ${t.hour.toString().padLeft(2, '0')}:'
    '${t.minute.toString().padLeft(2, '0')}';

String _statusLine(DeadlineAssessment a) {
  // "Report at once" has no clock to score a report against, so it is shown as
  // reported, not "on time" or "late" (see statusLabel in ui/common.dart).
  if (a.rule.kind == DeadlineKind.immediate &&
      (a.status == DeadlineStatus.reportedOnTime ||
          a.status == DeadlineStatus.reportedLate)) {
    return 'reported — immediate report required; confirm it was without delay';
  }
  final tail = a.deadline == null ? '' : ' (due ${_dt(a.deadline!)})';
  switch (a.status) {
    case DeadlineStatus.needsRule:
      return 'DEADLINE NOT SET — look up the rule and enter it';
    case DeadlineStatus.noDeadline:
      return 'no notice deadline in the loaded rules';
    case DeadlineStatus.due:
      return 'NOT YET REPORTED — within time$tail';
    case DeadlineStatus.overdue:
      return 'OVERDUE — notice deadline passed$tail';
    case DeadlineStatus.reportedOnTime:
      return 'reported on time$tail';
    case DeadlineStatus.reportedLate:
      return 'REPORTED LATE — after the deadline$tail';
  }
}

/// Builds the CSHP file text as of [now].
String compileCshp(Register register, DateTime now) {
  final state = register.replay(now);
  final chain = register.verify();
  final b = StringBuffer();

  b.writeln('CONSTRUCTION SAFETY & HEALTH PROGRAM — WORKING FILE (DRAFT)');
  b.writeln('=' * 60);
  b.writeln('Compiled by ToolboxLog (Open MSME) at ${_dt(now)} (device time).');
  b.writeln();
  b.writeln('IMPORTANT: This is ToolboxLog\'s own working layout, NOT a');
  b.writeln('prescribed government CSHP form. Check it against the current');
  b.writeln('official form before you file:');
  b.writeln('  - Philippines: RA 11058, Department Order 252-25, and for');
  b.writeln(
    '    construction Department Order 13 s.1998. Since March 2026 the',
  );
  b.writeln('    CSHP is filed online with DOLE before work starts (free).');
  b.writeln(
    '  - India: the OSH Code and your State\'s OSH rules (the BOCW Act',
  );
  b.writeln('    1996 is repealed).');
  b.writeln();
  b.writeln(
    'Project: ${register.projectName.isEmpty ? "(unnamed)" : register.projectName}',
  );
  b.writeln('Jurisdiction selected: ${register.jurisdiction.label}');
  b.writeln();

  b.writeln('REGISTER INTEGRITY');
  b.writeln('-' * 60);
  if (chain.intact) {
    b.writeln(
      'OK — all ${chain.length} entries verify against the hash chain.',
    );
  } else {
    b.writeln('*** BROKEN at entry ${chain.brokenIndex}: ${chain.reason}. ***');
    b.writeln('*** The register was changed after it was recorded. Do not');
    b.writeln('*** rely on this file until the change is explained. ***');
  }
  b.writeln();

  _section(b, 'WORKER ROSTER', state.workers.length, () {
    for (final w in state.workers) {
      final trade = w.trade.isEmpty ? '' : ' — ${w.trade}';
      final idRef = w.idRef.isEmpty ? '' : ' [${w.idRef}]';
      b.writeln('  - ${w.name}$trade$idRef');
    }
  });

  _section(b, 'TOOLBOX TALKS', state.talks.length, () {
    for (final t in state.talks) {
      b.writeln(
        '  - ${_d(t.heldOn)}: ${t.topic} '
        '(by ${t.conductedBy}, ${t.attendeeIds.length} attended)',
      );
      if (t.evidenceNote.isNotEmpty) {
        b.writeln('      evidence: ${t.evidenceNote}');
      }
    }
  });

  _section(b, 'PPE ISSUED', state.ppeIssues.length, () {
    for (final p in state.ppeIssues) {
      b.writeln(
        '  - ${_d(p.issuedOn)}: ${p.quantity} x ${p.item} '
        'to ${state.workerLabel(p.workerId)}',
      );
    }
  });

  _section(b, 'INDUCTIONS', state.inductions.length, () {
    for (final i in state.inductions) {
      b.writeln(
        '  - ${_d(i.inductedOn)}: ${state.workerLabel(i.workerId)} '
        '(by ${i.conductedBy})',
      );
    }
  });

  _section(b, 'NEAR-MISSES', state.nearMisses.length, () {
    for (final n in state.nearMisses) {
      b.writeln(
        '  - ${_d(n.occurredAt)}: ${n.description}'
        '${n.location.isEmpty ? '' : ' @ ${n.location}'}',
      );
    }
  });

  b.writeln('INCIDENTS (${state.incidents.length})');
  b.writeln('-' * 60);
  if (state.incidents.isEmpty) {
    b.writeln('  None recorded. This is NOT evidence that none occurred —');
    b.writeln('  only that none has been logged here.');
  } else {
    for (final i in state.incidents) {
      final a = state.assess(i);
      b.writeln(
        '  - ${_dt(i.occurredAt)} [${i.category.label}]'
        '${i.location.isEmpty ? '' : ' @ ${i.location}'}',
      );
      b.writeln('      ${i.description}');
      b.writeln('      status: ${_statusLine(a)}${a.draft ? '  (DRAFT)' : ''}');
      b.writeln('      rule: ${a.rule.text}');
      if (a.rule.source.isNotEmpty) {
        b.writeln(
          '      source: ${a.rule.source} (checked ${a.rule.sourceDate})',
        );
      }
      final report = state.earliestReport(i.entryIndex);
      if (report != null) {
        b.writeln(
          '      reported: ${_dt(report.reportedAt)}'
          '${report.formRef.isEmpty ? '' : ' (${report.formRef})'}',
        );
      }
    }
  }
  b.writeln();
  b.writeln('End of file. Keep it with your signed paper attendance sheets.');
  return b.toString();
}

void _section(StringBuffer b, String title, int count, void Function() body) {
  b.writeln('$title ($count)');
  b.writeln('-' * 60);
  if (count == 0) {
    b.writeln('  None recorded yet.');
  } else {
    body();
  }
  b.writeln();
}
