import 'package:intl/intl.dart';

/// "now", "5m", "3h", "2d", then "Mar 4" / "Mar 4, 2024".
String timeAgo(DateTime date) {
  final diff = DateTime.now().difference(date);
  if (diff.inSeconds < 60) return 'now';
  if (diff.inMinutes < 60) return '${diff.inMinutes}m';
  if (diff.inHours < 24) return '${diff.inHours}h';
  if (diff.inDays < 7) return '${diff.inDays}d';
  final sameYear = date.year == DateTime.now().year;
  return DateFormat(sameYear ? 'MMM d' : 'MMM d, y').format(date);
}

/// Clock time for chat bubbles: "14:05".
String clockTime(DateTime date) => DateFormat('HH:mm').format(date);

/// Day separator in chats: "Today", "Yesterday", "Monday", "Mar 4".
String dayLabel(DateTime date) {
  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  final day = DateTime(date.year, date.month, date.day);
  final diff = today.difference(day).inDays;
  if (diff == 0) return 'Today';
  if (diff == 1) return 'Yesterday';
  if (diff < 7) return DateFormat('EEEE').format(date);
  return DateFormat(date.year == now.year ? 'MMM d' : 'MMM d, y').format(date);
}

/// "in 3h", "in 12m", "expired".
String timeLeft(DateTime until) {
  final diff = until.difference(DateTime.now());
  if (diff.isNegative) return 'expired';
  if (diff.inDays > 0) return 'in ${diff.inDays}d';
  if (diff.inHours > 0) return 'in ${diff.inHours}h';
  return 'in ${diff.inMinutes.clamp(1, 59)}m';
}

/// 1234 -> "1.2K".
String compactCount(int n) => NumberFormat.compact().format(n);

String plural(int n, String one, [String? many]) =>
    '$n ${n == 1 ? one : (many ?? '${one}s')}';
