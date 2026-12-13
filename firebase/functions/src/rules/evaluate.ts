// Bộ đánh giá quy tắc thời tiết: hàm thuần, không gọi mạng hay Firestore.

import { addDays, dateOf, shortDate } from '../care/dates.js';
import type { DailyWeather, HourlyWeather, WeatherSeries } from '../weather/series.js';
import type { ActiveAdvice, RuleSet, Situation, Thresholds, WeatherAdvice } from './types.js';

/** Cần ít nhất chừng này giờ dự báo trong 24 giờ tới mới đánh giá. */
const MIN_HOURS = 18;

interface Found {
  situation: Situation;
  reason: string;
  remind: boolean;
}

function round1(v: number): number {
  return Math.round(v * 10) / 10;
}

/** Ngày thứ [n] của một đợt (0 là ngày đầu) có nhắc thành việc không. */
function remindOn(n: number, t: Thresholds): boolean {
  const every = t.repeatEveryDays ?? 1;
  return every <= 1 || n % every === 0;
}

/** Ngày [date] (theo lịch) có nắng nóng và khô không, tính trên số liệu theo giờ. */
function hotDryDay(hours: HourlyWeather[], date: string, t: Thresholds): boolean {
  const day = hours.filter((h) => h.time.startsWith(date));
  if (day.length < MIN_HOURS) return false;
  return Math.max(...day.map((h) => h.tempC)) >= t.hotTempC && Math.min(...day.map((h) => h.humidityPct)) <= t.dryHumidityPct;
}

function next24h(hours: HourlyWeather[], nowLocal: string): HourlyWeather[] {
  const start = `${nowLocal.slice(0, 13)}:00`;
  const endDate = addDays(dateOf(start), 1);
  const end = `${endDate}T${start.slice(11)}`;
  return hours.filter((h) => h.time >= start && h.time < end);
}

/** Chuỗi ngày mưa liên tiếp chứa ngày [index]; null nếu ngày đó không mưa. */
function runAround(days: DailyWeather[], index: number, t: Thresholds): { start: number; end: number } | null {
  const rainy = (i: number) => i >= 0 && i < days.length && days[i].precipMm >= t.rainDayMm;
  if (!rainy(index)) return null;
  let start = index;
  let end = index;
  while (rainy(start - 1)) start--;
  while (rainy(end + 1)) end++;
  return { start, end };
}

function detect(series: WeatherSeries, nowLocal: string, t: Thresholds) {
  const window = next24h(series.hours, nowLocal);
  if (window.length < MIN_HOURS) return null;
  const today = dateOf(nowLocal);
  const days = series.days;
  const ti = days.findIndex((d) => d.date === today);

  const rain24 = round1(window.reduce((s, h) => s + h.precipMm, 0));
  const tmax = Math.max(...window.map((h) => h.tempC));
  const hmin = Math.min(...window.map((h) => h.humidityPct));

  const found: Found[] = [];
  if (rain24 >= t.heavyRainMm) {
    found.push({ situation: 'heavy_rain', reason: `Dự báo mưa ${rain24} mm trong 24 giờ tới`, remind: true });
  }

  let rainDaysAhead = 0;
  if (ti >= 0) {
    // Đợt mưa đang diễn ra (chứa hôm nay) hoặc sắp tới (bắt đầu ngày mai).
    const run = runAround(days, ti, t) ?? runAround(days, ti + 1, t);
    if (run) {
      const len = run.end - run.start + 1;
      rainDaysAhead = run.end - Math.max(run.start, ti) + 1;
      if (len >= t.longRainDays) {
        const open = run.end === days.length - 1 ? 'ít nhất ' : '';
        found.push({
          situation: 'long_rain',
          reason: `Mưa ${len} ngày liên tiếp, ${shortDate(days[run.start].date)} đến ${open}${shortDate(days[run.end].date)}`,
          // Nhắc hôm trước đợt mưa (ngày -1), rồi cứ repeatEveryDays ngày một lần.
          remind: remindOn(ti - run.start + 1, t),
        });
      }
    }
    // Vừa hết đợt mưa dài: hôm nay và 24 giờ tới khô, đợt mưa kết thúc trong 2 ngày qua.
    // Chỉ nhắc ngày khô đầu tiên; ngày sau đó lời khuyên vẫn hiện nhưng không thành việc.
    const dryAt = (local: string, dayIndex: number) =>
      days[dayIndex].precipMm < t.rainDayMm &&
      next24h(series.hours, local).reduce((sum, h) => sum + h.precipMm, 0) < t.rainDayMm;
    if (dryAt(nowLocal, ti)) {
      for (const back of [1, 2]) {
        const past = runAround(days, ti - back, t);
        if (past && past.end === ti - back && past.end - past.start + 1 >= t.longRainDays) {
          const yesterday = `${addDays(today, -1)}${nowLocal.slice(10)}`;
          found.push({
            situation: 'after_long_rain',
            reason: `Vừa hết đợt mưa ${past.end - past.start + 1} ngày (${shortDate(days[past.start].date)}–${shortDate(days[past.end].date)})`,
            remind: back === 1 || !dryAt(yesterday, ti - 1),
          });
          break;
        }
      }
    }
  }

  if (tmax >= t.hotTempC && hmin <= t.dryHumidityPct) {
    // Lần đánh giá hôm qua nói về hôm nay, nên số ngày đã nắng nóng liền trước (tính cả
    // hôm nay) là số lần đã báo trong đợt này.
    let streak = 0;
    while (streak < 30 && hotDryDay(series.hours, addDays(today, -streak), t)) streak++;
    found.push({
      situation: 'heat_dry',
      reason: `Dự báo ${round1(tmax)}°C, độ ẩm thấp nhất ${Math.round(hmin)}%`,
      remind: remindOn(streak, t),
    });
  }

  return {
    found,
    summary: {
      date: today,
      next24hRainMm: rain24,
      next24hTempMaxC: round1(tmax),
      next24hHumidityMinPct: Math.round(hmin),
      rainDaysAhead,
    },
  };
}

/** Đánh giá bộ quy tắc trên chuỗi thời tiết tại thời điểm [nowLocal] (giờ Việt Nam). */
export function evaluate(series: WeatherSeries | null, rules: RuleSet, nowLocal: string): WeatherAdvice {
  const base = { evaluatedAt: nowLocal.slice(0, 16), ruleVersion: rules.version };
  const result = series ? detect(series, nowLocal, rules.thresholds) : null;
  if (!result) return { ...base, missing: true, summary: null, active: [] };
  const active: ActiveAdvice[] = [];
  for (const f of result.found) {
    for (const rule of rules.rules) {
      if (rule.situation !== f.situation) continue;
      active.push({
        ruleId: rule.id,
        ruleVersion: rules.version,
        situation: rule.situation,
        title: rule.title,
        reason: f.reason,
        remind: f.remind,
        advice: rule.advice,
        ...(rule.fertilize ? { fertilize: rule.fertilize } : {}),
      });
    }
  }
  return { ...base, missing: false, summary: result.summary, active };
}
