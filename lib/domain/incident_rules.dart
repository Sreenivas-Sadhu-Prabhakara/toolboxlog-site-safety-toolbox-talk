/// The statutory incident-notice rules, as editable parameters, and the clock
/// that turns an incident into a reporting deadline.
///
/// NOTHING here is a hard-coded "truth". Every deadline is a parameter with the
/// circular it came from, the date it was checked, and a `verified` flag. The
/// India values are seeded from the OSH (Central) Rules, 2026; the Philippine
/// values are deliberately left unset, because Department Order 252-25's
/// accident-report deadlines could not be confirmed and this tool will not
/// invent one. An unverified or unset rule produces a DRAFT result, never a
/// clean "on time".
///
/// When an incident is logged, the rule in force is *copied into* the incident
/// entry (see register.dart). Editing these parameters afterwards therefore
/// cannot rewrite the deadline of an incident already recorded.
///
/// Pure Dart: nothing in `lib/domain/` imports Flutter.
library;

/// Which country's rules apply. The user picks this per register.
enum Jurisdiction {
  india('IN', 'India (OSH Code — Central Rules)'),
  philippines('PH', 'Philippines (RA 11058 / DO 252-25)');

  const Jurisdiction(this.code, this.label);
  final String code;
  final String label;

  static Jurisdiction fromCode(String? code) => Jurisdiction.values.firstWhere(
    (j) => j.code == code,
    orElse: () => Jurisdiction.india,
  );
}

/// The kinds of event a safety officer logs. Only the first three carry a
/// statutory notice deadline in the seeded rules; the rest are logged for the
/// record.
enum IncidentCategory {
  death('death', 'Death'),
  seriousInjury('serious_injury', 'Serious injury (48h+ off work)'),
  dangerousOccurrence('dangerous_occurrence', 'Dangerous occurrence'),
  minorInjury('minor_injury', 'Minor / first-aid injury'),
  other('other', 'Other reportable event');

  const IncidentCategory(this.code, this.label);
  final String code;
  final String label;

  static IncidentCategory fromCode(String? code) => IncidentCategory.values
      .firstWhere((c) => c.code == code, orElse: () => IncidentCategory.other);
}

/// How a deadline is expressed.
enum DeadlineKind {
  /// Must be reported at once — the deadline is the moment it happened.
  immediate,

  /// Reportable within a fixed number of hours of the event.
  offsetHours,

  /// This category carries no notice deadline in the loaded rules.
  none,

  /// The deadline exists in law but is not known to this tool — look it up.
  unset,
}

/// One deadline rule: how long, where it comes from, and whether it was
/// verified against the source. Immutable; the snapshot stored inside an
/// incident is one of these.
class DeadlineRule {
  const DeadlineRule({
    required this.kind,
    this.hours,
    required this.text,
    required this.source,
    required this.sourceDate,
    required this.verified,
  });

  final DeadlineKind kind;

  /// Hours after the event, when [kind] is [DeadlineKind.offsetHours].
  final int? hours;

  /// The rule in plain words, shown beside every result it produces.
  final String text;

  /// Where the rule was read. Empty for a value the user must still supply.
  final String source;

  /// When [source] was last checked (ISO date), or empty.
  final String sourceDate;

  /// True only when [text]/[hours] were taken from [source]. A false value
  /// forces a DRAFT result in the UI and the compiled file.
  final bool verified;

  DeadlineRule copyWith({
    DeadlineKind? kind,
    int? hours,
    bool clearHours = false,
    String? text,
    String? source,
    String? sourceDate,
    bool? verified,
  }) => DeadlineRule(
    kind: kind ?? this.kind,
    hours: clearHours ? null : (hours ?? this.hours),
    text: text ?? this.text,
    source: source ?? this.source,
    sourceDate: sourceDate ?? this.sourceDate,
    verified: verified ?? this.verified,
  );

  Map<String, Object?> toJson() => <String, Object?>{
    'kind': kind.name,
    if (hours != null) 'hours': hours,
    'text': text,
    'source': source,
    'sourceDate': sourceDate,
    'verified': verified,
  };

