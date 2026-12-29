import 'package:toolboxlog/domain/cshp.dart';
import 'package:toolboxlog/domain/incident_rules.dart';
import 'package:toolboxlog/domain/register.dart';
import 'package:flutter_test/flutter_test.dart';

final t0 = DateTime(2026, 6, 1, 8, 0);

void main() {
  test('the file always declares it is a working layout, not the form', () {
    final text = compileCshp(Register(), DateTime(2026, 6, 2));
    expect(text, contains('DRAFT'));
    expect(text, contains("ToolboxLog's own working layout"));
    expect(text, contains('RA 11058'));
  });

  test('an empty register is never reported as a safe site', () {
    final text = compileCshp(Register(), DateTime(2026, 6, 2));
    expect(text, contains('None recorded. This is NOT evidence'));
    final s = SafetySummary.of(Register(), DateTime(2026, 6, 2));
    expect(s.isEmpty, isTrue);
    expect(s.incidents, 0);
    expect(s.incidentsOverdue, 0);
  });

  test('an overdue incident shows loudly in the file and the summary', () {
    var r = Register(jurisdiction: Jurisdiction.india);
    r = r.append(
      incidentEvent(
        occurredAt: t0,
        category: IncidentCategory.dangerousOccurrence,
        description: 'Crane near power line',
        jurisdiction: Jurisdiction.india,
        ruleSnapshot: r.params.ruleFor(
          Jurisdiction.india,
          IncidentCategory.dangerousOccurrence,
        ),
      ),
      t0,
    );
    final now = DateTime(2026, 6, 2); // well past the 12h deadline
    final text = compileCshp(r, now);
    expect(text, contains('OVERDUE'));
    final s = SafetySummary.of(r, now);
    expect(s.incidentsOverdue, 1);
    expect(s.incidentsDraft, 0);
  });

  test('a Philippine incident is counted as DRAFT, not overdue', () {
    var r = Register(jurisdiction: Jurisdiction.philippines);
    r = r.append(
      incidentEvent(
        occurredAt: t0,
        category: IncidentCategory.death,
        description: 'Scaffold collapse',
        jurisdiction: Jurisdiction.philippines,
        ruleSnapshot: r.params.ruleFor(
          Jurisdiction.philippines,
          IncidentCategory.death,
        ),
      ),
      t0,
    );
    final s = SafetySummary.of(r, DateTime(2027, 1, 1));
    expect(s.incidentsDraft, 1);
    expect(s.incidentsOverdue, 0); // never invents a deadline to judge against
    expect(compileCshp(r, DateTime(2027, 1, 1)), contains('DEADLINE NOT SET'));
  });

  test('a tampered log is called out in the file', () {
    var r = Register();
    r = r.append(workerEvent(workerId: 'w1', name: 'Ramu'), t0);
    // Forge a second entry with a wrong hash by hand.
    final forged = RegisterEntry(
      index: 1,
      kind: Kinds.worker,
      recordedAt: t0,
      prevHash: r.entries.last.hash,
      hash: 'deadbeef',
      data: const {'workerId': 'w2', 'name': 'Ghost', 'trade': '', 'idRef': ''},
    );
    r = r.copyWith(entries: [...r.entries, forged]);
    expect(r.verify().intact, isFalse);
    expect(compileCshp(r, t0), contains('BROKEN at entry 1'));
  });
}
