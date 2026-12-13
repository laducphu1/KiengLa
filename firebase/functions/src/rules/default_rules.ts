import type { RuleSet } from './types.js';

/**
 * Quy tắc ban đầu cho Huế, theo PRD bảng 8.5. Mọi ngưỡng là [GIẢ ĐỊNH] và cần
 * người khởi xướng kiểm tra bằng kết quả chạy lại trên dữ liệu lịch sử.
 * Ô "Không đổi" và "Trở lại nhịp thường" không tạo việc nên không có ở đây.
 *
 * v2 (12/12/2026), sau khi chạy lại v1 trên dữ liệu 09/2025–12/2026 thấy 57% số ngày có
 * lời khuyên, mùa mưa gần như ngày nào cũng nhắc:
 * - ngày mưa tính từ 10 mm thay vì 5 mm;
 * - mưa kéo dài: nhắc hôm trước đợt mưa rồi cứ 3 ngày một lần;
 * - nắng nóng: nhắc ngày đầu đợt rồi cứ 3 ngày một lần;
 * - vừa hết mưa dài: chỉ nhắc ngày khô đầu tiên.
 */
export const defaultRules: RuleSet = {
  version: 2,
  thresholds: {
    heavyRainMm: 30,
    rainDayMm: 10,
    longRainDays: 3,
    hotTempC: 35,
    dryHumidityPct: 55,
    repeatEveryDays: 3,
  },
  rules: [
    {
      id: 'heavy_rain',
      situation: 'heavy_rain',
      title: 'Mưa lớn',
      advice: {
        rainExposed: 'Kiểm tra lỗ thoát, bỏ nước đĩa lót, che mặt đất nếu mưa dài; không tưới',
        covered: 'Vẫn tưới theo nhu cầu, lượng ít hơn ngày nắng',
      },
      fertilize: { action: 'postpone', text: 'Hoãn bón phân' },
    },
    {
      id: 'long_rain',
      situation: 'long_rain',
      title: 'Mưa kéo dài',
      advice: {
        rainExposed: 'Kiểm tra dấu hiệu úng, vàng lá',
        covered: 'Giảm tưới, kiểm tra đất trước khi tưới',
        indoor: 'Chú ý nấm do ẩm',
      },
      fertilize: { action: 'postpone', text: 'Hoãn bón phân' },
    },
    {
      id: 'after_long_rain',
      situation: 'after_long_rain',
      title: 'Vừa hết mưa dài',
      advice: {
        rainExposed: 'Xới thoáng, kiểm tra rễ, cắt lá hỏng',
      },
      fertilize: { action: 'catch_up', text: 'Bón bù nếu đã hoãn' },
    },
    {
      id: 'heat_dry',
      situation: 'heat_dry',
      title: 'Nắng nóng, khô',
      advice: {
        rainExposed: 'Tưới sáng sớm hoặc chiều mát, có thể 2 lần/ngày',
        covered: 'Tưới thường xuyên hơn, chậu nhỏ ưu tiên',
        indoor: 'Tăng độ ẩm cho kiểng lá',
      },
      fertilize: { action: 'avoid_midday', text: 'Tránh bón lúc nắng gắt' },
    },
  ],
};