  static DeadlineRule fromJson(Object? raw) {
    if (raw is! Map) return const DeadlineRule.unknownFallback();
    final kind = DeadlineKind.values.firstWhere(
      (k) => k.name == raw['kind'],
      orElse: () => DeadlineKind.unset,
    );
    final hours = raw['hours'];
    return DeadlineRule(
      kind: kind,
      hours: hours is int ? hours : null,
      text: raw['text'] is String ? raw['text'] as String : '',
      source: raw['source'] is String ? raw['source'] as String : '',
      sourceDate: raw['sourceDate'] is String
          ? raw['sourceDate'] as String
          : '',
      verified: raw['verified'] == true,
    );
  }

  /// A safe stand-in for an unreadable rule record: unset and unverified, so it
  /// can never read as "on time".
  const DeadlineRule.unknownFallback()
    : kind = DeadlineKind.unset,
      hours = null,
      text = 'Deadline not known to this tool.',
      source = '',
      sourceDate = '',
      verified = false;
}

/// The editable table of rules, keyed by jurisdiction and category.
class DeadlineParams {
  const DeadlineParams(this._rules);

  final Map<Jurisdiction, Map<IncidentCategory, DeadlineRule>> _rules;

  DeadlineRule ruleFor(Jurisdiction j, IncidentCategory c) =>
      _rules[j]?[c] ?? const DeadlineRule.unknownFallback();

  DeadlineParams withRule(
    Jurisdiction j,
    IncidentCategory c,
    DeadlineRule rule,
  ) {
    final next = <Jurisdiction, Map<IncidentCategory, DeadlineRule>>{
      for (final e in _rules.entries) e.key: Map.of(e.value),
    };
    (next[j] ??= <IncidentCategory, DeadlineRule>{})[c] = rule;
    return DeadlineParams(next);
  }

  Map<String, Object?> toJson() => <String, Object?>{
    for (final j in _rules.entries)
      j.key.code: <String, Object?>{
        for (final c in j.value.entries) c.key.code: c.value.toJson(),
      },
  };

  static DeadlineParams fromJson(Object? raw) {
    final seeded = seededRules();
    if (raw is! Map) return seeded;
    final next = <Jurisdiction, Map<IncidentCategory, DeadlineRule>>{
      for (final e in seeded._rules.entries) e.key: Map.of(e.value),
    };
    for (final j in Jurisdiction.values) {
      final jm = raw[j.code];
      if (jm is! Map) continue;
      for (final c in IncidentCategory.values) {
        final cm = jm[c.code];
        if (cm != null) next[j]![c] = DeadlineRule.fromJson(cm);
      }
    }
    return DeadlineParams(next);
  }

  /// The factory defaults. India from the OSH (Central) Rules, 2026
  /// (verified); the Philippines left unset (DO 252-25 not confirmed).
  static DeadlineParams seededRules() {
    const oshSource =
        'https://prsindia.org/files/bills_acts/bills_parliament/2026/Occupational_Safety_Rules,%202026.pdf';
    const oshDate = '2026-05-09';
    return DeadlineParams(<Jurisdiction, Map<IncidentCategory, DeadlineRule>>{
      Jurisdiction.india: <IncidentCategory, DeadlineRule>{
        IncidentCategory.death: const DeadlineRule(
          kind: DeadlineKind.immediate,
          text:
              'Report a death at once, in Form XI (OSH Central Rules, 2026). '
              'Central Rules — your State rules may differ.',
          source: oshSource,
          sourceDate: oshDate,
          verified: true,
        ),
        IncidentCategory.seriousInjury: const DeadlineRule(
          kind: DeadlineKind.offsetHours,
          hours: 60,
          text:
              'Report within 12 hours after the injury has kept the worker '
              'off work for 48 hours, in Form XI (OSH Central Rules, 2026). '
              'This tool assumes continuous absence from the event, so it times '
              'the deadline at 48h + 12h = 60h; adjust if absence started later.',
          source: oshSource,
          sourceDate: oshDate,
          verified: true,
        ),
        IncidentCategory.dangerousOccurrence: const DeadlineRule(
          kind: DeadlineKind.offsetHours,
          hours: 12,
          text:
              'Report a dangerous occurrence within 12 hours '
              '(OSH Central Rules, 2026). Central Rules — your State may differ.',
          source: oshSource,
          sourceDate: oshDate,
          verified: true,
        ),
        IncidentCategory.minorInjury: const DeadlineRule(
          kind: DeadlineKind.none,
          text:
              'No notice deadline is seeded for a minor/first-aid injury. '
              'Keep it in the register and confirm your State rules.',
          source: '',
          sourceDate: '',
          verified: false,
        ),
        IncidentCategory.other: const DeadlineRule(
          kind: DeadlineKind.none,
          text:
              'No notice deadline is seeded for this category. Confirm your '
              'State rules and set one if needed.',
          source: '',
          sourceDate: '',
          verified: false,
        ),
      },
      Jurisdiction.philippines: <IncidentCategory, DeadlineRule>{
        for (final c in IncidentCategory.values)
          c: const DeadlineRule(
            kind: DeadlineKind.unset,
            text:
                'Accident-report deadlines under DO 252-25 were not confirmed '
                'when this tool was built. Look up the current rule and enter '
                'it here before relying on any deadline.',
            source: '',
            sourceDate: '',
            verified: false,
          ),
      },
    });
  }
}

