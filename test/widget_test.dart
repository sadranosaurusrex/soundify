import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:soundify/core/network/api_client.dart';
import 'package:soundify/core/storage/secure_storage_service.dart';
import 'package:soundify/core/theme/app_theme.dart';
import 'package:soundify/models/playlist_model.dart';
import 'package:soundify/providers/auth_provider.dart';
import 'package:soundify/providers/music_provider.dart';
import 'package:soundify/services/security_service.dart';
import 'package:soundify/ui/auth/login_screen.dart';
import 'package:soundify/ui/auth/otp_verification_screen.dart';
import 'package:soundify/ui/library/library_screen.dart';
import 'package:soundify/ui/widgets/custom_text_field.dart';
import 'package:soundify/ui/widgets/error_retry_view.dart';

class _StubStorage extends Fake implements SecureStorageService {
  @override
  Future<String?> getAccessToken() async => null;

  @override
  Future<String?> getRefreshToken() async => null;
}

class _StubSecurity extends Fake implements SecurityService {}

class _FakeMusicProvider extends MusicProvider {
  _FakeMusicProvider()
      : super(apiClient: ApiClient(secureStorageService: _StubStorage()));

  String? createdPlaylistName;

  @override
  Future<void> fetchPlaylists() async {}

  @override
  Future<void> fetchFavorites() async {}

  @override
  Future<PlaylistModel?> createPlaylist({
    required String name,
    String? description,
    bool isPublic = false,
  }) async {
    createdPlaylistName = name;
    return PlaylistModel(
      id: 1,
      name: name,
      description: description,
      isPublic: isPublic,
      trackCount: 0,
    );
  }
}

Widget _wrapWithApp(Widget child, {AuthProvider? auth}) {
  return MultiProvider(
    providers: [
      ChangeNotifierProvider<AuthProvider>(
        create: (_) =>
            auth ??
            AuthProvider(
              apiClient: ApiClient(secureStorageService: _StubStorage()),
              secureStorageService: _StubStorage(),
              securityService: _StubSecurity(),
            ),
      ),
    ],
    child: MaterialApp(
      theme: AppTheme.darkTheme,
      home: Directionality(
        textDirection: TextDirection.rtl,
        child: child,
      ),
    ),
  );
}

void main() {
  group('Reusable Widget Tests', () {
    testWidgets('CustomTextField toggles password visibility', (tester) async {
      final controller = TextEditingController();
      await tester.pumpWidget(
        _wrapWithApp(
          Scaffold(
            body: CustomTextField(
              controller: controller,
              label: 'رمز عبور',
              isPassword: true,
            ),
          ),
        ),
      );

      expect(find.byIcon(Icons.visibility_off), findsOneWidget);
      await tester.tap(find.byIcon(Icons.visibility_off));
      await tester.pump();
      expect(find.byIcon(Icons.visibility), findsOneWidget);

      controller.dispose();
    });

    testWidgets('ErrorRetryView displays message and triggers retry callback', (tester) async {
      var retried = false;
      await tester.pumpWidget(
        _wrapWithApp(
          Scaffold(
            body: ErrorRetryView(
              message: 'خطا در برقراری ارتباط',
              onRetry: () => retried = true,
            ),
          ),
        ),
      );

      expect(find.text('خطا در برقراری ارتباط'), findsOneWidget);
      await tester.tap(find.text('تلاش مجدد'));
      expect(retried, isTrue);
    });
  });

  group('Auth Screens Widget Tests', () {
    testWidgets('LoginScreen validates empty fields and renders OTP link', (tester) async {
      await tester.pumpWidget(_wrapWithApp(const LoginScreen()));

      expect(find.text('ورود به ساندیفای'), findsOneWidget);
      expect(find.text('تأیید حساب (OTP)'), findsOneWidget);

      await tester.tap(find.text('ورود'));
      await tester.pump();

      expect(find.text('لطفاً ایمیل خود را وارد کنید.'), findsOneWidget);
      expect(find.text('لطفاً رمز عبور خود را وارد کنید.'), findsOneWidget);
    });

    testWidgets('OtpVerificationScreen shows 60s countdown and validates 6 digits', (tester) async {
      await tester.pumpWidget(
        _wrapWithApp(
          const OtpVerificationScreen(email: 'student@example.com'),
        ),
      );

      expect(find.text('امکان ارسال مجدد کد پس از 60 ثانیه'), findsOneWidget);

      await tester.tap(find.text('تأیید و فعال‌سازی'));
      await tester.pump();

      expect(find.text('لطفاً کد تایید را وارد کنید.'), findsOneWidget);
    });
  });

  group('Library Screen Dialog Regression Tests', () {
    testWidgets('Create playlist dialog closes cleanly on cancel without controller dispose crash', (tester) async {
      final music = _FakeMusicProvider();
      await tester.pumpWidget(
        ChangeNotifierProvider<MusicProvider>.value(
          value: music,
          child: MaterialApp(
            theme: AppTheme.darkTheme,
            home: const LibraryScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byIcon(Icons.add_rounded).first);
      await tester.pumpAndSettle();

      await tester.tap(find.text('انصراف'));
      await tester.pumpAndSettle();

      expect(music.createdPlaylistName, isNull);
    });

    testWidgets('Create playlist dialog submits and closes cleanly on create', (tester) async {
      final music = _FakeMusicProvider();
      await tester.pumpWidget(
        ChangeNotifierProvider<MusicProvider>.value(
          value: music,
          child: MaterialApp(
            theme: AppTheme.darkTheme,
            home: const LibraryScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byIcon(Icons.add_rounded).first);
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextField).first, 'My Playlist');
      await tester.tap(find.text('ایجاد'));
      await tester.pumpAndSettle();

      expect(music.createdPlaylistName, equals('My Playlist'));
    });
  });
}
