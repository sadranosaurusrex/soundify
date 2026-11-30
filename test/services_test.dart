import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:local_auth/local_auth.dart';
import 'package:soundify/services/security_service.dart';

/// سنسور بیومتریک شبیه‌سازی‌شده برای تست SecurityService بدون نیاز به گوشی واقعی
class _FakeLocalAuth extends Fake implements LocalAuthentication {
  bool canCheckResult = true;
  bool isSupportedResult = true;
  List<BiometricType> availableResult = [BiometricType.fingerprint];
  bool authResult = true;
  bool shouldThrow = false;
  AuthenticationOptions? lastOptions;
  String? lastReason;

  @override
  Future<bool> get canCheckBiometrics async {
    if (shouldThrow) throw PlatformException(code: 'unavailable');
    return canCheckResult;
  }

  @override
  Future<bool> isDeviceSupported() async {
    if (shouldThrow) throw PlatformException(code: 'unavailable');
    return isSupportedResult;
  }

  @override
  Future<List<BiometricType>> getAvailableBiometrics() async {
    if (shouldThrow) throw PlatformException(code: 'unavailable');
    return availableResult;
  }

  @override
  Future<bool> authenticate({
    required String localizedReason,
    Iterable<Object> authMessages = const [],
    AuthenticationOptions options = const AuthenticationOptions(),
  }) async {
    if (shouldThrow) throw PlatformException(code: 'locked_out');
    lastReason = localizedReason;
    lastOptions = options;
    return authResult;
  }
}

void main() {
  group('DeviceSecurityStatus Tests', () {
    test('isSecure is true only when neither rooted nor emulator', () {
      const clean = DeviceSecurityStatus(
        isRooted: false,
        isEmulator: false,
        canUseBiometrics: true,
        availableBiometrics: [BiometricType.fingerprint],
      );
      const rooted = DeviceSecurityStatus(
        isRooted: true,
        isEmulator: false,
        canUseBiometrics: true,
        availableBiometrics: [],
      );
      const emulator = DeviceSecurityStatus(
        isRooted: false,
        isEmulator: true,
        canUseBiometrics: false,
        availableBiometrics: [],
      );

      expect(clean.isSecure, isTrue);
      expect(rooted.isSecure, isFalse);
      expect(emulator.isSecure, isFalse);
    });
  });

  group('SecurityService Tests', () {
    late _FakeLocalAuth fakeAuth;
    late SecurityService service;

    setUp(() {
      fakeAuth = _FakeLocalAuth();
      service = SecurityService(localAuth: fakeAuth);
    });

    test('canAuthenticateWithBiometrics requires both hardware and OS support', () async {
      expect(await service.canAuthenticateWithBiometrics(), isTrue);

      fakeAuth.isSupportedResult = false;
      expect(await service.canAuthenticateWithBiometrics(), isFalse);

      fakeAuth.isSupportedResult = true;
      fakeAuth.shouldThrow = true;
      expect(await service.canAuthenticateWithBiometrics(), isFalse);
    });

    test('getAvailableBiometrics returns enrolled types and [] on error', () async {
      final list = await service.getAvailableBiometrics();
      expect(list, equals([BiometricType.fingerprint]));

      fakeAuth.shouldThrow = true;
      expect(await service.getAvailableBiometrics(), isEmpty);
    });

    test('authenticateWithBiometrics forwards stickyAuth & biometricOnly and handles errors', () async {
      final ok = await service.authenticateWithBiometrics(reason: 'تایید هویت تست');

      expect(ok, isTrue);
      expect(fakeAuth.lastReason, equals('تایید هویت تست'));
      expect(fakeAuth.lastOptions?.stickyAuth, isTrue);
      expect(fakeAuth.lastOptions?.biometricOnly, isTrue);

      fakeAuth.shouldThrow = true;
      expect(await service.authenticateWithBiometrics(), isFalse);
    });

    test('checkDeviceSecurity aggregates biometric status cleanly', () async {
      final status = await service.checkDeviceSecurity();

      expect(status.canUseBiometrics, isTrue);
      expect(status.availableBiometrics, equals([BiometricType.fingerprint]));
      expect(status.isSecure, isTrue);
    });
  });
}
