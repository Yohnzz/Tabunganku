import 'package:intl/intl.dart';

class AppFormatters {
  static final NumberFormat _decimal = NumberFormat.decimalPattern('id');

  static String rupiah(num amount) {
    final prefix = amount < 0 ? '-Rp ' : 'Rp ';
    return '$prefix${_decimal.format(amount.abs())}';
  }

  static String plainNumber(num amount) {
    return _decimal.format(amount);
  }

  static String shortDate(DateTime dt) {
    final local = dt.toLocal();
    const months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun',
      'Jul', 'Agu', 'Sep', 'Okt', 'Nov', 'Des',
    ];
    final hour = local.hour.toString().padLeft(2, '0');
    final minute = local.minute.toString().padLeft(2, '0');
    return '${local.day} ${months[local.month - 1]} ${local.year}, $hour:$minute';
  }

  static String monthName(int month) {
    const months = [
      'Januari', 'Februari', 'Maret', 'April', 'Mei', 'Juni',
      'Juli', 'Agustus', 'September', 'Oktober', 'November', 'Desember',
    ];
    return months[(month - 1).clamp(0, 11)];
  }
}
