/// Mã ID hiển thị cho cây (FR1.5): tiền tố + số thứ tự 4 chữ số, ví dụ KL-0007.
/// Định dạng cuối cùng là câu hỏi Q5 của PRD; đây là định dạng tạm.
const plantCodePrefix = 'KL-';

final _codePattern = RegExp(r'^KL-(\d+)$');

/// Mã kế tiếp: lớn hơn mã lớn nhất đang có. Bỏ qua mã do người dùng tự đặt
/// không theo định dạng, và không dùng lại số của cây đã xoá.
String nextPlantCode(Iterable<String> existingCodes) {
  var maxNumber = 0;
  for (final code in existingCodes) {
    final match = _codePattern.firstMatch(code);
    if (match == null) continue;
    final n = int.parse(match.group(1)!);
    if (n > maxNumber) maxNumber = n;
  }
  return '$plantCodePrefix${(maxNumber + 1).toString().padLeft(4, '0')}';
}
