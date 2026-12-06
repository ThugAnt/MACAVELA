/// Pul məbləği qəpik (tam ədəd) kimi saxlanır. Float istifadə olunmur.
class Money {
  const Money(this.qepik, {this.currency = 'AZN'});

  final int qepik;
  final String currency;

  /// "10.5" -> 1050 qəpik, "10.00" -> 1000, "-3.07" -> -307.
  static Money parse(String s, {String currency = 'AZN'}) {
    final negative = s.startsWith('-');
    final t = negative ? s.substring(1) : s;
    final parts = t.split('.');
    final whole = int.parse(parts[0].isEmpty ? '0' : parts[0]);
    final frac = ((parts.length > 1 ? parts[1] : '') + '00').substring(0, 2);
    final q = whole * 100 + int.parse(frac);
    return Money(negative ? -q : q, currency: currency);
  }

  @override
  String toString() {
    final a = qepik.abs();
    final text = '${a ~/ 100}.${(a % 100).toString().padLeft(2, '0')}';
    return '${qepik < 0 ? '-' : ''}$text $currency';
  }
}

String formatDateTime(DateTime d) {
  String two(int n) => n.toString().padLeft(2, '0');
  return '${two(d.day)}.${two(d.month)}.${d.year} ${two(d.hour)}:${two(d.minute)}';
}

String formatDate(DateTime d) {
  String two(int n) => n.toString().padLeft(2, '0');
  return '${two(d.day)}.${two(d.month)}.${d.year}';
}
