import 'package:hive/hive.dart';

class CurrencyFormatter {
  static String get activeCurrency {
    try {
      final box = Hive.box('settings_box');
      return box.get('currency', defaultValue: 'EGP') as String;
    } catch (_) {
      return 'EGP';
    }
  }

  static String format(double value, {int decimals = 0}) {
    final currency = activeCurrency;
    final valueStr = value.toStringAsFixed(decimals);
    final reg = RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))');
    final formatted = valueStr.replaceAllMapped(reg, (Match m) => '${m[1]},');
    return '$currency $formatted';
  }
}
