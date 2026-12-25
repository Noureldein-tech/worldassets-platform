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
import 'package:assets_management/core/services/security/biometric_service.dart';
import 'package:assets_management/features/settings/presentation/settings_screen.dart';
import 'package:assets_management/features/settings/presentation/language_screen.dart';
import 'package:assets_management/features/settings/presentation/security_screen.dart';
import 'package:assets_management/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:assets_management/features/auth/presentation/bloc/auth_event.dart';
import 'package:assets_management/features/auth/presentation/bloc/auth_state.dart';
import 'package:assets_management/features/auth/domain/entities/user_entity.dart';
import 'package:assets_management/features/assets/presentation/bloc/assets_bloc.dart';
import 'package:assets_management/features/assets/presentation/bloc/assets_event.dart';
import 'package:assets_management/features/assets/presentation/bloc/assets_state.dart';
import 'package:assets_management/injection_container.dart';
import 'package:assets_management/features/settings/domain/repositories/organization_repository.dart';
import 'package:assets_management/features/settings/domain/entities/organization_entity.dart';
import 'package:dartz/dartz.dart';

class MockAuthBloc extends MockBloc<AuthEvent, AuthState> implements AuthBloc {}
class MockAssetsBloc extends MockBloc<AssetsEvent, AssetsState> implements AssetsBloc {}
class MockLocaleCubit extends MockCubit<Locale> implements LocaleCubit {}
class MockBiometricService extends Mock implements BiometricService {}
class MockOrganizationRepository extends Mock implements OrganizationRepository {}

