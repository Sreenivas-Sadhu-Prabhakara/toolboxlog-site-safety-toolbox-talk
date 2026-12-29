import 'package:flutter/material.dart';
import 'package:toolboxlog/domain/cshp.dart';
import 'package:toolboxlog/domain/incident_rules.dart';
import 'package:toolboxlog/domain/register.dart';
import 'package:toolboxlog/ui/common.dart';
import 'package:flutter_test/flutter_test.dart';

/// A death is reportable "immediately" — there is no clock. A recorded report
/// can never fall on the exact instant of the death, so scoring it against
/// `deadline == occurredAt` would brand every real, prompt death report as
/// "REPORTED LATE" and make "reported on time" impossible to reach. The tool
/// must instead show it as reported and leave the promptness judgement to the
/// officer.
void main() {
  final occurred = DateTime(2026, 6, 1, 8, 0);

  Register deathReported({required DateTime reportedAt}) {
    var r = Register(jurisdiction: Jurisdiction.india);
    final rule = r.params.ruleFor(Jurisdiction.india, IncidentCategory.death);
    r = r.append(
      incidentEvent(
        occurredAt: occurred,
        category: IncidentCategory.death,
        description: 'Fall from height',
        jurisdiction: Jurisdiction.india,
        ruleSnapshot: rule,
      ),
      occurred,
    );
    final idx = r.entries.last.index;
    r = r.append(
      incidentReportEvent(incidentIndex: idx, reportedAt: reportedAt),
      reportedAt,
    );
    return r;
  }

  test('the compiled file never calls a death report late or on time', () {
    // Reported three hours later: prompt and compliant.
    final file = compileCshp(
      deathReported(reportedAt: DateTime(2026, 6, 1, 11, 0)),
      DateTime(2026, 6, 2),
    );
    expect(file, isNot(contains('REPORTED LATE')));
    expect(file, isNot(contains('reported on time')));
    expect(file, contains('confirm it was without delay'));
    // The actual report time is still recorded in the file.
    expect(file, contains('reported: 2026-06-01 11:00'));
  });

  test('the incident status chip for a reported death reads "reported"', () {
    final r = deathReported(reportedAt: DateTime(2026, 6, 1, 11, 0));
    final state = r.replay(DateTime(2026, 6, 2));
    final a = state.assess(state.incidents.single);
    final scheme = ColorScheme.fromSeed(seedColor: const Color(0xFFC2410C));
    final s = statusLabel(a, scheme);
    expect(s.label, 'reported');
    expect(s.label, isNot(contains('late')));
    expect(s.label, isNot(contains('on time')));
  });

  test('a still-unreported death is shown loudly as overdue', () {
    var r = Register(jurisdiction: Jurisdiction.india);
    final rule = r.params.ruleFor(Jurisdiction.india, IncidentCategory.death);
    r = r.append(
      incidentEvent(
        occurredAt: occurred,
        category: IncidentCategory.death,
        description: 'Fall from height',
        jurisdiction: Jurisdiction.india,
        ruleSnapshot: rule,
      ),
      occurred,
    );
    final a = r
        .replay(DateTime(2026, 6, 1, 9, 0))
        .assess(r.replay(DateTime(2026, 6, 1, 9, 0)).incidents.single);
    expect(a.status, DeadlineStatus.overdue);
  });
}
