// Kiểm thử quy tắc bảo mật trên Firebase Emulator: npm run test:rules
import { readFileSync } from 'node:fs';
import { after, before, beforeEach, describe, test } from 'node:test';

import {
  assertFails,
  assertSucceeds,
  initializeTestEnvironment,
} from '@firebase/rules-unit-testing';
import { deleteDoc, doc, getDoc, setDoc, Timestamp } from 'firebase/firestore';
import { ref, uploadBytes } from 'firebase/storage';

let env;

const validPlant = {
  code: 'KL-0001',
  cultivarName: 'Anthurium clarinervium',
  purchaseDate: '2026-03-12',
  photoPath: null,
  status: 'alive',
  placement: { kind: 'unplaced' },
};

before(async () => {
  env = await initializeTestEnvironment({
    projectId: 'demo-kiengla',
    firestore: { rules: readFileSync('firestore.rules', 'utf8') },
    storage: { rules: readFileSync('storage.rules', 'utf8') },
  });
});

beforeEach(async () => {
  await env.clearFirestore();
});

after(async () => {
  await env.cleanup();
});

const db = (uid) =>
  uid ? env.authenticatedContext(uid).firestore() : env.unauthenticatedContext().firestore();

describe('Firestore: dữ liệu của người dùng', () => {
  test('chủ sở hữu ghi và đọc được cây của mình', async () => {
    const alice = db('alice');
    await assertSucceeds(setDoc(doc(alice, 'users/alice/plants/p1'), validPlant));
    await assertSucceeds(getDoc(doc(alice, 'users/alice/plants/p1')));
  });

  test('người khác không đọc, không ghi được', async () => {
    await env.withSecurityRulesDisabled((ctx) =>
      setDoc(doc(ctx.firestore(), 'users/alice/plants/p1'), validPlant));
    const bob = db('bob');
    await assertFails(getDoc(doc(bob, 'users/alice/plants/p1')));
    await assertFails(setDoc(doc(bob, 'users/alice/plants/p2'), validPlant));
  });

  test('chưa đăng nhập thì bị từ chối', async () => {
    await assertFails(getDoc(doc(db(null), 'users/alice/plants/p1')));
  });

  test('cây thiếu tên dòng hoặc ngày mua sai định dạng bị từ chối', async () => {
    const alice = db('alice');
    await assertFails(
      setDoc(doc(alice, 'users/alice/plants/p1'), { ...validPlant, cultivarName: '' }));
    await assertFails(
      setDoc(doc(alice, 'users/alice/plants/p1'), { ...validPlant, purchaseDate: '12/03/2026' }));
  });

  test('nhật ký phải có danh sách cây và thời điểm dạng Timestamp', async () => {
    const alice = db('alice');
    const event = {
      type: 'water',
      occurredAt: Timestamp.fromDate(new Date('2026-12-11T10:00:00Z')),
      plantIds: ['p1', 'p2'],
      source: 'manual',
    };
    await assertSucceeds(setDoc(doc(alice, 'users/alice/careEvents/e1'), event));
    await assertFails(
      setDoc(doc(alice, 'users/alice/careEvents/e2'), { ...event, occurredAt: '2026-12-11' }));
    await assertFails(
      setDoc(doc(alice, 'users/alice/careEvents/e3'), { ...event, type: 'dance' }));
    // Hoàn tác = xoá bản ghi.
    await assertSucceeds(deleteDoc(doc(alice, 'users/alice/careEvents/e1')));
  });

  test('lịch chu kỳ: 1–365 ngày, đích là cây hoặc vùng', async () => {
    const alice = db('alice');
    const schedule = { taskType: 'fertilize', intervalDays: 14, target: { kind: 'zone', id: 'z1' } };
    await assertSucceeds(setDoc(doc(alice, 'users/alice/schedules/s1'), schedule));
    await assertFails(setDoc(doc(alice, 'users/alice/schedules/s2'), { ...schedule, intervalDays: 0 }));
    await assertFails(setDoc(doc(alice, 'users/alice/schedules/s3'), { ...schedule, intervalDays: 400 }));
    await assertFails(
      setDoc(doc(alice, 'users/alice/schedules/s4'), { ...schedule, target: { kind: 'city', id: 'x' } }));
    await assertSucceeds(deleteDoc(doc(alice, 'users/alice/schedules/s1')));
  });

  test('thiết bị nhận thông báo: ID trùng mã cài đặt, chỉ các trường cho phép', async () => {
    const alice = db('alice');
    const device = { fid: 'fid-1', platform: 'ios', updatedAt: Timestamp.now() };
    await assertSucceeds(setDoc(doc(alice, 'users/alice/devices/fid-1'), device));
    await assertFails(setDoc(doc(alice, 'users/alice/devices/khac'), device));
    await assertFails(setDoc(doc(alice, 'users/alice/devices/fid-1'), { ...device, admin: true }));
    await assertFails(setDoc(doc(db('bob'), 'users/alice/devices/fid-1'), device));
  });

  test('việc kiểm tra theo thời tiết ghi được, kèm quy tắc nguồn', async () => {
    const event = {
      type: 'check', occurredAt: Timestamp.now(), plantIds: ['p1'], source: 'digest', ruleId: 'heavy_rain',
    };
    await assertSucceeds(setDoc(doc(db('alice'), 'users/alice/careEvents/c1'), event));
  });

  test('loại phân phải có tên', async () => {
    const alice = db('alice');
    await assertSucceeds(setDoc(doc(alice, 'users/alice/fertilizerTypes/f1'), { name: 'NPK 20-20-20' }));
    await assertFails(setDoc(doc(alice, 'users/alice/fertilizerTypes/f2'), { name: '' }));
    await assertFails(setDoc(doc(db('bob'), 'users/alice/fertilizerTypes/f3'), { name: 'Trùn quế' }));
  });

  test('bộ sưu tập con không khai báo bị từ chối', async () => {
    await assertFails(setDoc(doc(db('alice'), 'users/alice/secrets/x'), { a: 1 }));
  });
});

