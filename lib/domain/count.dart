/// Parsing a typed whole-number quantity (PPE pieces issued, people inducted).
///
/// Quantities a safety audit reconciles against stores records must be exact
/// integers. A comma in a quantity is almost always a slip, not grouping, so
/// this parser is deliberately strict: it accepts plain digits and, at most,
/// well-formed thousands grouping, and refuses anything else loudly instead of
/// guessing. "1,5" does not become 15, and "12.5 hard hats" is rejected, not
/// rounded.
///
/// Pure Dart: nothing in `lib/domain/` imports Flutter.
library;

/// The most pieces one issue line may record. Larger is a slipped key, not a
/// real site issue; it also keeps the value well inside a safe `int`.
const int maxCount = 100000;

/// Reads [raw] as a whole count, or returns a [CountError] explaining why not.
///
/// Accepts: `25`, `1000`, `1,000` (international grouping) and `1,00,000`
/// (Indian grouping). Rejects: empty, zero, negatives, decimals, letters, and
/// any comma that is not well-formed grouping (`1,5`, `10,00`, `1,0000`).
Object /* int | CountError */ parseCount(String raw) {
  final s = raw.trim();
  if (s.isEmpty) return const CountError('Enter a number.');
  if (s.contains('.')) {
    return CountError('Enter a whole number of pieces, not "$s".');
  }

  final String digits;
  if (s.contains(',')) {
    if (!_isWellFormedGrouping(s)) {
      return CountError(
        '"$s" is not a valid number. Write it like 1000 or '
        '1,000 (or 1,00,000).',
      );
    }
    digits = s.replaceAll(',', '');
  } else {
    digits = s;
  }

  if (!RegExp(r'^\d+$').hasMatch(digits)) {
    return CountError('"$s" is not a whole number.');
  }
  final value = int.tryParse(digits);
  if (value == null || value > maxCount) {
    return CountError(
      'That is larger than this tool will record '
      '(max $maxCount).',
    );
  }
  if (value == 0) return const CountError('A quantity must be at least 1.');
  return value;
}

/// True when [s] is digits grouped the Indian way (`1,00,000`: last group 3,
/// the rest 2) or the international way (`1,000,000`: every group 3), with a
/// non-empty lead group.
bool _isWellFormedGrouping(String s) {
  final groups = s.split(',');
  if (groups.length < 2) return false;
  for (final g in groups) {
    if (g.isEmpty || !RegExp(r'^\d+$').hasMatch(g)) return false;
  }
  final lead = groups.first;
  if (lead.isEmpty || lead.length > 3) return false;
  final last = groups.last;
  if (last.length != 3) return false;
  // Middle groups: 3 for international, 2 for Indian — but not a mix.
  final middles = groups.sublist(1, groups.length - 1);
  if (middles.isEmpty) return lead.length <= 3; // e.g. 1,000 or 999,000
  final allThree = middles.every((g) => g.length == 3);
  final allTwo = middles.every((g) => g.length == 2);
  if (allThree) return true; // international 1,000,000
  if (allTwo) return lead.length <= 2; // Indian 1,00,000 / 12,34,567
  return false;
}

/// Why a typed quantity could not be read. Carries a message meant for the
/// user, so a bad quantity is refused with a reason rather than silently
/// becoming some other number.
class CountError {
  const CountError(this.message);
  final String message;
  @override
  String toString() => message;
}
