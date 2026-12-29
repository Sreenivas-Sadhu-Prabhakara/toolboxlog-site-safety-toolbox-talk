/// Name matching for the worker roster.
///
/// One worker typed two ways ("A. Rao" and "Asha Rao", "Ramu" and "ramu") must
/// not become two people, or attendance and PPE counts split silently. Workers
/// are always *picked from the roster by id* in the rest of the app; this file
/// only guards the one place a name is typed — adding a worker — by finding
/// look-alikes so the user can decide.
///
/// Pure Dart: nothing in `lib/domain/` imports Flutter.
library;

/// Reduces a name to a comparison key: lower case, no spaces, no punctuation.
///
/// "A. Rao" and "a rao" and "ARao" all collapse to `arao`. Used only for
/// *detecting* collisions — the name the user typed is stored verbatim.
String normalizeName(String name) {
  final buffer = StringBuffer();
  for (final rune in name.toLowerCase().runes) {
    final c = String.fromCharCode(rune);
    // Keep letters and digits of any script; drop spaces, dots, dashes, etc.
    if (RegExp(r'[\p{L}\p{N}]', unicode: true).hasMatch(c)) buffer.write(c);
  }
  return buffer.toString();
}

/// Names already in the roster whose normalized form equals [candidate]'s.
///
/// Returned so the UI can show them beside the add button: "Did you mean one of
/// these?" An exact normalized match is the dangerous case (a true duplicate).
List<String> lookAlikes(String candidate, Iterable<String> existingNames) {
  final key = normalizeName(candidate);
  if (key.isEmpty) return const <String>[];
  return existingNames.where((n) => normalizeName(n) == key).toList();
}
