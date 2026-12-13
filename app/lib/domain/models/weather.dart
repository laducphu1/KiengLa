import 'package:equatable/equatable.dart';

import 'space.dart';

/// Việc với bón phân mà một quy tắc thời tiết khuyên.
enum FertilizeAction { postpone, catchUp, avoidMidday }

/// Một quy tắc thời tiết đang áp dụng; do Cloud Functions đánh giá (M4).
/// Ứng dụng không tự đánh giá quy tắc, chỉ ghép lời khuyên với vùng của người dùng.
class ActiveAdvice extends Equatable {
  const ActiveAdvice({
    required this.ruleId,
    required this.ruleVersion,
    required this.title,
    required this.reason,
    required this.advice,
    this.remind = true,
    this.fertilizeAction,
    this.fertilizeText,
  });

  final String ruleId;
  final int ruleVersion;
  final String title;

  /// Lý do ngắn, ví dụ "Dự báo mưa 48 mm trong 24 giờ tới" (FR4.7).
  final String reason;

  /// Việc cho từng loại vùng; thiếu loại nào thì vùng đó không có việc.
  final Map<ZoneCondition, String> advice;

  /// false: đang trong một đợt (mưa kéo dài, nắng nóng) nhưng hôm nay không nhắc
  /// thành việc; lời khuyên vẫn hiện và vẫn ảnh hưởng việc bón phân (quy tắc v2).
  final bool remind;
  final FertilizeAction? fertilizeAction;
  final String? fertilizeText;

  @override
  List<Object?> get props =>
      [ruleId, ruleVersion, title, reason, advice, remind, fertilizeAction, fertilizeText];
}

class WeatherSummary extends Equatable {
  const WeatherSummary({
    required this.next24hRainMm,
    required this.next24hTempMaxC,
    required this.next24hHumidityMinPct,
    required this.rainDaysAhead,
  });

  final double next24hRainMm;
  final double next24hTempMaxC;
  final int next24hHumidityMinPct;
  final int rainDaysAhead;

  @override
  List<Object?> get props =>
      [next24hRainMm, next24hTempMaxC, next24hHumidityMinPct, rainDaysAhead];
}

/// Tài liệu weather/{thành phố}: dự báo mới nhất và lời khuyên đã đánh giá.
class WeatherSnapshot extends Equatable {
  const WeatherSnapshot({
    required this.fetchedAt,
    required this.missing,
    this.summary,
    this.active = const [],
  });

  final DateTime fetchedAt;

  /// Dự báo không đủ để đánh giá.
  final bool missing;
  final WeatherSummary? summary;
  final List<ActiveAdvice> active;

  /// Dự báo cũ hơn 12 giờ coi như thiếu dữ liệu (FR4.6).
  static const staleAfter = Duration(hours: 12);

  bool isUsableAt(DateTime now) =>
      !missing && summary != null && now.difference(fetchedAt) < staleAfter;

  @override
  List<Object?> get props => [fetchedAt, missing, summary, active];
}
