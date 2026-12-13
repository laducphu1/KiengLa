import '../models/plant.dart';
import 'dates.dart';

const _from = 'àáạảãâầấậẩẫăằắặẳẵèéẹẻẽêềếệểễìíịỉĩòóọỏõôồốộổỗơờớợởỡùúụủũưừứựửữỳýỵỷỹđ';
const _to = 'aaaaaaaaaaaaaaaaaeeeeeeeeeeeiiiiiooooooooooooooooouuuuuuuuuuuyyyyyd';

/// Chữ thường, bỏ dấu tiếng Việt, gộp khoảng trắng. Để gõ "mon" vẫn tìm ra "Môn".
String foldText(String s) {
  final lower = s.toLowerCase().trim();
  final buf = StringBuffer();
  var lastWasSpace = false;
  for (final rune in lower.runes) {
    var ch = String.fromCharCode(rune);
    final i = _from.indexOf(ch);
    if (i >= 0) ch = _to[i];
    final isSpace = ch.trim().isEmpty;
    if (isSpace && lastWasSpace) continue;
    buf.write(isSpace ? ' ' : ch);
    lastWasSpace = isSpace;
  }
  return buf.toString();
}

/// Cây khớp ô tìm kiếm nếu mọi từ gõ vào đều xuất hiện trong tên dòng, mã ID,
/// tên khoa học, người bán hoặc ghi chú (không phân biệt hoa thường, dấu).
bool plantMatches(Plant plant, String query) {
  final words = foldText(query).split(' ').where((w) => w.isNotEmpty);
  if (words.isEmpty) return true;
  final haystack = foldText([
    plant.cultivarName,
    plant.code,
    plant.scientificName ?? '',
    plant.seller ?? '',
    plant.notes ?? '',
  ].join(' '));
  return words.every(haystack.contains);
}

/// Gợi ý tên dòng đã dùng (FR1.3): tên bắt đầu bằng chuỗi gõ đứng trước, tên
/// chứa chuỗi gõ đứng sau; mỗi nhóm theo thứ tự chữ cái. Bỏ trùng không phân
/// biệt hoa thường, giữ cách viết gặp đầu tiên.
List<String> suggestCultivarNames(
  Iterable<String> existingNames,
  String query, {
  int limit = 5,
}) {
  final q = foldText(query);
  if (q.isEmpty) return const [];
  final unique = <String, String>{};
  for (final name in existingNames) {
    final key = foldText(name);
    if (key.isEmpty) continue;
    unique.putIfAbsent(key, () => name.trim());
  }
  final starts = <String>[];
  final contains = <String>[];
  unique.forEach((key, name) {
    if (key == q) return; // đã gõ đúng tên này, không cần gợi ý
    if (key.startsWith(q)) {
      starts.add(name);
    } else if (key.contains(q)) {
      contains.add(name);
    }
  });
  int byFolded(String a, String b) => foldText(a).compareTo(foldText(b));
  starts.sort(byFolded);
  contains.sort(byFolded);
  return [...starts, ...contains].take(limit).toList();
}

// ---- Định dạng hiển thị -----------------------------------------------------

String _two(int n) => n.toString().padLeft(2, '0');

String formatDate(DateTime d) => '${_two(d.day)}/${_two(d.month)}/${d.year}';

String formatMonthYear(DateTime d) => '${_two(d.month)}/${d.year}';

/// "Mới mua" (dưới 1 tháng) hoặc "Nuôi N tháng", từ 24 tháng trở lên ghi năm.
String formatOwned(DateTime purchaseDate, DateTime today) {
  final m = monthsOwned(purchaseDate, today);
  if (m == 0) return 'Mới mua';
  if (m < 24) return 'Nuôi $m tháng';
  final years = m ~/ 12;
  final rest = m % 12;
  return rest == 0 ? 'Nuôi $years năm' : 'Nuôi $years năm $rest tháng';
}

/// 450000 → "450.000 đ".
String formatVnd(int amount) {
  final digits = amount.abs().toString();
  final buf = StringBuffer(amount < 0 ? '-' : '');
  for (var i = 0; i < digits.length; i++) {
    if (i > 0 && (digits.length - i) % 3 == 0) buf.write('.');
    buf.write(digits[i]);
  }
  return '$buf đ';
}

/// Đọc giá người dùng gõ: bỏ mọi ký tự không phải số ("450.000đ" → 450000).
/// Trả về null nếu không có chữ số nào.
int? parseVnd(String input) {
  final digits = input.replaceAll(RegExp(r'[^0-9]'), '');
  return digits.isEmpty ? null : int.parse(digits);
}