describe('Firestore: dữ liệu chỉ máy chủ ghi', () => {
  test('bản tin: chủ sở hữu chỉ đọc', async () => {
    const alice = db('alice');
    await assertSucceeds(getDoc(doc(alice, 'users/alice/digests/2026-12-11')));
    await assertFails(setDoc(doc(alice, 'users/alice/digests/2026-12-11'), { tasks: [] }));
  });

  test('thời tiết và quy tắc: người đã đăng nhập chỉ đọc', async () => {
    const alice = db('alice');
    await assertSucceeds(getDoc(doc(alice, 'weather/hue')));
    await assertSucceeds(getDoc(doc(alice, 'rules/v1')));
    await assertFails(setDoc(doc(alice, 'weather/hue'), { x: 1 }));
    await assertFails(setDoc(doc(alice, 'rules/v1'), { x: 1 }));
    await assertFails(getDoc(doc(db(null), 'weather/hue')));
  });
});

describe('Storage: ảnh cây', () => {
  const image = new Uint8Array([0xff, 0xd8, 0xff, 0xe0]);

  test('chủ sở hữu tải ảnh lên thư mục của mình', async () => {
    const storage = env.authenticatedContext('alice').storage();
    await assertSucceeds(
      uploadBytes(ref(storage, 'users/alice/plants/p1/main.jpg'), image, { contentType: 'image/jpeg' }));
  });

  test('không tải lên thư mục người khác, không nhận tệp không phải ảnh', async () => {
    const storage = env.authenticatedContext('alice').storage();
    await assertFails(
      uploadBytes(ref(storage, 'users/bob/plants/p1/main.jpg'), image, { contentType: 'image/jpeg' }));
    await assertFails(
      uploadBytes(ref(storage, 'users/alice/plants/p1/x.pdf'), image, { contentType: 'application/pdf' }));
  });
});
