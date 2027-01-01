import 'package:intl/intl.dart';

import 'app_config.dart';

abstract final class Fmt {
  static final NumberFormat _price = NumberFormat('#,##0.##', 'en');

  static String price(double v) => '${_price.format(v)} ${AppConfig.currency}';

  static String distance(double? km) {
    if (km == null) return '';
    if (km < 1) return '${(km * 1000).round()} م';
    return '${km.toStringAsFixed(1)} كم';
  }

  static String date(DateTime? d) =>
      d == null ? '' : DateFormat('yyyy/MM/dd – HH:mm', 'en').format(d);

  /// تاريخ بصيغة yyyy/MM/dd (دون الاعتماد على بيانات اللغة).
  static String day(DateTime? d) => d == null
      ? ''
      : '${d.year}/${d.month.toString().padLeft(2, '0')}/'
            '${d.day.toString().padLeft(2, '0')}';

  static const _months = [
    'يناير',
    'فبراير',
    'مارس',
    'أبريل',
    'مايو',
    'يونيو',
    'يوليو',
    'أغسطس',
    'سبتمبر',
    'أكتوبر',
    'نوفمبر',
    'ديسمبر',
  ];

  /// التاريخ كاملاً: اليوم والشهر والسنة، مثل «5 مارس 2027 (2027/03/05)».
  static String dayLong(DateTime d) =>
      '${d.day} ${_months[d.month - 1]} ${d.year}  (${day(d)})';
}
