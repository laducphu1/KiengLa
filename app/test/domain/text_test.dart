import 'package:flutter_test/flutter_test.dart';
import 'package:kieng_la/domain/logic/text.dart';
import 'package:kieng_la/domain/models/plant.dart';

void main() {
  Plant plant(String name, {String code = 'KL-0001', String? seller}) => Plant(
        id: code,
        code: code,
        cultivarName: name,
        purchaseDate: DateTime(2026, 1, 1),
        seller: seller,
      );

  test('foldText bỏ dấu, chữ thường, gộp khoảng trắng', () {
    expect(foldText('  Môn  Đốm   TRẮNG '), 'mon dom trang');
    expect(foldText('Phượng Vĩ'), 'phuong vi');
  });

  group('plantMatches', () {
    final p = plant('Anthurium Clarinervium', code: 'KL-0007', seller: 'Vườn Hương');

    test('rỗng thì khớp mọi cây', () => expect(plantMatches(p, '  '), isTrue));
    test('theo tên, không phân biệt hoa thường',
        () => expect(plantMatches(p, 'clari'), isTrue));
    test('theo mã ID', () => expect(plantMatches(p, 'kl-0007'), isTrue));
    test('theo người bán, không dấu', () => expect(plantMatches(p, 'vuon huong'), isTrue));
    test('mọi từ phải khớp', () {
      expect(plantMatches(p, 'anth clar'), isTrue);
      expect(plantMatches(p, 'anth monstera'), isFalse);
    });
  });

  group('suggestCultivarNames', () {
    const names = [
      'Anthurium clarinervium',
      'anthurium CLARINERVIUM', // trùng, khác hoa thường
      'Anthurium crystallinum',
      'Philodendron gloriosum',
      'Monstera Thai Constellation',
    ];

    test('bắt đầu bằng chuỗi gõ đứng trước, bỏ trùng', () {
      expect(suggestCultivarNames(names, 'anthu'),
          ['Anthurium clarinervium', 'Anthurium crystallinum']);
    });

    test('chứa chuỗi gõ đứng sau nhóm bắt đầu bằng', () {
      expect(suggestCultivarNames(['Thai Monstera', ...names], 'mon'),
          ['Monstera Thai Constellation', 'Thai Monstera']);
    });

    test('đã gõ đúng một tên thì không gợi ý lại chính nó', () {
      expect(suggestCultivarNames(names, 'Philodendron gloriosum'), isEmpty);
    });

    test('rỗng thì không gợi ý; tôn trọng giới hạn', () {
      expect(suggestCultivarNames(names, ''), isEmpty);
      expect(suggestCultivarNames(names, 'a', limit: 1).length, 1);
    });
  });

  group('định dạng', () {
    test('ngày', () {
      expect(formatDate(DateTime(2026, 3, 5)), '05/03/2026');
      expect(formatMonthYear(DateTime(2026, 3, 5)), '03/2026');
    });

    test('thời gian đã nuôi', () {
      final today = DateTime(2026, 12, 11);
      expect(formatOwned(DateTime(2026, 12, 1), today), 'Mới mua');
      expect(formatOwned(DateTime(2026, 3, 12), today), 'Nuôi 8 tháng');
      expect(formatOwned(DateTime(2024, 12, 1), today), 'Nuôi 2 năm');
      expect(formatOwned(DateTime(2024, 9, 1), today), 'Nuôi 2 năm 3 tháng');
    });

    test('tiền', () {
      expect(formatVnd(450000), '450.000 đ');
      expect(formatVnd(1200000), '1.200.000 đ');
      expect(formatVnd(500), '500 đ');
      expect(parseVnd('450.000đ'), 450000);
      expect(parseVnd('abc'), isNull);
    });
  });
}
