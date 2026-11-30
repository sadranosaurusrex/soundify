import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:local_auth/local_auth.dart';

/// گزارش وضعیت امنیتی دستگاه و قابلیت بیومتریک آن
class DeviceSecurityStatus {
  final bool isRooted;
  final bool isEmulator;
  final bool canUseBiometrics;
  final List<BiometricType> availableBiometrics;

  const DeviceSecurityStatus({
    required this.isRooted,
    required this.isEmulator,
    required this.canUseBiometrics,
    required this.availableBiometrics,
  });

  /// دستگاه زمانی امن محسوب می‌شود که نه روت شده باشد و نه شبیه‌ساز باشد
  bool get isSecure => !isRooted && !isEmulator;
}

/// سرویس بررسی امنیت دستگاه (Root / Emulator) و احراز هویت بیومتریک
class SecurityService {
  final LocalAuthentication _localAuth;

  // تزریق اختیاری LocalAuthentication برای قابلیت تست واحد بدون نیاز به سخت‌افزار گوشی
  SecurityService({LocalAuthentication? localAuth})
      : _localAuth = localAuth ?? LocalAuthentication();

  // --- احراز هویت بیومتریک (Biometric Authentication) ---

  /// بررسی اینکه آیا گوشی هم سخت‌افزار بیومتریک دارد و هم سیستم‌عامل از آن پشتیبانی می‌کند
  Future<bool> canAuthenticateWithBiometrics() async {
    try {
      final canCheck = await _localAuth.canCheckBiometrics;
      final isDeviceSupported = await _localAuth.isDeviceSupported();
      return canCheck && isDeviceSupported;
    } catch (_) {
      return false;
    }
  }

  /// دریافت لیست روش‌های بیومتریک ثبت‌شده روی گوشی (مثل اثر انگشت یا چهره)
  Future<List<BiometricType>> getAvailableBiometrics() async {
    try {
      return await _localAuth.getAvailableBiometrics();
    } catch (_) {
      return [];
    }
  }

  /// باز کردن پنجره سیستم‌عامل برای اسکن اثر انگشت یا چهره
  Future<bool> authenticateWithBiometrics({
    String reason = 'لطفاً هویت خود را با اثر انگشت یا چهره تایید کنید',
  }) async {
    try {
      return await _localAuth.authenticate(
        localizedReason: reason,
        options: const AuthenticationOptions(
          stickyAuth: true,
          biometricOnly: true,
        ),
      );
    } catch (_) {
      return false;
    }
  }

  // --- بررسی امنیت دستگاه (Root & Emulator Detection) ---

  /// اجرای کامل معاینه امنیتی گوشی و برگرداندن گزارش یکپارچه
  Future<DeviceSecurityStatus> checkDeviceSecurity() async {
    var isRooted = false;
    var isEmulator = false;

    // بررسی مسیرهای سیستمی اندروید فقط زمانی که واقعاً روی اندروید اجرا می‌شویم
    if (!kIsWeb && Platform.isAndroid) {
      isRooted = _checkAndroidRoot();
      isEmulator = _checkAndroidEmulator();
    }

    // اجرای هم‌زمان بررسی‌های بیومتریک برای سرعت بیشتر
    final results = await Future.wait([
      canAuthenticateWithBiometrics(),
      getAvailableBiometrics(),
    ]);

    return DeviceSecurityStatus(
      isRooted: isRooted,
      isEmulator: isEmulator,
      canUseBiometrics: results[0] as bool,
      availableBiometrics: results[1] as List<BiometricType>,
    );
  }

  /// بررسی وجود فایل‌های اجرایی Root (باینری su) در مسیرهای معروف سیستم‌عامل
  bool _checkAndroidRoot() {
    const suPaths = [
      '/system/app/Superuser.apk',
      '/sbin/su',
      '/system/bin/su',
      '/system/xbin/su',
      '/data/local/xbin/su',
      '/data/local/bin/su',
      '/system/sd/xbin/su',
      '/system/bin/failsafe/su',
      '/data/local/su',
      '/su/bin/su',
    ];

    for (final path in suPaths) {
      try {
        if (File(path).existsSync()) {
          return true;
        }
      } catch (_) {}
    }

    // بررسی دوم: آیا دستور سیستمی su در PATH لینوکس/اندروید پیدا می‌شود؟
    try {
      final res = Process.runSync('which', ['su']);
      if (res.exitCode == 0 && res.stdout.toString().trim().isNotEmpty) {
        return true;
      }
    } catch (_) {}

    return false;
  }

  /// بررسی نشانه‌های اجرای برنامه درون شبیه‌ساز (QEMU / Goldfish / AVD)
  bool _checkAndroidEmulator() {
    const emulatorPaths = [
      '/dev/socket/qemud',
      '/dev/qemu_pipe',
      '/dev/goldfish_pipe',
      '/sys/qemu_trace',
      '/system/lib/libc_malloc_debug_qemu.so',
    ];

    for (final path in emulatorPaths) {
      try {
        if (File(path).existsSync()) {
          return true;
        }
      } catch (_) {}
    }

    // بررسی ویژگی‌های سیستمی (System Properties) شبیه‌سازهای مدرن اندروید
    try {
      final qemu = Process.runSync('getprop', ['ro.kernel.qemu']);
      if (qemu.exitCode == 0 && qemu.stdout.toString().trim() == '1') {
        return true;
      }

      final hardware = Process.runSync('getprop', ['ro.hardware']);
      final hwVal = hardware.stdout.toString().toLowerCase();
      if (hwVal.contains('goldfish') || hwVal.contains('ranchu')) {
        return true;
      }
    } catch (_) {}

    return false;
  }
}
