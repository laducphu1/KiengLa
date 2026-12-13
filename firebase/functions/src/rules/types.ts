import type { Condition } from '../care/model.js';

/** Các tình huống bộ đánh giá nhận ra được (PRD bảng 8.5). */
export type Situation = 'heavy_rain' | 'long_rain' | 'after_long_rain' | 'heat_dry';

export type FertilizeAction = 'postpone' | 'catch_up' | 'avoid_midday';

export interface Thresholds {
  /** Tổng mưa 24 giờ tới từ mức này là "mưa lớn". */
  heavyRainMm: number;
  /** Ngày có tổng mưa từ mức này là "ngày mưa". */
  rainDayMm: number;
  /** Số ngày mưa liên tiếp tính là "mưa kéo dài". */
  longRainDays: number;
  /** Nhiệt độ cao nhất trong 24 giờ tới từ mức này là "nắng nóng". */
  hotTempC: number;
  /** Độ ẩm thấp nhất trong 24 giờ tới từ mức này trở xuống là "khô". */
  dryHumidityPct: number;
  /**
   * Mưa kéo dài và nắng nóng thường kéo nhiều ngày liền. Trong một đợt, chỉ nhắc thành
   * việc mỗi chừng này ngày; các ngày khác lời khuyên vẫn hiện và vẫn ảnh hưởng việc bón
   * phân nhưng không tạo việc, không gửi thông báo. Thiếu (bộ quy tắc v1) thì nhắc mỗi ngày.
   */
  repeatEveryDays?: number;
}

export interface Rule {
  id: string;
  situation: Situation;
  /** Tên ngắn hiện trên thẻ thời tiết. */
  title: string;
  /** Việc cho từng loại vùng; thiếu loại nào thì vùng đó không có việc. */
  advice: Partial<Record<Condition, string>>;
  fertilize?: { action: FertilizeAction; text: string };
}

/** Bộ quy tắc có số phiên bản; lưu ở rules/{version} để chỉnh từ xa. */
export interface RuleSet {
  version: number;
  thresholds: Thresholds;
  rules: Rule[];
}

/** Một quy tắc đang áp dụng, kèm lý do cụ thể (FR4.7). */
export interface ActiveAdvice {
  ruleId: string;
  ruleVersion: number;
  situation: Situation;
  title: string;
  reason: string;
  /** false: đang trong đợt nhưng hôm nay không nhắc thành việc (xem repeatEveryDays). */
  remind: boolean;
  advice: Partial<Record<Condition, string>>;
  fertilize?: { action: FertilizeAction; text: string };
}

export interface WeatherSummary {
  /** Ngày đánh giá, "YYYY-MM-DD". */
  date: string;
  next24hRainMm: number;
  next24hTempMaxC: number;
  next24hHumidityMinPct: number;
  /** Số ngày mưa liên tiếp tới đây, tính cả hôm nay. */
  rainDaysAhead: number;
}

export interface WeatherAdvice {
  /** Giờ địa phương lúc đánh giá, "YYYY-MM-DDTHH:mm". */
  evaluatedAt: string;
  ruleVersion: number;
  /** true khi dự báo 24 giờ tới không đủ để đánh giá. */
  missing: boolean;
  summary: WeatherSummary | null;
  active: ActiveAdvice[];
}