void main() {
  late MockAuthBloc mockAuthBloc;
  late MockAssetsBloc mockAssetsBloc;
  late MockLocaleCubit mockLocaleCubit;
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
    role: 'Admin',
  );

  late MockOrganizationRepository mockOrganizationRepository;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('settings_hive_test');
    Hive.init(tempDir.path);
    await Hive.openBox('settings_box');

    mockAuthBloc = MockAuthBloc();
    mockAssetsBloc = MockAssetsBloc();
    mockLocaleCubit = MockLocaleCubit();
    mockBiometricService = MockBiometricService();
    mockOrganizationRepository = MockOrganizationRepository();

    // Stub states
    when(() => mockAuthBloc.state).thenReturn(const Authenticated(tUser));
    when(() => mockAssetsBloc.state).thenReturn(const AssetsLoaded([]));
    when(() => mockLocaleCubit.state).thenReturn(const Locale('en'));
    when(() => mockLocaleCubit.changeLocale(any())).thenReturn(null);

    // Stub biometric check
    when(() => mockBiometricService.isBiometricsAvailable()).thenAnswer((_) async => true);

    // Stub OrganizationRepository
    registerFallbackValue(const OrganizationEntity(
      id: 'org_user_123',
      name: 'Test Org',
      industry: 'Test Industry',
      location: 'Test Location',
      email: 'org@test.com',
      phone: '123456',
      logoUrl: '',
      valuation: 1000000.0,
      employeeCount: 5,
      capitalizationThreshold: 5000.0,
      currency: 'EGP',
    ));
    when(() => mockOrganizationRepository.getOrganization(any())).thenAnswer(
      (_) async => const Right(OrganizationEntity(
        id: 'org_user_123',
        name: 'Test Org',
        industry: 'Test Industry',
        location: 'Test Location',
        email: 'org@test.com',
        phone: '123456',
        logoUrl: '',
        valuation: 1000000.0,
        employeeCount: 5,
        capitalizationThreshold: 5000.0,
        currency: 'EGP',
      )),
    );
    when(() => mockOrganizationRepository.getWorkspaceMembers(any())).thenAnswer(
      (_) async => const Right([]),
    );
    when(() => mockOrganizationRepository.saveOrganization(any())).thenAnswer(
      (invocation) async {
        final org = invocation.positionalArguments[0] as OrganizationEntity;
        final box = Hive.box('settings_box');
        await box.put('capitalization_threshold', org.capitalizationThreshold);
        await box.put('currency', org.currency);
        return const Right(null);
      },
    );

    // Register BiometricService to service locator
    if (!sl.isRegistered<BiometricService>()) {
      sl.registerLazySingleton<BiometricService>(() => mockBiometricService);
    } else {
      sl.unregister<BiometricService>();
      sl.registerLazySingleton<BiometricService>(() => mockBiometricService);
    }

    if (!sl.isRegistered<OrganizationRepository>()) {
      sl.registerLazySingleton<OrganizationRepository>(() => mockOrganizationRepository);
    } else {
      sl.unregister<OrganizationRepository>();
      sl.registerLazySingleton<OrganizationRepository>(() => mockOrganizationRepository);
    }
  });

  tearDown(() async {
    await Hive.close();
    await tempDir.delete(recursive: true);
  });

  Widget makeTestableWidget({Widget home = const SettingsScreen()}) {
    return MultiBlocProvider(
      providers: [
        BlocProvider<AuthBloc>.value(value: mockAuthBloc),
        BlocProvider<AssetsBloc>.value(value: mockAssetsBloc),
        BlocProvider<LocaleCubit>.value(value: mockLocaleCubit),
      ],
      child: MaterialApp(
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
        home: home,
      ),
    );
  }

  testWidgets('renders all tab headers and pre-populates Account fields', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(800, 1600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    await tester.pumpWidget(makeTestableWidget());
    await tester.pumpAndSettle();

    // Verify Tab Headers render
    expect(find.text('Account'), findsOneWidget);
    expect(find.text('Business'), findsOneWidget);
    expect(find.text('General'), findsOneWidget);

    // Verify inputs pre-populated from AuthBloc user details (First tab 'Account' active by default)
    expect(find.text('John'), findsOneWidget);
    expect(find.text('Doe'), findsOneWidget);
    expect(find.text('+20'), findsOneWidget);
    expect(find.text('1234567890'), findsOneWidget);
    expect(find.text('test@example.com'), findsOneWidget);
  });

  testWidgets('Save Profile fires AuthProfileUpdateRequested event', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(800, 1600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    await tester.pumpWidget(makeTestableWidget());
    await tester.pumpAndSettle();

    // Find Save Profile checkmark button and tap (since Account tab is active)
    final saveButton = find.byKey(const Key('save_profile_button'));
    expect(saveButton, findsOneWidget);
    await tester.tap(saveButton);
    await tester.pump();

    // Verify event added
    verify(() => mockAuthBloc.add(const AuthProfileUpdateRequested(
      uid: 'user_123',
      firstName: 'John',
      lastName: 'Doe',
      jobTitle: 'Technician',
      phone: '+201234567890',
    ))).called(1);
  });

  testWidgets('Save Business Settings updates Hive and calls FetchAssets when Business tab is active', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(800, 1600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    await tester.pumpWidget(makeTestableWidget());
    await tester.pumpAndSettle();

    // Tap Business tab
    final businessTab = find.text('Business');
    expect(businessTab, findsOneWidget);
    await tester.tap(businessTab);
    await tester.pumpAndSettle();

    // Find Cap Threshold textfield
    final thresholdField = find.widgetWithText(TextFormField, 'Capitalization Threshold');
    expect(thresholdField, findsOneWidget);

    // Enter new threshold
    await tester.enterText(thresholdField, '8000');
    await tester.pump();

    // Tap save business checkmark button
    final finishButton = find.byKey(const Key('save_business_button'));
    expect(finishButton, findsOneWidget);
    await tester.runAsync(() async {
      await tester.tap(finishButton);
      await Future.delayed(const Duration(milliseconds: 100));
    });
    await tester.pump();

    // Check Hive settings box values
    final box = Hive.box('settings_box');
    expect(box.get('capitalization_threshold'), 8000.0);
    expect(box.get('currency'), 'EGP');

    // Check AssetsBloc fires FetchAssets
    verify(() => mockAssetsBloc.add(FetchAssets())).called(1);
  });

  testWidgets('Language settings sub-screen is pushed and radio selection triggers LocaleCubit', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(800, 1600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    await tester.pumpWidget(makeTestableWidget());
    await tester.pumpAndSettle();

    // Tap General tab
    final generalTab = find.text('General');
    expect(generalTab, findsOneWidget);
    await tester.tap(generalTab);
    await tester.pumpAndSettle();

    // Tap Language Settings list tile
    final languageTile = find.text('Language Settings');
    expect(languageTile, findsOneWidget);
    await tester.tap(languageTile);
    await tester.pumpAndSettle();

    // Language Screen should be pushed
    expect(find.byType(LanguageScreen), findsOneWidget);

    // Find Arabic radio button (using value 'ar')
    final arabicRadio = find.byWidgetPredicate((widget) => widget is RadioListTile<String> && widget.value == 'ar');
    expect(arabicRadio, findsOneWidget);
    await tester.tap(arabicRadio);
    await tester.pumpAndSettle();

    // Tap Save button
    final saveButton = find.text('Save');
    expect(saveButton, findsOneWidget);
    await tester.runAsync(() async {
      await tester.tap(saveButton);
      await tester.pump();
    });
    await tester.pumpAndSettle();

    // Verify it popped back to SettingsScreen
    expect(find.byType(LanguageScreen), findsNothing);
    expect(find.byType(SettingsScreen), findsOneWidget);

    // Check changeLocale was called
    verify(() => mockLocaleCubit.changeLocale('ar')).called(1);
  });

  testWidgets('Security settings sub-screen is pushed and toggle biometrics triggers BiometricService', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(800, 1600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    when(() => mockBiometricService.authenticate(
      localizedReason: 'Enable biometric authentication on startup',
    )).thenAnswer((_) async => true);

    await tester.pumpWidget(makeTestableWidget());
    await tester.pumpAndSettle();

    // Tap General tab
    final generalTab = find.text('General');
    expect(generalTab, findsOneWidget);
    await tester.tap(generalTab);
    await tester.pumpAndSettle();

    // Tap Security Settings list tile
    final securityTile = find.text('Security Settings');
    expect(securityTile, findsOneWidget);
    await tester.tap(securityTile);
    await tester.pumpAndSettle();

    // Security Screen should be pushed
    expect(find.byType(SecurityScreen), findsOneWidget);

    // Find SwitchListTile for Biometric Lock
    final biometricSwitch = find.byType(SwitchListTile);
    expect(biometricSwitch, findsOneWidget);
    await tester.runAsync(() async {
      await tester.tap(biometricSwitch);
      await tester.pump();
      
      // Verify authentication was prompted
      verify(() => mockBiometricService.authenticate(
        localizedReason: 'Enable biometric authentication on startup',
      )).called(1);

      // Verify biometric lock is true in Hive settings box
      expect(Hive.box('settings_box').get('biometric_lock'), true);
    });
  });
}