/// Where an incident stands against its deadline, right now.
enum DeadlineStatus {
  /// The rule gives no deadline (minor/other), so none is judged.
  noDeadline,

  /// The rule is unset — the user must look it up. Shown as DRAFT.
  needsRule,

  /// Still within the deadline, not yet reported.
  due,

  /// Not reported and the deadline has passed. The loud one.
  overdue,

  /// Reported on or before the deadline.
  reportedOnTime,

  /// Reported, but after the deadline.
  reportedLate,
}

/// A computed deadline, carrying enough to show the user *why*.
class DeadlineAssessment {
  const DeadlineAssessment({
    required this.status,
    required this.rule,
    this.deadline,
    required this.draft,
  });

  final DeadlineStatus status;

  /// The rule this judgement used (the snapshot from the incident).
  final DeadlineRule rule;

  /// The moment by which notice is due, when one can be computed.
  final DateTime? deadline;

  /// True when the result must be shown as DRAFT: the rule was unset or
  /// unverified, so the deadline cannot be relied on.
  final bool draft;
}

/// Turns an incident (its event time, its rule snapshot, and whether/when it
/// was reported) into a status as of [now].
///
/// [reportedAt] is the earliest time the incident was marked reported to the
/// authority, or `null` if it has not been.
DeadlineAssessment assessDeadline({
  required DateTime occurredAt,
  required DeadlineRule rule,
  DateTime? reportedAt,
  required DateTime now,
}) {
  final draft = rule.kind == DeadlineKind.unset || !rule.verified;

  if (rule.kind == DeadlineKind.unset) {
    return DeadlineAssessment(
      status: DeadlineStatus.needsRule,
      rule: rule,
      draft: true,
    );
  }
  if (rule.kind == DeadlineKind.none) {
    return DeadlineAssessment(
      status: DeadlineStatus.noDeadline,
      rule: rule,
      draft: draft,
    );
  }

  // An "within N hours" rule with no usable N cannot give a deadline. Never
  // fall through to occurredAt + 0h — that reads as "immediate" and marks the
  // incident overdue the instant it is logged, from a rule flagged verified.
  // Treat it as a rule still to be set, shown as DRAFT.
  if (rule.kind == DeadlineKind.offsetHours &&
      (rule.hours == null || rule.hours! <= 0)) {
    return DeadlineAssessment(
      status: DeadlineStatus.needsRule,
      rule: rule,
      draft: true,
    );
  }

  final DateTime deadline = rule.kind == DeadlineKind.immediate
      ? occurredAt
      : occurredAt.add(Duration(hours: rule.hours ?? 0));

  if (reportedAt != null) {
    final onTime = !reportedAt.isAfter(deadline);
    return DeadlineAssessment(
      status: onTime
          ? DeadlineStatus.reportedOnTime
          : DeadlineStatus.reportedLate,
      rule: rule,
      deadline: deadline,
      draft: draft,
    );
  }
  final overdue = now.isAfter(deadline);
  return DeadlineAssessment(
    status: overdue ? DeadlineStatus.overdue : DeadlineStatus.due,
    rule: rule,
    deadline: deadline,
    draft: draft,
  );
}
