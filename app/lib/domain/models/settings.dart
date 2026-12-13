import 'package:equatable/equatable.dart';

/// Thành phố lấy thời tiết. Giai đoạn 1 chỉ có quy tắc cho Huế (FR4.3);
/// các thành phố khác chọn được nhưng chưa có lời khuyên thời tiết.
enum City {
  hue('Huế', hasWeatherRules: true),
  daNang('Đà Nẵng'),
  haNoi('Hà Nội'),
  hoChiMinh('TP. Hồ Chí Minh');

  const City(this.label, {this.hasWeatherRules = false});

  final String label;
  final bool hasWeatherRules;
}

/// Cài đặt của người dùng; lưu ở tài liệu users/{uid}.
class UserSettings extends Equatable {
  const UserSettings({
    this.city = City.hue,
    this.digestHour = 17,
    this.digestMinute = 0,
    this.onboardingDone = false,
    this.defaultFertilizeDays = 14,
  })  : assert(digestHour >= 0 && digestHour < 24),
        assert(defaultFertilizeDays >= 1 && defaultFertilizeDays <= 365),
        assert(digestMinute >= 0 && digestMinute < 60);

  final City city;

  /// Giờ nhận bản tin, mặc định 17:00 (FR4.1).
  final int digestHour;
  final int digestMinute;

  /// Đã qua màn thiết lập lần đầu (S6) chưa.
  final bool onboardingDone;

  /// Chu kỳ bón cho cây không có chu kỳ riêng và không ở vùng có chu kỳ.
  final int defaultFertilizeDays;

  UserSettings copyWith({
    City? city,
    int? digestHour,
    int? digestMinute,
    bool? onboardingDone,
    int? defaultFertilizeDays,
  }) =>
      UserSettings(
        city: city ?? this.city,
        digestHour: digestHour ?? this.digestHour,
        digestMinute: digestMinute ?? this.digestMinute,
        onboardingDone: onboardingDone ?? this.onboardingDone,
        defaultFertilizeDays: defaultFertilizeDays ?? this.defaultFertilizeDays,
      );

  @override
  List<Object?> get props => [city, digestHour, digestMinute, onboardingDone, defaultFertilizeDays];
}
