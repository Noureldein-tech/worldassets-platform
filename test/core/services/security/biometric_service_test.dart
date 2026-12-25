import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:local_auth/local_auth.dart';
import 'package:mocktail/mocktail.dart';
import 'package:assets_management/core/services/security/biometric_service.dart';

class MockLocalAuthentication extends Mock implements LocalAuthentication {}

void main() {
  late MockLocalAuthentication mockLocalAuth;
  late BiometricService biometricService;

  setUp(() {
    mockLocalAuth = MockLocalAuthentication();
    biometricService = BiometricService(auth: mockLocalAuth);
  });

  group('isBiometricsAvailable', () {
    test('should return true when both canCheckBiometrics and isDeviceSupported are true', () async {
      when(() => mockLocalAuth.canCheckBiometrics).thenAnswer((_) async => true);
      when(() => mockLocalAuth.isDeviceSupported()).thenAnswer((_) async => true);

      final result = await biometricService.isBiometricsAvailable();

      expect(result, isTrue);
      verify(() => mockLocalAuth.canCheckBiometrics).called(1);
    });

    test('should return true when canCheckBiometrics is false but isDeviceSupported is true', () async {
      when(() => mockLocalAuth.canCheckBiometrics).thenAnswer((_) async => false);
      when(() => mockLocalAuth.isDeviceSupported()).thenAnswer((_) async => true);

      final result = await biometricService.isBiometricsAvailable();

      expect(result, isTrue);
    });

    test('should return false when both canCheckBiometrics and isDeviceSupported are false', () async {
      when(() => mockLocalAuth.canCheckBiometrics).thenAnswer((_) async => false);
      when(() => mockLocalAuth.isDeviceSupported()).thenAnswer((_) async => false);

      final result = await biometricService.isBiometricsAvailable();

      expect(result, isFalse);
    });

    test('should return false on PlatformException', () async {
      when(() => mockLocalAuth.canCheckBiometrics).thenThrow(PlatformException(code: 'ERROR'));

      final result = await biometricService.isBiometricsAvailable();

      expect(result, isFalse);
    });
  });

  group('authenticate', () {
    test('should return true when authentication succeeds', () async {
      when(() => mockLocalAuth.canCheckBiometrics).thenAnswer((_) async => true);
      when(() => mockLocalAuth.isDeviceSupported()).thenAnswer((_) async => true);
      when(() => mockLocalAuth.authenticate(
            localizedReason: 'Test reason',
            biometricOnly: true,
            persistAcrossBackgrounding: true,
          )).thenAnswer((_) async => true);

      final result = await biometricService.authenticate(localizedReason: 'Test reason');

      expect(result, isTrue);
      verify(() => mockLocalAuth.authenticate(
            localizedReason: 'Test reason',
            biometricOnly: true,
            persistAcrossBackgrounding: true,
          )).called(1);
    });

    test('should return false when device does not support biometrics', () async {
      when(() => mockLocalAuth.canCheckBiometrics).thenAnswer((_) async => false);
      when(() => mockLocalAuth.isDeviceSupported()).thenAnswer((_) async => false);

      final result = await biometricService.authenticate(localizedReason: 'Test reason');

      expect(result, isFalse);
      verifyNever(() => mockLocalAuth.authenticate(
            localizedReason: any(named: 'localizedReason'),
            biometricOnly: any(named: 'biometricOnly'),
            persistAcrossBackgrounding: any(named: 'persistAcrossBackgrounding'),
          ));
    });

    test('should return false when authentication fails', () async {
      when(() => mockLocalAuth.canCheckBiometrics).thenAnswer((_) async => true);
      when(() => mockLocalAuth.isDeviceSupported()).thenAnswer((_) async => true);
      when(() => mockLocalAuth.authenticate(
            localizedReason: 'Test reason',
            biometricOnly: true,
            persistAcrossBackgrounding: true,
          )).thenAnswer((_) async => false);

      final result = await biometricService.authenticate(localizedReason: 'Test reason');

      expect(result, isFalse);
    });

    test('should return false on PlatformException during authentication', () async {
      when(() => mockLocalAuth.canCheckBiometrics).thenAnswer((_) async => true);
      when(() => mockLocalAuth.isDeviceSupported()).thenAnswer((_) async => true);
      when(() => mockLocalAuth.authenticate(
            localizedReason: 'Test reason',
            biometricOnly: true,
            persistAcrossBackgrounding: true,
          )).thenThrow(PlatformException(code: 'ERROR'));

      final result = await biometricService.authenticate(localizedReason: 'Test reason');

      expect(result, isFalse);
    });
  });
}
