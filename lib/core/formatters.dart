String twoDigits(int value) => value.toString().padLeft(2, '0');

/// 00:32 atau 1:00:32
String formatDuration(Duration duration) {
  final int hours = duration.inHours;
  final String minutes = twoDigits(duration.inMinutes.remainder(60));
  final String seconds = twoDigits(duration.inSeconds.remainder(60));
  if (hours > 0) return '$hours:$minutes:$seconds';
  return '$minutes:$seconds';
}

/// 00:12:47
String formatStopwatch(Duration duration) {
  return '${twoDigits(duration.inHours)}:${twoDigits(duration.inMinutes.remainder(60))}:${twoDigits(duration.inSeconds.remainder(60))}';
}

String formatBytes(int bytes) {
  if (bytes <= 0) return '0 MB';
  const List<String> units = <String>['B', 'KB', 'MB', 'GB'];
  double size = bytes.toDouble();
  int unit = 0;
  while (size >= 1024 && unit < units.length - 1) {
    size /= 1024;
    unit++;
  }
  final int decimals = size >= 10 || unit == 0 ? 0 : 1;
  return '${size.toStringAsFixed(decimals)} ${units[unit]}';
}

String formatDateShort(DateTime date) {
  const List<String> months = <String>[
    'Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun',
    'Jul', 'Agu', 'Sep', 'Okt', 'Nov', 'Des',
  ];
  return '${date.day} ${months[date.month - 1]} ${date.year}';
}

String formatTime(DateTime date) => '${twoDigits(date.hour)}:${twoDigits(date.minute)}';

String formatDayLabel(DateTime date) {
  final DateTime now = DateTime.now();
  final DateTime day = DateTime(date.year, date.month, date.day);
  final DateTime today = DateTime(now.year, now.month, now.day);
  final int diff = today.difference(day).inDays;
  if (diff == 0) return 'Hari ini';
  if (diff == 1) return 'Kemarin';
  if (diff < 7) return '$diff hari lalu';
  return formatDateShort(date);
}

String timestampName(String prefix) {
  final DateTime now = DateTime.now();
  return '${prefix}_${now.year}${twoDigits(now.month)}${twoDigits(now.day)}_'
      '${twoDigits(now.hour)}${twoDigits(now.minute)}${twoDigits(now.second)}';
}
