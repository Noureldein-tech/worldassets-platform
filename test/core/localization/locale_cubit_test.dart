import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:assets_management/core/localization/locale_cubit.dart';

void main() {
  late Directory tempDir;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('hive_test');
    Hive.init(tempDir.path);
    await Hive.openBox('settings_box');
  });

  tearDown(() async {
    await Hive.close();
    await tempDir.delete(recursive: true);
  });

  test('initial state should be en when settings_box is empty', () {
    final cubit = LocaleCubit();
    expect(cubit.state, const Locale('en'));
  });

  test('initial state should be ar when settings_box contains ar', () async {
    final box = Hive.box('settings_box');
    await box.put('language_code', 'ar');

    final cubit = LocaleCubit();
    expect(cubit.state, const Locale('ar'));
  });

  test('changeLocale should save language code in settings_box and emit new locale', () async {
    final cubit = LocaleCubit();
    cubit.changeLocale('ar');

    expect(cubit.state, const Locale('ar'));
    expect(Hive.box('settings_box').get('language_code'), 'ar');
  });
}
