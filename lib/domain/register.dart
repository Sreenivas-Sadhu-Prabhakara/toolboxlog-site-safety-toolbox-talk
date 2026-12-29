/// The safety register itself: an append-only, hash-chained log of events and
/// the derived views over it.
///
/// It is modelled on the bound site register a safety officer keeps for an
/// audit. There is no edit and no delete: a mistake is fixed by appending a new
/// entry that supersedes the old one, and the old one stays visible, struck
/// through. Every list the app shows — the roster, the talks, the PPE issued,
/// the incidents — is *derived* by replaying the log, never a stored running
/// total that could drift from it. The event date a user asserts (when a talk
/// was held, when an incident happened) and the moment the entry was recorded
/// are kept as separate, labelled fields.
///
/// Pure Dart: nothing in `lib/domain/` imports Flutter.
library;

import 'hash_chain.dart';
import 'incident_rules.dart';

/// The storage-format version of the whole register document.
const int registerFormatVersion = 1;

/// A built-but-unchained event, ready to be appended. The builder functions
/// below validate their inputs and produce one of these; [Register.append]
/// gives it its index, back-link and hash.
class PendingEvent {
  const PendingEvent(this.kind, this.data);
  final String kind;
  final Map<String, Object?> data;
}

/// One recorded line in the register, with its place in the hash chain.
class RegisterEntry {
  const RegisterEntry({
    required this.index,
    required this.kind,
    required this.recordedAt,
    required this.prevHash,
    required this.hash,
    required this.data,
  });

  final int index;
  final String kind;

  /// When this line was written (device clock at save). Distinct from any
  /// event date inside [data].
  final DateTime recordedAt;
  final String prevHash;
  final String hash;
  final Map<String, Object?> data;

  ChainLink get chainLink => ChainLink(
        index: index,
        prevHash: prevHash,
        hash: hash,
        kind: kind,
        recordedAtIso: recordedAt.toIso8601String(),
        data: data,
      );

  Map<String, Object?> toJson() => <String, Object?>{
        'index': index,
        'kind': kind,
        'recordedAt': recordedAt.toIso8601String(),
        'prevHash': prevHash,
        'hash': hash,
        'data': data,
      };

  /// Reads an entry back. Throws [FormatException] on a record that is missing
  /// a chain field or is the wrong shape — a damaged register must be refused
  /// loudly, not quietly loaded as if it were whole.
  static RegisterEntry fromJson(Object? raw) {
    if (raw is! Map) {
      throw const FormatException('an entry is not an object');
    }
    final index = raw['index'];
    final kind = raw['kind'];
    final recordedAt = raw['recordedAt'];
    final prevHash = raw['prevHash'];
    final hash = raw['hash'];
    final data = raw['data'];
    if (index is! int ||
        kind is! String ||
        recordedAt is! String ||
        prevHash is! String ||
        hash is! String ||
        data is! Map) {
      throw const FormatException('an entry is missing a required field');
    }
    final at = DateTime.tryParse(recordedAt);
    if (at == null) {
      throw const FormatException('an entry has an unreadable recorded time');
    }
    return RegisterEntry(
      index: index,
      kind: kind,
      recordedAt: at,
      prevHash: prevHash,
      hash: hash,
      data: Map<String, Object?>.from(data),
    );
  }
}

/// The whole register document: project context, the editable rule table, and
/// the append-only log. Immutable; every change returns a new [Register].
class Register {
  Register({
    this.projectName = '',
    this.jurisdiction = Jurisdiction.india,
    DeadlineParams? params,
    this.entries = const <RegisterEntry>[],
  }) : params = params ?? DeadlineParams.seededRules();

  final String projectName;
  final Jurisdiction jurisdiction;
  final DeadlineParams params;
  final List<RegisterEntry> entries;

  static final Register empty = Register();

  Register copyWith({
    String? projectName,
    Jurisdiction? jurisdiction,
    DeadlineParams? params,
    List<RegisterEntry>? entries,
  }) =>
      Register(
        projectName: projectName ?? this.projectName,
        jurisdiction: jurisdiction ?? this.jurisdiction,
        params: params ?? this.params,
        entries: entries ?? this.entries,
      );

  /// Appends [event], chaining it onto the last entry. Returns the new
  /// register; the log only ever grows.
  Register append(PendingEvent event, DateTime now) {
    final prevHash = entries.isEmpty ? genesisPrevHash : entries.last.hash;
    final index = entries.length;
    final recordedIso = now.toIso8601String();
    final hash = hashEntry(
      index: index,
      prevHash: prevHash,
      kind: event.kind,
      recordedAtIso: recordedIso,
      data: event.data,
    );
    final entry = RegisterEntry(
      index: index,
      kind: event.kind,
      recordedAt: now,
      prevHash: prevHash,
      hash: hash,
      data: event.data,
    );
    return copyWith(entries: <RegisterEntry>[...entries, entry]);
  }

