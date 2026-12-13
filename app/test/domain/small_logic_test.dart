import 'package:flutter_test/flutter_test.dart';
import 'package:kieng_la/domain/logic/dates.dart';
import 'package:kieng_la/domain/logic/plant_code.dart';

void main() {
  group('nextPlantCode', () {
    test('mã đầu tiên', () => expect(nextPlantCode([]), 'KL-0001'));

    test('lớn hơn mã lớn nhất, không lấp chỗ trống', () {
      expect(nextPlantCode(['KL-0001', 'KL-0007', 'KL-0003']), 'KL-0008');
    });

    test('bỏ qua mã tự đặt không theo định dạng', () {
      expect(nextPlantCode(['ANTH-01', 'KL-0002']), 'KL-0003');
    });

    test('vượt 4 chữ số vẫn chạy', () {
      expect(nextPlantCode(['KL-9999']), 'KL-10000');
    });
  });

  group('dates', () {
    test('daysBetween theo ngày lịch, bỏ giờ', () {
      expect(daysBetween(DateTime(2026, 12, 10, 23, 59), DateTime(2026, 12, 11, 0, 1)), 1);
      expect(daysBetween(DateTime(2026, 12, 11), DateTime(2026, 12, 4)), -7);
    });

    test('monthsOwned làm tròn xuống, không âm', () {
      expect(monthsOwned(DateTime(2026, 3, 12), DateTime(2026, 12, 11)), 8);
      expect(monthsOwned(DateTime(2026, 3, 12), DateTime(2026, 12, 12)), 9);
      expect(monthsOwned(DateTime(2026, 12, 20), DateTime(2026, 12, 11)), 0);
    });
  });
}
