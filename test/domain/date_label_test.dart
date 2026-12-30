import 'package:app/domain/date_label.dart';
import 'package:app/domain/local_date.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

void main() {
  test('date label follows locale', () async {
    await initializeDateFormatting();
    expect(dateLabel(const LocalDate(2026, 10, 3), 'de'), 'Sa., 3. Okt. 2026');
    expect(dateLabel(const LocalDate(2026, 10, 3), 'en_US'), 'Sat, Oct 3, 2026');
  });
}
