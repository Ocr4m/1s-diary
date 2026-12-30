import 'package:app/domain/second_picker.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('picks the loudest/most active window', () {
    final scores = <double>[0.0, 0, 0, 0, 0, 1, 5, 5, 5, 1, 0, 0];
    expect(bestStartMs(scores, 3000), 1250);
  });

  test('shortAndEndClamped', () {
    expect(bestStartMs(<double>[1.0, 1], 600), 0);
    expect(clampStartMs(2900, 3000), 2000);
    expect(clampStartMs(-5, 3000), 0);
    expect(bestStartMs(<double>[], 5000), 2000);
  });

  test('windowScore sums four samples and ignores indices past the end', () {
    final scores = <double>[1.0, 2, 3, 4, 5, 6];
    expect(windowScore(scores, 250), 2 + 3 + 4 + 5);
    expect(windowScore(scores, 1000), 5 + 6);
    expect(windowScore(<double>[], 0), 0);
  });
}
