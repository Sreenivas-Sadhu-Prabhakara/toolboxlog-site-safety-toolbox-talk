import 'package:toolboxlog/domain/incident_rules.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final params = DeadlineParams.seededRules();
  final occurred = DateTime(2026, 6, 1, 8, 0); // 2026-06-01 08:00

  group('India seeded rules (verified) compute the right deadline', () {
    test('death is reportable immediately', () {
      final rule = params.ruleFor(Jurisdiction.india, IncidentCategory.death);
      final a = assessDeadline(
        occurredAt: occurred,
        rule: rule,
        now: occurred.add(const Duration(minutes: 1)),
      );
      // Hand calc: immediate -> deadline == occurredAt == 08:00. One minute
      // later with no report -> overdue.
      expect(a.deadline, occurred);
      expect(a.status, DeadlineStatus.overdue);
      expect(a.draft, isFalse);
    });

    test('dangerous occurrence is due 12 hours after the event', () {
      final rule = params.ruleFor(
        Jurisdiction.india,
        IncidentCategory.dangerousOccurrence,
      );
      final a = assessDeadline(
        occurredAt: occurred,
        rule: rule,
        now: DateTime(2026, 6, 1, 15, 0), // 7h later, within time
      );
      // Hand calc: 08:00 + 12h = 2026-06-01 20:00.
      expect(a.deadline, DateTime(2026, 6, 1, 20, 0));
      expect(a.status, DeadlineStatus.due);
    });

    test('serious injury is due at 48h + 12h = 60h after the event', () {
      final rule = params.ruleFor(
        Jurisdiction.india,
        IncidentCategory.seriousInjury,
      );
      final a = assessDeadline(
        occurredAt: occurred,
        rule: rule,
        now: DateTime(2026, 6, 3, 21, 0), // just past deadline, not reported
      );
      // Hand calc: 60h = 2 days 12h. 2026-06-01 08:00 + 2d = 2026-06-03 08:00,
      // + 12h = 2026-06-03 20:00.
      expect(a.deadline, DateTime(2026, 6, 3, 20, 0));
      expect(a.status, DeadlineStatus.overdue);
    });
  });

  group('reporting status', () {
    final rule = params.ruleFor(
      Jurisdiction.india,
      IncidentCategory.dangerousOccurrence,
    );
    // deadline = 2026-06-01 20:00

    test('reported before the deadline is on time', () {
      final a = assessDeadline(
        occurredAt: occurred,
        rule: rule,
        reportedAt: DateTime(2026, 6, 1, 18, 0),
        now: DateTime(2026, 6, 2, 9, 0),
      );
      expect(a.status, DeadlineStatus.reportedOnTime);
    });

    test('reported exactly at the deadline is on time', () {
      final a = assessDeadline(
        occurredAt: occurred,
        rule: rule,
        reportedAt: DateTime(2026, 6, 1, 20, 0),
        now: DateTime(2026, 6, 2, 9, 0),
      );
      expect(a.status, DeadlineStatus.reportedOnTime);
    });

    test('reported after the deadline is late', () {
      final a = assessDeadline(
        occurredAt: occurred,
        rule: rule,
        reportedAt: DateTime(2026, 6, 1, 20, 1),
        now: DateTime(2026, 6, 2, 9, 0),
      );
      expect(a.status, DeadlineStatus.reportedLate);
    });
  });

  group('honest handling of what is not known', () {
    test('every Philippine category is unset and forces DRAFT', () {
      for (final c in IncidentCategory.values) {
        final a = assessDeadline(
          occurredAt: occurred,
          rule: params.ruleFor(Jurisdiction.philippines, c),
          now: DateTime(2027, 1, 1),
        );
        expect(
          a.status,
          DeadlineStatus.needsRule,
          reason: 'PH $c must not get an invented deadline',
        );
        expect(a.draft, isTrue);
        expect(a.deadline, isNull);
      }
    });

    test('an unverified rule with a time still shows as DRAFT', () {
      const unverified = DeadlineRule(
        kind: DeadlineKind.offsetHours,
        hours: 12,
        text: 'guess',
        source: '',
        sourceDate: '',
        verified: false,
      );
      final a = assessDeadline(
        occurredAt: occurred,
        rule: unverified,
        now: occurred,
      );
      expect(a.draft, isTrue);
      expect(a.deadline, DateTime(2026, 6, 1, 20, 0));
    });

    test('a minor injury has no deadline but is not "clear"', () {
      final a = assessDeadline(
        occurredAt: occurred,
        rule: params.ruleFor(Jurisdiction.india, IncidentCategory.minorInjury),
        now: occurred,
      );
      expect(a.status, DeadlineStatus.noDeadline);
    });
  });

  group('an "within N hours" rule with no usable N never guesses a deadline', () {
    DeadlineRule offset(int? hours) => DeadlineRule(
      kind: DeadlineKind.offsetHours,
      hours: hours,
      text: 'Within N hours',
      source: 'x',
      sourceDate: '2026-12-29',
      verified: true, // even a "verified" rule must not fabricate a deadline
    );

    test(
      'missing hours -> needs a rule, DRAFT, no deadline (not occurredAt)',
      () {
        final a = assessDeadline(
          occurredAt: occurred,
          rule: offset(null),
          now: occurred.add(const Duration(hours: 1)),
        );
        // Before the fix this fell through to occurredAt + 0h = 08:00 and read as
        // overdue from a verified rule.
        expect(a.status, DeadlineStatus.needsRule);
        expect(a.draft, isTrue);
        expect(a.deadline, isNull);
      },
    );

    test('zero or negative hours -> needs a rule, not an instant deadline', () {
      for (final h in [0, -5]) {
        final a = assessDeadline(
          occurredAt: occurred,
          rule: offset(h),
          now: occurred.add(const Duration(hours: 1)),
        );
        expect(a.status, DeadlineStatus.needsRule, reason: 'hours=$h');
        expect(a.deadline, isNull, reason: 'hours=$h');
      }
    });
  });
}
