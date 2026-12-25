import 'dart:io';
import 'package:bloc_test/bloc_test.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:mocktail/mocktail.dart';
import 'package:assets_management/core/localization/app_localizations.dart';
import 'package:assets_management/core/services/security/biometric_service.dart';
import 'package:assets_management/features/settings/presentation/security_screen.dart';
import 'package:assets_management/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:assets_management/features/auth/presentation/bloc/auth_event.dart';
import 'package:assets_management/features/auth/presentation/bloc/auth_state.dart';
import 'package:assets_management/features/auth/domain/entities/user_entity.dart';
import 'package:assets_management/injection_container.dart';

class MockAuthBloc extends MockBloc<AuthEvent, AuthState> implements AuthBloc {}
class MockBiometricService extends Mock implements BiometricService {}

void main() {
  late MockAuthBloc mockAuthBloc;
  late MockBiometricService mockBiometricService;
  late Directory tempDir;

  const tUser = UserEntity(
    id: 'user_123',
    email: 'test@example.com',
    firstName: 'John',
    lastName: 'Doe',
    jobTitle: 'Technician',
    phone: '+201234567890',
    profileComplete: true,
  );

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('security_screen_test');
    Hive.init(tempDir.path);
    await Hive.openBox('settings_box');

    mockAuthBloc = MockAuthBloc();
    mockBiometricService = MockBiometricService();

    when(() => mockAuthBloc.state).thenReturn(const Authenticated(tUser));
    when(() => mockBiometricService.isBiometricsAvailable()).thenAnswer((_) async => true);

    if (!sl.isRegistered<BiometricService>()) {
      sl.registerLazySingleton<BiometricService>(() => mockBiometricService);
    } else {
      sl.unregister<BiometricService>();
      sl.registerLazySingleton<BiometricService>(() => mockBiometricService);
    }
  });

  tearDown(() async {
    await Hive.close();
    await tempDir.delete(recursive: true);
  });

  Widget makeTestableWidget() {
    return BlocProvider<AuthBloc>.value(
      value: mockAuthBloc,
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
        home: SecurityScreen(),
      ),
    );
  }

  testWidgets('renders security settings and toggles biometric lock', (WidgetTester tester) async {
    when(() => mockBiometricService.authenticate(
      localizedReason: 'Enable biometric authentication on startup',
    )).thenAnswer((_) async => true);

    await tester.pumpWidget(makeTestableWidget());
    await tester.pumpAndSettle();

    // Verify UI components render
    expect(find.text('Biometric Lock'), findsOneWidget);
    expect(find.text('Change Password'), findsOneWidget);

    // Toggle switch
    final biometricSwitch = find.byType(SwitchListTile);
    expect(biometricSwitch, findsOneWidget);
    
    await tester.runAsync(() async {
      await tester.tap(biometricSwitch);
      await tester.pump();
      
      // Verify biometric authentication request is fired
      verify(() => mockBiometricService.authenticate(
        localizedReason: 'Enable biometric authentication on startup',
      )).called(1);

      // Verify Hive state updated to true
      expect(Hive.box('settings_box').get('biometric_lock'), true);
    });
  });
}
