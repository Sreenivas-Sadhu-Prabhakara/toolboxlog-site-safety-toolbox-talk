import 'package:toolboxlog/domain/count.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('parseCount accepts', () {
    test('plain digits', () => expect(parseCount('25'), 25));
    test('international grouping', () {
      expect(parseCount('1,000'), 1000);
      expect(parseCount('100,000'), 100000); // equals the cap, allowed
    });
    test('Indian grouping', () {
      expect(parseCount('1,00,000'), 100000);
      expect(parseCount('12,345'), 12345);
    });
    test('surrounding spaces', () => expect(parseCount('  12  '), 12));
  });

  group('parseCount refuses', () {
    test('a decimal', () => expect(parseCount('12.5'), isA<CountError>()));
    test('a lone comma that is not grouping', () {
      expect(parseCount('1,5'), isA<CountError>());
      expect(parseCount('10,00'), isA<CountError>());
      expect(parseCount('1,0000'), isA<CountError>());
    });
    test(
      'a mixed grouping',
      () => expect(parseCount('1,00,0000'), isA<CountError>()),
    );
    test('letters', () => expect(parseCount('ten'), isA<CountError>()));
    test('empty', () => expect(parseCount(''), isA<CountError>()));
    test('zero', () => expect(parseCount('0'), isA<CountError>()));
    test('over the cap', () => expect(parseCount('100001'), isA<CountError>()));
  });

  test('a refused value never silently becomes another number', () {
    // The three real slips from the field.
    expect(parseCount('1,5'), isA<CountError>()); // must NOT be 15
    expect(parseCount('1,00,00'), isA<CountError>()); // must NOT be 10000
    expect(parseCount('80,50'), isA<CountError>()); // must NOT be 8050
  });
}
