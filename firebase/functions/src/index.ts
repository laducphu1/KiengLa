// Cloud Functions của giai đoạn 1 (M4): lấy thời tiết mỗi 3 giờ và gửi bản tin mỗi 15 phút.

import { initializeApp } from 'firebase-admin/app';
import { FieldValue, getFirestore, Timestamp } from 'firebase-admin/firestore';
import { getMessaging } from 'firebase-admin/messaging';
import { logger } from 'firebase-functions';
import { onSchedule } from 'firebase-functions/scheduler';

import { dateOf, vnLocal } from './care/dates.js';
import { buildDigest, notificationText, shouldSend } from './digest/build.js';
import { loadCareData } from './firestore_io.js';
import { defaultRules } from './rules/default_rules.js';
import { evaluate } from './rules/evaluate.js';
import type { RuleSet } from './rules/types.js';
import { cities, fetchSeries, forecastUrl } from './weather/openmeteo.js';
import type { WeatherSeries } from './weather/series.js';

initializeApp();
const db = getFirestore();

const REGION = 'asia-southeast1';
const TIME_ZONE = 'Asia/Ho_Chi_Minh';
/** Dự báo cũ hơn chừng này coi như thiếu dữ liệu thời tiết (FR4.6). */
const STALE_MS = 12 * 60 * 60 * 1000;

/** Bộ quy tắc đang dùng: rules/current nếu có (chỉnh từ xa), không thì bản đóng gói. */
async function currentRules(): Promise<RuleSet> {
  const snap = await db.collection('rules').doc('current').get();
  const data = snap.data() as RuleSet | undefined;
  return data?.version && Array.isArray(data.rules) ? data : defaultRules;
}

export const refreshWeather = onSchedule(
  { schedule: 'every 3 hours', timeZone: TIME_ZONE, region: REGION, retryCount: 2 },
  async () => {
    const rules = await currentRules();
    for (const city of Object.values(cities)) {
      const ref = db.collection('weather').doc(city.id);
      try {
        const series = await fetchSeries(forecastUrl(city), city.id);
        const advice = evaluate(series, rules, vnLocal(new Date()));
        await ref.set({ fetchedAt: Timestamp.now(), series, advice, lastError: null });
        // Lưu số liệu ngày đã qua để sau này so dự báo với thực tế.
        const today = dateOf(vnLocal(new Date()));
        const batch = db.batch();
        for (const d of series.days.filter((d) => d.date < today)) {
          batch.set(ref.collection('days').doc(d.date), d);
        }
        await batch.commit();
        logger.info('Đã cập nhật thời tiết', { city: city.id, active: advice.active.map((a) => a.ruleId) });
      } catch (err) {
        // Giữ dự báo cũ; bản tin sẽ báo thiếu dữ liệu nếu dự báo quá cũ.
        await ref.set({ lastError: String(err), lastErrorAt: Timestamp.now() }, { merge: true });
        logger.error('Không lấy được thời tiết', { city: city.id, err: String(err) });
      }
    }
  },
);

export const sendDigests = onSchedule(
  { schedule: 'every 15 minutes', timeZone: TIME_ZONE, region: REGION },
  async () => {
    const now = new Date();
    const local = vnLocal(now);
    const today = dateOf(local);
    const minute = Number(local.slice(11, 13)) * 60 + Number(local.slice(14, 16));
    const slot = Math.floor(minute / 15) * 15;
    // Người chọn 17:00 nhận lúc 17:00; người chọn 17:05 nhận lúc 17:15 (trễ tối đa 15 phút).
    const users = await db.collection('users')
      .where('digestMinuteOfDay', '>', slot - 15)
      .where('digestMinuteOfDay', '<=', slot)
      .get();
    if (users.empty) return;

    const rules = await currentRules();
    const weatherCache = new Map<string, WeatherSeries | null>();
    for (const user of users.docs) {
      const uid = user.id;
      const digestRef = user.ref.collection('digests').doc(today);
      if ((await digestRef.get()).exists) continue; // đã gửi hôm nay
      try {
        const city = (user.get('city') as string | undefined) ?? 'hue';
        if (!weatherCache.has(city)) {
          const w = await db.collection('weather').doc(city).get();
          const fetchedAt = w.get('fetchedAt') as Timestamp | undefined;
          const fresh = fetchedAt && now.getTime() - fetchedAt.toMillis() < STALE_MS;
          weatherCache.set(city, fresh ? (w.get('series') as WeatherSeries) : null);
        }
        const series = weatherCache.get(city) ?? null;
        // Thành phố chưa có quy tắc: chỉ gửi việc theo lịch, không báo thiếu dữ liệu.
        const advice = cities[city]
          ? evaluate(series, rules, local)
          : { evaluatedAt: local, ruleVersion: rules.version, missing: false, summary: null, active: [] };
        const data = await loadCareData(db, uid, now);
        const days = user.get('defaultFertilizeDays') as unknown;
        if (typeof days === 'number' && Number.isInteger(days) && days >= 1 && days <= 365) {
          data.defaultFertilizeDays = days;
        }
        const digest = buildDigest(data, advice, today);
        const send = shouldSend(digest);
        await digestRef.set({ ...digest, createdAt: FieldValue.serverTimestamp(), sent: send, summary: advice.summary });
        if (send) await notify(uid, digest.date, notificationText(digest));
      } catch (err) {
        logger.error('Không dựng được bản tin', { uid, err: String(err) });
      }
    }
  },
);

async function notify(uid: string, date: string, text: { title: string; body: string }) {
  const devices = await db.collection('users').doc(uid).collection('devices').get();
  const docs = devices.docs.filter((d) => typeof d.get('fid') === 'string');
  const fids = docs.map((d) => d.get('fid') as string);
  if (fids.length === 0) return;
  const res = await getMessaging().sendEachForMulticast({
    fids,
    notification: text,
    data: { route: 'today', digestDate: date },
    apns: { payload: { aps: { sound: 'default' } } },
    android: { priority: 'high' },
  });
  // Bỏ thiết bị không còn nhận được (gỡ ứng dụng, đổi máy).
  await Promise.all(res.responses.map((r, i) =>
    r.error?.code === 'messaging/installation-id-not-registered' ? docs[i].ref.delete() : undefined));
}
