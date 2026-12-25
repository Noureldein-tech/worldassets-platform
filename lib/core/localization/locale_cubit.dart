import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:hive/hive.dart';

class LocaleCubit extends Cubit<Locale> {
  LocaleCubit() : super(_getInitialLocale());

  static Locale _getInitialLocale() {
    final box = Hive.box('settings_box');
    final code = box.get('language_code', defaultValue: 'en') as String;
    return Locale(code);
  }

  void changeLocale(String langCode) {
    final box = Hive.box('settings_box');
    box.put('language_code', langCode);
    emit(Locale(langCode));
  }
}
