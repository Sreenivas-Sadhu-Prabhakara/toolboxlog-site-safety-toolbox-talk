/// The tamper-evident hash chain under the safety register.
///
/// Every entry carries the SHA-256 hash of the previous entry plus its own
/// canonical content. Change any saved entry — a date, an attendance list, a
/// deadline snapshot — and its hash, and every hash after it, stops matching.
/// [verifyChain] re-walks the chain and names the first index that no longer
/// agrees, so a hand-edited register file cannot pass as untouched.
///
/// Pure Dart: nothing in `lib/domain/` imports Flutter.
library;

import 'dart:convert';

import 'package:crypto/crypto.dart';

/// Tag baked into every hashed line. Bump this ONLY with a new field layout,
/// and keep old entries verifying under the version they were written with, so
/// adding a field later never makes existing chains read as broken.
const String canonicalVersion = 'toolboxlog-entry-v1';

/// What the very first entry hashes its "previous" against. A fixed, visible
/// anchor so index 0 is chained like every other entry.
const String genesisPrevHash = 'toolboxlog-genesis';

/// Deterministic string form of a JSON-like value: object keys sorted, lists
/// kept in order, strings JSON-escaped. Two values that are equal produce the
/// same bytes on every machine, which is what makes the hash reproducible.
String canonicalString(Object? value) {
  if (value == null) return 'null';
  if (value is String) return jsonEncode(value);
  if (value is bool) return value ? 'true' : 'false';
  if (value is int) return value.toString();
  if (value is List) {
    return '[${value.map(canonicalString).join(',')}]';
  }
  if (value is Map) {
    final keys = value.keys.map((k) => k.toString()).toList()..sort();
    return '{${keys.map((k) => '${jsonEncode(k)}:'
        '${canonicalString(value[k])}').join(',')}}';
  }
  throw ArgumentError.value(value, 'value', 'not canonicalizable');
}

/// The hash an entry at [index] must carry, given its [prevHash] and its
/// content ([kind], [recordedAtIso] and [data]).
String hashEntry({
  required int index,
  required String prevHash,
  required String kind,
  required String recordedAtIso,
  required Map<String, Object?> data,
}) {
  final body = canonicalString(<String, Object?>{
    'version': canonicalVersion,
    'index': index,
    'prevHash': prevHash,
    'kind': kind,
    'recordedAt': recordedAtIso,
    'data': data,
  });
  return sha256.convert(utf8.encode(body)).toString();
}

/// The outcome of re-walking a chain.
class ChainResult {
  const ChainResult.ok(this.length)
    : intact = true,
      brokenIndex = null,
      reason = null;
  const ChainResult.broken(this.brokenIndex, this.reason, this.length)
    : intact = false;

  /// True when every entry's hash and back-link agree.
  final bool intact;

  /// The first index that does not agree, or `null` when [intact].
  final int? brokenIndex;

  /// Why that index failed, for the user.
  final String? reason;

  /// How many entries were walked.
  final int length;
}

/// One entry as the verifier needs to see it: its stored hash and back-link,
/// plus the content those were supposed to cover.
class ChainLink {
  const ChainLink({
    required this.index,
    required this.prevHash,
    required this.hash,
    required this.kind,
    required this.recordedAtIso,
    required this.data,
  });
  final int index;
  final String prevHash;
  final String hash;
  final String kind;
  final String recordedAtIso;
  final Map<String, Object?> data;
}

/// Re-computes every hash and back-link and reports the first break.
///
/// An empty chain is intact. Index numbering, back-links and content are all
/// checked, so inserting, deleting, reordering or editing an entry is caught.
ChainResult verifyChain(List<ChainLink> links) {
  var expectedPrev = genesisPrevHash;
  for (var i = 0; i < links.length; i++) {
    final link = links[i];
    if (link.index != i) {
      return ChainResult.broken(
        i,
        'entry is numbered ${link.index}, should be $i',
        links.length,
      );
    }
    if (link.prevHash != expectedPrev) {
      return ChainResult.broken(
        i,
        'its back-link does not match the entry before it',
        links.length,
      );
    }
    final recomputed = hashEntry(
      index: i,
      prevHash: link.prevHash,
      kind: link.kind,
      recordedAtIso: link.recordedAtIso,
      data: link.data,
    );
    if (recomputed != link.hash) {
      return ChainResult.broken(
        i,
        'its contents were changed after it was recorded',
        links.length,
      );
    }
    expectedPrev = link.hash;
  }
  return ChainResult.ok(links.length);
}