  /// Re-walks the hash chain to prove nothing was changed after the fact.
  ChainResult verify() =>
      verifyChain(entries.map((e) => e.chainLink).toList());

  /// Replays the log into the lists the app shows.
  RegisterState replay(DateTime now) => RegisterState.fromEntries(entries, now);

  Map<String, Object?> toJson() => <String, Object?>{
        'formatVersion': registerFormatVersion,
        'projectName': projectName,
        'jurisdiction': jurisdiction.code,
        'params': params.toJson(),
        'entries': entries.map((e) => e.toJson()).toList(),
      };

  /// Reads a register back. Throws [FormatException] on a damaged document, so
  /// the caller can refuse it instead of silently showing an empty register
  /// that reads as "a clean site with nothing logged".
  static Register fromJson(Object? raw) {
    if (raw is! Map) {
      throw const FormatException('the register file is not an object');
    }
    final rawEntries = raw['entries'];
    if (rawEntries is! List) {
      throw const FormatException('the register file has no entries list');
    }
    final entries =
        rawEntries.map(RegisterEntry.fromJson).toList(growable: false);
    return Register(
      projectName: raw['projectName'] is String ? raw['projectName'] as String : '',
      jurisdiction: Jurisdiction.fromCode(raw['jurisdiction'] as String?),
      params: DeadlineParams.fromJson(raw['params']),
      entries: entries,
    );
  }
}

// --------------------------------------------------------------- event kinds

/// The storage codes for each kind of entry. One place, so the UI, replay and
/// the hash all agree.
abstract final class Kinds {
  static const worker = 'worker';
  static const toolboxTalk = 'toolbox_talk';
  static const ppeIssue = 'ppe_issue';
  static const induction = 'induction';
  static const nearMiss = 'near_miss';
  static const incident = 'incident';
  static const incidentReport = 'incident_report';
  static const voided = 'voided';
}

String _req(String field, String value) {
  final v = value.trim();
  if (v.isEmpty) throw ArgumentError.value(value, field, 'must not be empty');
  return v;
}

/// Adds a worker, or corrects one already on the roster (same [workerId]).
PendingEvent workerEvent({
  required String workerId,
  required String name,
  String trade = '',
  String idRef = '',
}) =>
    PendingEvent(Kinds.worker, <String, Object?>{
      'workerId': _req('workerId', workerId),
      'name': _req('name', name),
      'trade': trade.trim(),
      'idRef': idRef.trim(),
    });

/// Records one toolbox talk and who attended (by worker id).
PendingEvent toolboxTalkEvent({
  required DateTime heldOn,
  required String topic,
  required String conductedBy,
  required List<String> attendeeIds,
  String evidenceNote = '',
}) =>
    PendingEvent(Kinds.toolboxTalk, <String, Object?>{
      'heldOn': heldOn.toIso8601String(),
      'topic': _req('topic', topic),
      'conductedBy': _req('conductedBy', conductedBy),
      'attendeeIds': List<String>.from(attendeeIds),
      'evidenceNote': evidenceNote.trim(),
    });

/// Records PPE issued to a worker. [quantity] is a validated whole count.
PendingEvent ppeIssueEvent({
  required String workerId,
  required String item,
  required int quantity,
  required DateTime issuedOn,
}) {
  if (quantity <= 0) {
    throw ArgumentError.value(quantity, 'quantity', 'must be at least 1');
  }
  return PendingEvent(Kinds.ppeIssue, <String, Object?>{
    'workerId': _req('workerId', workerId),
    'item': _req('item', item),
    'quantity': quantity,
    'issuedOn': issuedOn.toIso8601String(),
  });
}

/// Records a worker's safety induction.
PendingEvent inductionEvent({
  required String workerId,
  required DateTime inductedOn,
  required String conductedBy,
  String topics = '',
}) =>
    PendingEvent(Kinds.induction, <String, Object?>{
      'workerId': _req('workerId', workerId),
      'inductedOn': inductedOn.toIso8601String(),
      'conductedBy': _req('conductedBy', conductedBy),
      'topics': topics.trim(),
    });

/// Records a near-miss (no statutory deadline, but kept for the record).
PendingEvent nearMissEvent({
  required DateTime occurredAt,
  required String description,
  String location = '',
  String reportedBy = '',
}) =>
    PendingEvent(Kinds.nearMiss, <String, Object?>{
      'occurredAt': occurredAt.toIso8601String(),
      'description': _req('description', description),
      'location': location.trim(),
      'reportedBy': reportedBy.trim(),
    });

