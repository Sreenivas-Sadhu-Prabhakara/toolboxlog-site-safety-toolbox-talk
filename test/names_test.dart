import 'package:toolboxlog/domain/names.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('normalizeName', () {
    test('ignores case, spaces and punctuation', () {
      expect(normalizeName('A. Rao'), normalizeName('a rao'));
      expect(normalizeName('A. Rao'), normalizeName('ARao'));
      expect(normalizeName('Ramu'), normalizeName('ramu'));
      expect(normalizeName('Room 1'), normalizeName('Room1'));
    });

    test('keeps non-Latin letters and digits', () {
      expect(normalizeName('राम'), isNotEmpty);
      expect(normalizeName('Worker 7'), 'worker7');
    });
  });

  group('lookAlikes', () {
    test('flags a name that collapses to one already on the roster', () {
      final hits = lookAlikes('ramu', const ['Ramu', 'Nena', 'A. Rao']);
      expect(hits, ['Ramu']);
    });

    test('flags spacing and punctuation variants', () {
      final hits = lookAlikes('Asha Rao', const ['A.Rao']);
      // "asharao" != "arao", so these are NOT look-alikes: the tool only warns
      // on a true normalized collision, not on any resemblance.
      expect(hits, isEmpty);
      final dup = lookAlikes('a rao', const ['A. Rao']);
      expect(dup, ['A. Rao']);
    });

    test('an empty candidate warns about nothing', () {
      expect(lookAlikes('   ', const ['Ramu']), isEmpty);
    });
  });
}
