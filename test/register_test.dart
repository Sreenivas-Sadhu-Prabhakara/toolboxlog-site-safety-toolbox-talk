import 'dart:convert';

import 'package:toolboxlog/domain/incident_rules.dart';
import 'package:toolboxlog/domain/register.dart';
import 'package:flutter_test/flutter_test.dart';

final t0 = DateTime(2026, 6, 1, 8, 0);
DateTime at(int minutes) => t0.add(Duration(minutes: minutes));

Register seedWorkers(Register r) => r
    .append(workerEvent(workerId: 'w1', name: 'Ramu', trade: 'Mason'), at(0))
    .append(workerEvent(workerId: 'w2', name: 'Nena', trade: 'Helper'), at(1));

void main() {
  test('append grows the log and keeps the hash chain intact', () {
    var r = seedWorkers(Register());
    r = r.append(
      toolboxTalkEvent(
        heldOn: DateTime(2026, 6, 1),
        topic: 'Working at height',
        conductedBy: 'Officer K',
        attendeeIds: ['w1', 'w2'],
      ),
      at(5),
    );
    expect(r.entries, hasLength(3));
    expect(r.verify().intact, isTrue);

    final state = r.replay(at(10));
    expect(state.workers.map((w) => w.name), ['Ramu', 'Nena']);
    expect(state.talks.single.attendeeIds, ['w1', 'w2']);
  });

  test('a worker correction keeps the same id and the latest name wins', () {
    var r = seedWorkers(Register());
    // Fix Ramu's trade without changing his id, so his attendance stays his.
    r = r.append(
      workerEvent(workerId: 'w1', name: 'Ramu', trade: 'Bar bender'),
      at(20),
    );
    final state = r.replay(at(30));
    expect(state.workers, hasLength(2));
    expect(state.workerById('w1')!.trade, 'Bar bender');
  });

  test('a void supersedes an entry but leaves it in the hashed log', () {
    var r = seedWorkers(Register());
    r = r.append(
      ppeIssueEvent(
        workerId: 'w1',
        item: 'Hard hat',
        quantity: 3,
        issuedOn: DateTime(2026, 6, 1),
      ),
      at(5),
    );
    final badIndex = r.entries.last.index;
    r = r.append(
      voidEvent(targetIndex: badIndex, reason: 'wrong quantity'),
      at(6),
    );

    expect(r.entries, hasLength(4)); // nothing removed
    expect(r.verify().intact, isTrue);
    final state = r.replay(at(10));
    expect(state.ppeIssues, isEmpty); // dropped from the active view
    expect(state.voidedIndices, contains(badIndex));
  });

  test('an incident snapshots its rule, so editing params later cannot '
      'change a past deadline (trap 15)', () {
    var r = Register(jurisdiction: Jurisdiction.india);
    final rule = r.params.ruleFor(
      Jurisdiction.india,
      IncidentCategory.dangerousOccurrence,
    );
    r = r.append(
      incidentEvent(
        occurredAt: t0,
        category: IncidentCategory.dangerousOccurrence,
        description: 'Scaffold plank fell',
        jurisdiction: Jurisdiction.india,
        ruleSnapshot: rule,
      ),
      at(1),
    );

    // Now relax the rule table to a laughably long deadline.
    final relaxed = r.params.withRule(
      Jurisdiction.india,
      IncidentCategory.dangerousOccurrence,
      rule.copyWith(hours: 10000),
    );
    r = r.copyWith(params: relaxed);

    final state = r.replay(DateTime(2026, 6, 1, 21, 0));
    final a = state.assess(state.incidents.single);
    // Still 12h from the event: 2026-06-01 20:00, now overdue. The relaxed
    // param did not reach back into the recorded incident.
    expect(a.deadline, DateTime(2026, 6, 1, 20, 0));
    expect(a.status, DeadlineStatus.overdue);
  });

  test(
    'replay order does not matter: a report recorded late still matches',
    () {
      var r = Register(jurisdiction: Jurisdiction.india);
      final rule = r.params.ruleFor(
        Jurisdiction.india,
        IncidentCategory.dangerousOccurrence,
      );
      r = r.append(
        incidentEvent(
          occurredAt: t0,
          category: IncidentCategory.dangerousOccurrence,
          description: 'Gas leak',
          jurisdiction: Jurisdiction.india,
          ruleSnapshot: rule,
        ),
        at(1),
      );
      final incidentIndex = r.entries.last.index;
      // The report is appended much later (recordedAt), but asserts it was made
      // on time (reportedAt within the deadline).
      r = r.append(
        incidentReportEvent(
          incidentIndex: incidentIndex,
          reportedAt: DateTime(2026, 6, 1, 18, 0),
          formRef: 'Form XI #42',
        ),
        at(5000),
      );
      final state = r.replay(DateTime(2026, 6, 10));
      expect(
        state.assess(state.incidents.single).status,
        DeadlineStatus.reportedOnTime,
      );
    },
  );

  test('round-trips through JSON unchanged and still verifies', () {
    var r = seedWorkers(Register(projectName: 'Tower B'));
    r = r.append(
      incidentEvent(
        occurredAt: t0,
        category: IncidentCategory.death,
        description: 'Fall from 3rd floor',
        jurisdiction: Jurisdiction.india,
        ruleSnapshot: r.params.ruleFor(
          Jurisdiction.india,
          IncidentCategory.death,
        ),
      ),
      at(2),
    );
    final json = jsonEncode(r.toJson());
    final back = Register.fromJson(jsonDecode(json));
    expect(back.projectName, 'Tower B');
    expect(back.entries, hasLength(r.entries.length));
    expect(back.verify().intact, isTrue);
    expect(
      back.replay(at(10)).incidents.single.category,
      IncidentCategory.death,
    );
  });

  test('a damaged register file is refused, not read as empty (trap 23)', () {
    expect(() => Register.fromJson('not json'), throwsFormatException);
    expect(
      () => Register.fromJson({'projectName': 'x'}),
      throwsFormatException,
    ); // no entries list
    expect(
      () => Register.fromJson({
        'entries': [
          {'index': 0, 'kind': 'worker'}, // missing chain fields
        ],
      }),
      throwsFormatException,
    );
  });

  test('empty required fields are refused at the builder', () {
    expect(() => workerEvent(workerId: 'w1', name: '  '), throwsArgumentError);
    expect(
      () => ppeIssueEvent(
        workerId: 'w1',
        item: 'Boots',
        quantity: 0,
        issuedOn: t0,
      ),
      throwsArgumentError,
    );
  });
}