/// Records an incident, snapshotting the deadline rule *in force now* so a
/// later edit to the rule table cannot change this incident's deadline.
PendingEvent incidentEvent({
  required DateTime occurredAt,
  required IncidentCategory category,
  required String description,
  required Jurisdiction jurisdiction,
  required DeadlineRule ruleSnapshot,
  String location = '',
  String injuredWorkerId = '',
}) =>
    PendingEvent(Kinds.incident, <String, Object?>{
      'occurredAt': occurredAt.toIso8601String(),
      'category': category.code,
      'description': _req('description', description),
      'location': location.trim(),
      'injuredWorkerId': injuredWorkerId.trim(),
      'jurisdiction': jurisdiction.code,
      'rule': ruleSnapshot.toJson(),
    });

/// Records that an incident was reported to the authority.
PendingEvent incidentReportEvent({
  required int incidentIndex,
  required DateTime reportedAt,
  String formRef = '',
  String note = '',
}) =>
    PendingEvent(Kinds.incidentReport, <String, Object?>{
      'incidentIndex': incidentIndex,
      'reportedAt': reportedAt.toIso8601String(),
      'formRef': formRef.trim(),
      'note': note.trim(),
    });

/// Supersedes an earlier entry (a mistake). The old entry stays in the log,
/// hashed and visible; replay drops it from the active views.
PendingEvent voidEvent({required int targetIndex, required String reason}) =>
    PendingEvent(Kinds.voided, <String, Object?>{
      'targetIndex': targetIndex,
      'reason': _req('reason', reason),
    });

// ------------------------------------------------------------- derived views

DateTime _date(Object? iso) =>
    DateTime.tryParse(iso is String ? iso : '') ?? DateTime(0);

class Worker {
  const Worker({
    required this.workerId,
    required this.name,
    required this.trade,
    required this.idRef,
    required this.entryIndex,
  });
  final String workerId;
  final String name;
  final String trade;
  final String idRef;
  final int entryIndex;
}

class ToolboxTalk {
  const ToolboxTalk({
    required this.entryIndex,
    required this.recordedAt,
    required this.heldOn,
    required this.topic,
    required this.conductedBy,
    required this.attendeeIds,
    required this.evidenceNote,
  });
  final int entryIndex;
  final DateTime recordedAt;
  final DateTime heldOn;
  final String topic;
  final String conductedBy;
  final List<String> attendeeIds;
  final String evidenceNote;
}

class PpeIssue {
  const PpeIssue({
    required this.entryIndex,
    required this.workerId,
    required this.item,
    required this.quantity,
    required this.issuedOn,
  });
  final int entryIndex;
  final String workerId;
  final String item;
  final int quantity;
  final DateTime issuedOn;
}

class Induction {
  const Induction({
    required this.entryIndex,
    required this.workerId,
    required this.inductedOn,
    required this.conductedBy,
    required this.topics,
  });
  final int entryIndex;
  final String workerId;
  final DateTime inductedOn;
  final String conductedBy;
  final String topics;
}

class NearMiss {
  const NearMiss({
    required this.entryIndex,
    required this.recordedAt,
    required this.occurredAt,
    required this.description,
    required this.location,
    required this.reportedBy,
  });
  final int entryIndex;
  final DateTime recordedAt;
  final DateTime occurredAt;
  final String description;
  final String location;
  final String reportedBy;
}

class Incident {
  const Incident({
    required this.entryIndex,
    required this.recordedAt,
    required this.occurredAt,
    required this.category,
    required this.description,
    required this.location,
    required this.injuredWorkerId,
    required this.jurisdiction,
    required this.rule,
  });
  final int entryIndex;
  final DateTime recordedAt;
  final DateTime occurredAt;
  final IncidentCategory category;
  final String description;
  final String location;
  final String injuredWorkerId;
  final Jurisdiction jurisdiction;
  final DeadlineRule rule;
}

class IncidentReport {
  const IncidentReport({
    required this.entryIndex,
    required this.incidentIndex,
    required this.reportedAt,
    required this.formRef,
    required this.note,
  });
  final int entryIndex;
  final int incidentIndex;
  final DateTime reportedAt;
  final String formRef;
  final String note;
}

/// Everything the log replays into, plus the queries the UI and the compiled
/// file ask of it.
class RegisterState {
  RegisterState({
    required this.workers,
    required this.talks,
    required this.ppeIssues,
    required this.inductions,
    required this.nearMisses,
    required this.incidents,
    required this.reportsByIncident,
    required this.voidedIndices,
    required this.now,
  });

  final List<Worker> workers;
  final List<ToolboxTalk> talks;
  final List<PpeIssue> ppeIssues;
  final List<Induction> inductions;
  final List<NearMiss> nearMisses;
  final List<Incident> incidents;
  final Map<int, List<IncidentReport>> reportsByIncident;
  final Set<int> voidedIndices;
  final DateTime now;

