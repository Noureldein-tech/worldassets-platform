import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:assets_management/core/localization/app_localizations.dart';
import 'package:assets_management/features/onboarding/presentation/onboarding_screen.dart';

void main() {
  late Directory tempDir;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('onboarding_hive_test');
    Hive.init(tempDir.path);
    await Hive.openBox('settings_box');
  });

  tearDown(() async {
    await Hive.close();
    await tempDir.delete(recursive: true);
  });

  Widget makeTestableWidget({VoidCallback? onFinished}) {
    return MaterialApp(
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      supportedLocales: const [
        Locale('en'),
        Locale('ar'),
      ],
      locale: const Locale('en'),
      home: OnboardingScreen(onFinished: onFinished),
    );
  }

  testWidgets('renders onboarding slides and flows correctly', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(800, 1600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    bool onFinishedCalled = false;

    await tester.pumpWidget(makeTestableWidget(
      onFinished: () {
        onFinishedCalled = true;
      },
    ));
    await tester.pumpAndSettle();

    // Verify slide 1 title and button
    expect(find.text('Track Your Assets Effortlessly'), findsOneWidget);
    expect(find.text('Next'), findsOneWidget);

    // Tap Next button to go to slide 2
    final button = find.text('Next');
    await tester.tap(button);
    await tester.pumpAndSettle();

    // Verify slide 2 title
    expect(find.text('Smart Insights for Smarter Businesses'), findsOneWidget);

    // Tap Next button to go to slide 3
    await tester.tap(button);
    await tester.pumpAndSettle();

    // Verify slide 3 title and button changes to Let's start
    expect(find.text('Scan and Locate Instantly'), findsOneWidget);
    expect(find.text("Let's start"), findsOneWidget);

    // Tap Let's start to complete onboarding
    final startButton = find.text("Let's start");
    
    // Wrap write in runAsync to process the Hive file writes
    await tester.runAsync(() async {
      await tester.tap(startButton);
      await tester.pump();
    });

    // Verify callback was triggered and Hive contains onboarding_completed = true
    expect(onFinishedCalled, isTrue);
    expect(Hive.box('settings_box').get('onboarding_completed'), true);
  });
}
