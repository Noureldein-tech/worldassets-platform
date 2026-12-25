import 'dart:io';
import 'package:bloc_test/bloc_test.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:mocktail/mocktail.dart';
import 'package:assets_management/core/localization/app_localizations.dart';
import 'package:assets_management/core/localization/locale_cubit.dart';
import 'package:assets_management/features/settings/presentation/language_screen.dart';

class MockLocaleCubit extends MockCubit<Locale> implements LocaleCubit {}

void main() {
  late MockLocaleCubit mockLocaleCubit;
  late Directory tempDir;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('language_screen_test');
    Hive.init(tempDir.path);

    mockLocaleCubit = MockLocaleCubit();
    when(() => mockLocaleCubit.state).thenReturn(const Locale('en'));
    when(() => mockLocaleCubit.changeLocale(any())).thenReturn(null);
  });

  tearDown(() async {
    await tempDir.delete(recursive: true);
  });

  Widget makeTestableWidget() {
    return BlocProvider<LocaleCubit>.value(
      value: mockLocaleCubit,
      child: const MaterialApp(
        localizationsDelegates: [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        supportedLocales: [
          Locale('en'),
          Locale('ar'),
        ],
        locale: Locale('en'),
        home: LanguageScreen(),
      ),
    );
  }

  testWidgets('renders language options and saves locale when save clicked', (WidgetTester tester) async {
    await tester.pumpWidget(makeTestableWidget());
    await tester.pumpAndSettle();

    // Verify language options render
    expect(find.text('English'), findsOneWidget);
    expect(find.text('Arabic'), findsOneWidget);

    // Verify radio button values (English should be checked since locale is 'en')
    final englishRadio = find.byWidgetPredicate((widget) => widget is RadioListTile<String> && widget.value == 'en');
    final arabicRadio = find.byWidgetPredicate((widget) => widget is RadioListTile<String> && widget.value == 'ar');
    expect(englishRadio, findsOneWidget);
    expect(arabicRadio, findsOneWidget);

    final RadioListTile<String> englishRadioWidget = tester.widget(englishRadio);
    final RadioListTile<String> arabicRadioWidget = tester.widget(arabicRadio);
    // ignore: deprecated_member_use
    expect(englishRadioWidget.checked, isTrue);
    // ignore: deprecated_member_use
    expect(arabicRadioWidget.checked, isFalse);

    // Tap Arabic
    await tester.tap(arabicRadio);
    await tester.pumpAndSettle();

    // Tap Save button
    final saveButton = find.text('Save');
    expect(saveButton, findsOneWidget);
    await tester.tap(saveButton);
    await tester.pumpAndSettle();

    // Verify LocaleCubit changeLocale is triggered
    verify(() => mockLocaleCubit.changeLocale('ar')).called(1);
  });
}