  Worker? workerById(String id) {
    for (final w in workers) {
      if (w.workerId == id) return w;
    }
    return null;
  }

  /// Shows a worker as the roster name, or a clear marker when the id is not on
  /// the roster — never a blank that reads as "nobody".
  String workerLabel(String id) => workerById(id)?.name ?? '[removed worker $id]';

  /// The earliest report against an incident, or `null`.
  IncidentReport? earliestReport(int incidentIndex) {
    final list = reportsByIncident[incidentIndex];
    if (list == null || list.isEmpty) return null;
    final sorted = [...list]
      ..sort((a, b) => a.reportedAt.compareTo(b.reportedAt));
    return sorted.first;
  }

  DeadlineAssessment assess(Incident incident) => assessDeadline(
        occurredAt: incident.occurredAt,
        rule: incident.rule,
        reportedAt: earliestReport(incident.entryIndex)?.reportedAt,
        now: now,
      );

  static RegisterState fromEntries(
      List<RegisterEntry> entries, DateTime now) {
    final voided = <int>{};
    for (final e in entries) {
      if (e.kind == Kinds.voided) {
        final t = e.data['targetIndex'];
        if (t is int) voided.add(t);
      }
    }

    final workerMap = <String, Worker>{};
    final talks = <ToolboxTalk>[];
    final ppe = <PpeIssue>[];
    final inductions = <Induction>[];
    final nearMisses = <NearMiss>[];
    final incidents = <Incident>[];
    final reports = <int, List<IncidentReport>>{};

    for (final e in entries) {
      if (voided.contains(e.index)) continue;
      final d = e.data;
      switch (e.kind) {
        case Kinds.worker:
          final id = d['workerId'] as String? ?? '';
          if (id.isEmpty) break;
          workerMap[id] = Worker(
            workerId: id,
            name: d['name'] as String? ?? '',
            trade: d['trade'] as String? ?? '',
            idRef: d['idRef'] as String? ?? '',
            entryIndex: e.index,
          );
        case Kinds.toolboxTalk:
          talks.add(ToolboxTalk(
            entryIndex: e.index,
            recordedAt: e.recordedAt,
            heldOn: _date(d['heldOn']),
            topic: d['topic'] as String? ?? '',
            conductedBy: d['conductedBy'] as String? ?? '',
            attendeeIds: (d['attendeeIds'] as List?)
                    ?.whereType<String>()
                    .toList() ??
                const <String>[],
            evidenceNote: d['evidenceNote'] as String? ?? '',
          ));
        case Kinds.ppeIssue:
          ppe.add(PpeIssue(
            entryIndex: e.index,
            workerId: d['workerId'] as String? ?? '',
            item: d['item'] as String? ?? '',
            quantity: d['quantity'] is int ? d['quantity'] as int : 0,
            issuedOn: _date(d['issuedOn']),
          ));
        case Kinds.induction:
          inductions.add(Induction(
            entryIndex: e.index,
            workerId: d['workerId'] as String? ?? '',
            inductedOn: _date(d['inductedOn']),
            conductedBy: d['conductedBy'] as String? ?? '',
            topics: d['topics'] as String? ?? '',
          ));
        case Kinds.nearMiss:
          nearMisses.add(NearMiss(
            entryIndex: e.index,
            recordedAt: e.recordedAt,
            occurredAt: _date(d['occurredAt']),
            description: d['description'] as String? ?? '',
            location: d['location'] as String? ?? '',
            reportedBy: d['reportedBy'] as String? ?? '',
          ));
        case Kinds.incident:
          incidents.add(Incident(
            entryIndex: e.index,
            recordedAt: e.recordedAt,
            occurredAt: _date(d['occurredAt']),
            category: IncidentCategory.fromCode(d['category'] as String?),
            description: d['description'] as String? ?? '',
            location: d['location'] as String? ?? '',
            injuredWorkerId: d['injuredWorkerId'] as String? ?? '',
            jurisdiction: Jurisdiction.fromCode(d['jurisdiction'] as String?),
            rule: DeadlineRule.fromJson(d['rule']),
          ));
        case Kinds.incidentReport:
          final target = d['incidentIndex'];
          if (target is! int) break;
          (reports[target] ??= <IncidentReport>[]).add(IncidentReport(
            entryIndex: e.index,
            incidentIndex: target,
            reportedAt: _date(d['reportedAt']),
            formRef: d['formRef'] as String? ?? '',
            note: d['note'] as String? ?? '',
          ));
      }
    }

    return RegisterState(
      workers: workerMap.values.toList(growable: false),
      talks: talks,
      ppeIssues: ppe,
      inductions: inductions,
      nearMisses: nearMisses,
      incidents: incidents,
      reportsByIncident: reports,
      voidedIndices: voided,
      now: now,
    );
  }
}
