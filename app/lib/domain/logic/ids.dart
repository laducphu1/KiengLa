import 'dart:math';

const _alphabet =
    'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789';
final _random = Random.secure();

/// ID ngẫu nhiên 20 ký tự, tạo ngay trên máy. Vì ID có trước khi ghi, ghi lại
/// cùng một bản ghi khi mất mạng không sinh bản trùng (rủi ro đồng bộ, GĐ1).
String newId() =>
    String.fromCharCodes(Iterable.generate(
        20, (_) => _alphabet.codeUnitAt(_random.nextInt(_alphabet.length))));
