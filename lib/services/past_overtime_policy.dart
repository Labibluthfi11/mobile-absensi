class PastOvertimePolicy {
  const PastOvertimePolicy._();

  static DateTime dateOnly(DateTime date) =>
      DateTime(date.year, date.month, date.day);

  static bool isAllowedDate(DateTime date, {DateTime? now}) {
    final today = dateOnly(now ?? DateTime.now());
    final selectedDate = dateOnly(date);
    final earliestDate = DateTime(today.year, today.month, today.day - 14);
    return selectedDate.isBefore(today) && !selectedDate.isBefore(earliestDate);
  }
}
