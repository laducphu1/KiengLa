// Lấy dự báo Open-Meteo (miễn phí, không cần khoá) và chuẩn hoá về WeatherSeries.

import type { WeatherSeries } from './series.js';

export interface CityLocation {
  id: string;
  latitude: number;
  longitude: number;
}

/** Giai đoạn 1 chỉ Huế có quy tắc (FR4.3); các thành phố khác thêm sau. */
export const cities: Record<string, CityLocation> = {
  hue: { id: 'hue', latitude: 16.4637, longitude: 107.5909 },
};

const HOURLY = 'precipitation,temperature_2m,relative_humidity_2m';
const DAILY = 'precipitation_sum,temperature_2m_max,temperature_2m_min';

interface OpenMeteoResponse {
  hourly: { time: string[]; precipitation: (number | null)[]; temperature_2m: (number | null)[]; relative_humidity_2m: (number | null)[] };
  daily: { time: string[]; precipitation_sum: (number | null)[]; temperature_2m_max: (number | null)[]; temperature_2m_min: (number | null)[] };
}

export function forecastUrl(city: CityLocation): string {
  const q = new URLSearchParams({
    latitude: String(city.latitude),
    longitude: String(city.longitude),
    hourly: HOURLY,
    daily: DAILY,
    timezone: 'Asia/Ho_Chi_Minh',
    past_days: '7',
    forecast_days: '7',
  });
  return `https://api.open-meteo.com/v1/forecast?${q}`;
}

/** Dữ liệu lịch sử (đo/tái phân tích) để chạy lại quy tắc. */
export function archiveUrl(city: CityLocation, start: string, end: string): string {
  const q = new URLSearchParams({
    latitude: String(city.latitude),
    longitude: String(city.longitude),
    hourly: HOURLY,
    daily: DAILY,
    timezone: 'Asia/Ho_Chi_Minh',
    start_date: start,
    end_date: end,
  });
  return `https://archive-api.open-meteo.com/v1/archive?${q}`;
}

export function normalize(cityId: string, body: OpenMeteoResponse, fetchedAt: Date): WeatherSeries {
  const n = (v: number | null | undefined) => (typeof v === 'number' ? v : NaN);
  const hours = body.hourly.time
    .map((time, i) => ({
      time,
      precipMm: n(body.hourly.precipitation[i]),
      tempC: n(body.hourly.temperature_2m[i]),
      humidityPct: n(body.hourly.relative_humidity_2m[i]),
    }))
    .filter((h) => !Number.isNaN(h.precipMm) && !Number.isNaN(h.tempC) && !Number.isNaN(h.humidityPct));
  const days = body.daily.time
    .map((date, i) => ({
      date,
      precipMm: n(body.daily.precipitation_sum[i]),
      tempMaxC: n(body.daily.temperature_2m_max[i]),
      tempMinC: n(body.daily.temperature_2m_min[i]),
    }))
    .filter((d) => !Number.isNaN(d.precipMm));
  return { city: cityId, fetchedAt: fetchedAt.toISOString(), days, hours };
}

export async function fetchSeries(url: string, cityId: string, fetchImpl: typeof fetch = fetch): Promise<WeatherSeries> {
  const res = await fetchImpl(url, { signal: AbortSignal.timeout(20_000) });
  if (!res.ok) throw new Error(`Open-Meteo trả ${res.status}`);
  return normalize(cityId, (await res.json()) as OpenMeteoResponse, new Date());
}
