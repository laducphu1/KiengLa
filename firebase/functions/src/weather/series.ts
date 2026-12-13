// Chuỗi thời tiết đã chuẩn hoá, giờ địa phương Việt Nam.

export interface HourlyWeather {
  /** "YYYY-MM-DDTHH:00" */
  time: string;
  precipMm: number;
  tempC: number;
  humidityPct: number;
}

export interface DailyWeather {
  /** "YYYY-MM-DD" */
  date: string;
  precipMm: number;
  tempMaxC: number;
  tempMinC: number;
}

export interface WeatherSeries {
  city: string;
  /** Thời điểm lấy dữ liệu, ISO UTC. */
  fetchedAt: string;
  /** Vài ngày đã qua (số liệu đo) và các ngày tới (dự báo), theo thứ tự. */
  days: DailyWeather[];
  hours: HourlyWeather[];
}
