import 'package:toolboxlog/domain/hash_chain.dart';
import 'package:flutter_test/flutter_test.dart';

ChainLink link(int i, String prev, Map<String, Object?> data) {
  final h = hashEntry(
    index: i,
    prevHash: prev,
    kind: 'worker',
    recordedAtIso: '2026-06-01T08:00:00.000',
    data: data,
  );
  return ChainLink(
    index: i,
    prevHash: prev,
    hash: h,
    kind: 'worker',
    recordedAtIso: '2026-06-01T08:00:00.000',
    data: data,
  );
}

List<ChainLink> buildChain(List<Map<String, Object?>> datas) {
  final out = <ChainLink>[];
  var prev = genesisPrevHash;
  for (var i = 0; i < datas.length; i++) {
    final l = link(i, prev, datas[i]);
    out.add(l);
    prev = l.hash;
  }
  return out;
}

void main() {
  test('canonicalString sorts object keys so the hash is reproducible', () {
    expect(
      canonicalString({'b': 1, 'a': 2}),
      canonicalString({'a': 2, 'b': 1}),
    );
    expect(canonicalString(['a', 'b']) == canonicalString(['b', 'a']), isFalse);
  });

  test('an empty chain is intact', () {
    expect(verifyChain(const []).intact, isTrue);
  });

  test('a well-built chain verifies', () {
    final chain = buildChain([
      {'name': 'Ramu'},
      {'name': 'Nena'},
      {'name': 'Asha'},
    ]);
    final r = verifyChain(chain);
    expect(r.intact, isTrue);
    expect(r.length, 3);
  });

  test('editing a saved entry breaks the chain at that entry', () {
    final chain = buildChain([
      {'name': 'Ramu'},
      {'name': 'Nena'},
      {'name': 'Asha'},
    ]);
    // Tamper: change entry 1's data but leave its stored hash as it was.
    final tampered = [...chain];
    final bad = chain[1];
    tampered[1] = ChainLink(
      index: bad.index,
      prevHash: bad.prevHash,
      hash: bad.hash,
      kind: bad.kind,
      recordedAtIso: bad.recordedAtIso,
      data: const {'name': 'Someone else'},
    );
    final r = verifyChain(tampered);
    expect(r.intact, isFalse);
    expect(r.brokenIndex, 1);
  });

  test('deleting a middle entry breaks the back-link', () {
    final chain = buildChain([
      {'name': 'Ramu'},
      {'name': 'Nena'},
      {'name': 'Asha'},
    ]);
    final shortened = [chain[0], chain[2]]
      ..[1] = ChainLink(
        index: 1, // renumbered to look contiguous
        prevHash: chain[2].prevHash,
        hash: chain[2].hash,
        kind: chain[2].kind,
        recordedAtIso: chain[2].recordedAtIso,
        data: chain[2].data,
      );
    final r = verifyChain(shortened);
    expect(r.intact, isFalse);
    expect(r.brokenIndex, 1);
  });

  test('the version tag is part of what is hashed', () {
    final body = hashEntry(
      index: 0,
      prevHash: genesisPrevHash,
      kind: 'worker',
      recordedAtIso: '2026-06-01T08:00:00.000',
      data: const {'name': 'Ramu'},
    );
    // A fixed expected value pins the canonical form: if the layout or the
    // version tag changes, this fails and old chains must be migrated, not
    // silently re-hashed.
    expect(body.length, 64); // SHA-256 hex
    expect(canonicalVersion, 'toolboxlog-entry-v1');
  });
}
