/// Ngày lịch (bỏ giờ phút), tính theo giờ địa phương của thiết bị.
DateTime dateOnly(DateTime t) => DateTime(t.year, t.month, t.day);

/// Số ngày lịch từ [from] đến [to]; âm nếu [to] trước [from].
/// Tính qua UTC để không lệch vì giờ mùa hè (Việt Nam không có, nhưng an toàn).
int daysBetween(DateTime from, DateTime to) {
  final a = DateTime.utc(from.year, from.month, from.day);
  final b = DateTime.utc(to.year, to.month, to.day);
  return b.difference(a).inDays;
}

/// Số tháng tròn đã nuôi kể từ ngày mua, không âm.
int monthsOwned(DateTime purchaseDate, DateTime today) {
  var months =
      (today.year - purchaseDate.year) * 12 + today.month - purchaseDate.month;
  if (today.day < purchaseDate.day) months -= 1;
  return months < 0 ? 0 : months;
}

/// Thời điểm ghi cho ngày [day]: hôm nay thì đúng lúc bấm, ngày trước (ghi bù)
/// thì lấy giờ phút hiện tại trên ngày đó. Không cho ghi vào tương lai.
DateTime occurredAtFor(DateTime day, DateTime now) {
  if (!dateOnly(day).isBefore(dateOnly(now))) return now;
  return DateTime(day.year, day.month, day.day, now.hour, now.minute);
}
