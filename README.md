# Soundify

**A Spotify-inspired online music streaming app built with Flutter, background audio playback, and secure JWT auth.**
**اپلیکیشن استریم آنلاین موسیقی با الهام از اسپاتیفای، پخش صوت در پس‌زمینه و احراز هویت امن JWT ساخته‌شده با فلاتر.**

![Flutter](https://img.shields.io/badge/Flutter-App-02569B?logo=flutter&logoColor=white)
![Dart](https://img.shields.io/badge/Dart-%5E3.13.5-0175C2?logo=dart&logoColor=white)
![Platform](https://img.shields.io/badge/Platform-Android-3DDC84?logo=android&logoColor=white)
![Audio](https://img.shields.io/badge/Audio-just__audio-1DB954)
![Theme](https://img.shields.io/badge/UI-Dark%20RTL%20(FA)-121212)

[English](#english) · [فارسی](#persian)

---

<a id="english"></a>

## Overview

**Soundify** is a Flutter music streaming client featuring a Spotify-inspired dark theme (`#1DB954` accent) and Persian RTL interface (`fa_IR`). It integrates REST API networking with automatic JWT token refresh, biometric launch verification, online audio streaming with HTTP Range support, background playback with Android media controls, playlists, favorites, and debounced search.

## Key Features

- **Authentication & Security**:
  - Registration and login forms with input validation (email, 8+ char password, username, display name).
  - 6-digit email **OTP verification** with a 60-second resend countdown timer.
  - Two-step **forgot password** flow (request reset code → set new password).
  - Encrypted JWT `Access Token` / `Refresh Token` storage via `flutter_secure_storage`.
  - Automatic token refresh on HTTP `401` using `Dio`'s `QueuedInterceptorsWrapper`.
  - **Biometric unlock** (`local_auth`) enforced on app launch, plus root/emulator detection (`security_service.dart`) surfaced in Profile.
- **Networking & Music Catalog**:
  - Unified `Dio` client targeting `https://soundify.easyfound.ir/api/v1` with custom `User-Agent` (for Cloudflare compatibility), timeouts, and localized Persian error mapping.
  - Featured and full paginated track catalog with album artwork caching (`cached_network_image`).
  - Live online search with a **500 ms debounce** helper (`debounce.dart`).
  - Server-synced **Favorites** toggle and full **Playlist CRUD** (create, edit, delete playlists; add/remove tracks).
  - Explicit loading, empty, and error-with-retry UI states.
- **Audio Streaming & Background Service**:
  - Online audio streaming with HTTP Range (`206 Partial Content`) support via `just_audio`.
  - Full playback controls: play/pause, next, previous, shuffle, loop modes, and seek bar with elapsed/total duration.
  - Continuous **background playback** and Android notification / lock-screen controls via `just_audio_background` (`AudioServiceFragmentActivity` and `POST_NOTIFICATIONS`).
  - Floating **Mini Player** across tabs and a **Full-Screen Player** with a rotating vinyl animation and quick like button.
- **UI/UX**:
  - Dark Spotify-style theme with Persian RTL layout (`fa_IR` default; `en_US` listed in `supportedLocales`).
  - One-time onboarding persisted with `shared_preferences` and animated splash screen with session verification.
  - 4-tab `MainShell`: Home, Search, Library (Playlists & Favorites), and Profile.

## Tech Stack & Dependencies

Exact packages from `pubspec.yaml` (Dart SDK `^3.13.5`):

| Package | Version | Purpose |
| :--- | :---: | :--- |
| `dio` | `^5.7.0` | REST client, auth interceptors, and queued token refresh |
| `flutter_secure_storage` | `^9.2.2` | Encrypted storage for JWT access/refresh tokens |
| `shared_preferences` | `^2.3.2` | Non-sensitive flags such as onboarding completion |
| `local_auth` | `^2.3.0` | Fingerprint / face biometric authentication |
| `just_audio` | `^0.9.40` | Streaming audio engine with HTTP 206 Range support |
| `just_audio_background` | `^0.0.1-beta.13` | Android background service & media notification controls |
| `audio_session` | `^0.1.21` | OS-level audio focus and session management |
| `provider` | `^6.1.2` | `ChangeNotifier`-based state management |
| `cached_network_image` | `^3.4.1` | Efficient loading and caching of album artwork |
| `intl` | `^0.20.3` | Locale and number/time formatting |
| `cupertino_icons` | `^1.0.8` | Cupertino icon set |
| `flutter_localizations` | `SDK` | Persian RTL localization delegates |

**Dev dependencies:** `flutter_test` (SDK), `flutter_lints` (`^6.0.0`).

## Project Structure

```text
soundify/
├── api_schema.json              # Backend API schema reference
├── Mid-term.pdf                 # Course midterm specification
├── lib/
│   ├── core/
│   │   ├── constants/           # api_endpoints.dart, app_colors.dart
│   │   ├── network/             # api_client.dart, api_exceptions.dart
│   │   ├── storage/             # secure_storage_service.dart
│   │   ├── theme/               # app_theme.dart
│   │   └── utils/               # debounce.dart
│   ├── models/                  # user_model, track_model, playlist_model, paginated_response
│   ├── providers/               # auth_provider, music_provider, player_provider
│   ├── services/                # audio_player_service.dart, security_service.dart
│   ├── ui/
│   │   ├── auth/                # login, register, otp_verification, forgot_password
│   │   ├── home/                # home_screen.dart
│   │   ├── library/             # library_screen.dart, playlist_detail_screen.dart
│   │   ├── onboarding/          # onboarding_screen.dart
│   │   ├── player/              # mini_player.dart, full_screen_player.dart
│   │   ├── profile/             # profile_screen.dart
│   │   ├── search/              # search_screen.dart
│   │   ├── splash/              # splash_screen.dart
│   │   ├── widgets/             # custom_text_field, error_retry_view, loading_indicator, playlist_form_dialog, track_tile
│   │   └── main_shell.dart
│   └── main.dart
├── test/                        # core_test, models_test, providers_test, widget_test
├── android/                     # minSdk 23, AudioServiceFragmentActivity, POST_NOTIFICATIONS
└── pubspec.yaml
```

## Prerequisites & Getting Started

- **Flutter SDK** compatible with Dart `^3.13.5` (previous README notes testing on Flutter 3.47 / Dart 3.13)
- **Android SDK** with `minSdk = 23` and **JDK 17**
- Active internet connection to reach the backend API

```bash
git clone https://github.com/sadranosaurusrex/soundify.git
cd soundify
flutter pub get
flutter run
```

### Analysis, Tests & Build

```bash
flutter analyze
flutter test --reporter=expanded

# Split release APK for arm64-v8a
flutter build apk --release --split-per-abi
```

## Notes

- **External backend**: Audio streaming, auth, playlists, and search rely on `https://soundify.easyfound.ir/api/v1`. If the remote server is offline or unreachable, network requests will return connection errors.
- **Android Gradle setup**: `android/build.gradle.kts` uses Aliyun Maven mirrors and forces library subprojects to `compileSdk = 36` via the AGP 9 `finalizeDsl` API.
- **Pre-release dependency**: Uses `just_audio_background: ^0.0.1-beta.13` as declared in `pubspec.yaml`.
- **Android-only scaffold**: Only the `android/` platform directory is committed in this repository; release builds currently use the debug signing key.

---

<a id="persian"></a>

<div dir="rtl">

## معرفی پروژه

**Soundify** یک اپلیکیشن استریم آنلاین موسیقی با فلاتر است که با رابط کاربری دارک الهام‌گرفته از اسپاتیفای (رنگ تاکیدی `#1DB954`) و چیدمان راست‌چین فارسی (`fa_IR`) پیاده‌سازی شده است. این پروژه شامل کلاینت شبکه REST با رفرش خودکار توکن JWT، قفل بیومتریک، پخش صوت با پشتیبانی از HTTP Range، سرویس پخش در پس‌زمینه، پلی‌لیست، علاقه‌مندی‌ها و جست‌وجوی زنده است.

## قابلیت‌های کلیدی

- **احراز هویت و امنیت**:
  - فرم‌های ثبت‌نام و ورود با اعتبارسنجی کامل (ایمیل، رمز عبور حداقل ۸ نویسه، نام کاربری و نام نمایشی).
  - تایید حساب با کد **OTP** ۶ رقمی ایمیل همراه با تایمر ۶۰ ثانیه‌ای برای ارسال مجدد.
  - بازیابی رمز عبور در دو مرحله (درخواست کد → ثبت رمز جدید).
  - ذخیره‌سازی امن `Access Token` و `Refresh Token` با `flutter_secure_storage`.
  - تمدید خودکار توکن در خطای `401` با `QueuedInterceptorsWrapper` در `Dio`.
  - ورود **بیومتریک** (`local_auth`) در هنگام اجرای برنامه، به همراه تشخیص Root و شبیه‌ساز (`security_service.dart`) در صفحه پروفایل.
- **شبکه و کاتالوگ موسیقی**:
  - کلاینت یکپارچه `Dio` متصل به سرور `https://soundify.easyfound.ir/api/v1` با `User-Agent` اختصاصی (سازگاری با Cloudflare)، مدیریت Timeout و ترجمه خطاها به فارسی.
  - نمایش ترک‌های منتخب و کاتالوگ کامل صفحه‌بندی‌شده با کش کاور آلبوم‌ها (`cached_network_image`).
  - جست‌وجوی آنلاین زنده همراه با **Debounce** ۵۰۰ میلی‌ثانیه‌ای (`debounce.dart`).
  - مدیریت علاقه‌مندی‌ها (Favorites) و عملیات کامل **CRUD پلی‌لیست‌ها** (ایجاد، ویرایش، حذف و افزودن/حذف آهنگ).
  - مدیریت کامل حالت‌های لودینگ، صفحه خالی و خطای اتصال با دکمه تلاش مجدد.
- **پخش صوت و سرویس پس‌زمینه**:
  - استریم آنلاین با پشتیبانی از پروتکل HTTP Range (`206 Partial Content`) از طریق `just_audio`.
  - کنترل‌های کامل پخش: Play/Pause، بعدی، قبلی، Shuffle، حالت تکرار و اسلایدر Seek Bar.
  - پخش مداوم در **پس‌زمینه** و کنترل مدیا در نوار اعلان و لاک‌اسکرین اندروید با `just_audio_background` (`AudioServiceFragmentActivity` و مجوز `POST_NOTIFICATIONS`).
  - **مینی‌پلیر شناور** در پایین صفحات و **پلیر تمام‌صفحه** با انیمیشن چرخش صفحه گرامافون و دکمه لایک.
- **رابط و تجربه کاربری**:
  - تم دارک مشابه اسپاتیفای و راست‌چین فارسی (با حضور `en_US` در `supportedLocales`).
  - صفحه Onboarding تک‌باره ذخیره‌شده با `shared_preferences` و اسپلش اسکرین با بررسی خودکار نشست.
  - ساختار اصلی ۴ تبه (`MainShell`): خانه، جست‌وجو، کتابخانه (پلی‌لیست‌ها و علاقه‌مندی‌ها) و پروفایل.

## فناوری‌ها و وابستگی‌ها

پکیج‌های دقیق مندرج در `pubspec.yaml` (نسخه Dart SDK برابر `^3.13.5`):

| پکیج | نسخه | کاربرد |
| :--- | :---: | :--- |
| `dio` | `^5.7.0` | کلاینت REST، اینترسپتور احراز هویت و رفرش خودکار توکن |
| `flutter_secure_storage` | `^9.2.2` | ذخیره‌سازی رمزنگاری‌شده توکن‌های JWT |
| `shared_preferences` | `^2.3.2` | ذخیره وضعیت‌های غیرحساس مثل اتمام Onboarding |
| `local_auth` | `^2.3.0` | احراز هویت بیومتریک (اثر انگشت / چهره) |
| `just_audio` | `^0.9.40` | موتور استریم صوت با پشتیبانی از HTTP 206 |
| `just_audio_background` | `^0.0.1-beta.13` | سرویس پس‌زمینه اندروید و کنترل‌های نوتیفیکیشن مدیا |
| `audio_session` | `^0.1.21` | مدیریت تمرکز صدا (Audio Focus) در سطح سیستم‌عامل |
| `provider` | `^6.1.2` | مدیریت وضعیت مبتنی بر `ChangeNotifier` |
| `cached_network_image` | `^3.4.1` | دانلود و کش بهینه کاور آلبوم‌ها |
| `intl` | `^0.20.3` | فرمت‌بندی استاندارد زبان و زمان |
| `cupertino_icons` | `^1.0.8` | مجموعه آیکون‌های کوپرتینو |
| `flutter_localizations` | `SDK` | پشتیبانی از محلی‌سازی فارسی و RTL |

**وابستگی‌های توسعه (Dev):** `flutter_test` (SDK)، `flutter_lints` (`^6.0.0`).

## ساختار پروژه

<div dir="ltr">

```text
soundify/
├── api_schema.json              # Backend API schema reference
├── Mid-term.pdf                 # Course midterm specification
├── lib/
│   ├── core/
│   │   ├── constants/           # api_endpoints.dart, app_colors.dart
│   │   ├── network/             # api_client.dart, api_exceptions.dart
│   │   ├── storage/             # secure_storage_service.dart
│   │   ├── theme/               # app_theme.dart
│   │   └── utils/               # debounce.dart
│   ├── models/                  # user_model, track_model, playlist_model, paginated_response
│   ├── providers/               # auth_provider, music_provider, player_provider
│   ├── services/                # audio_player_service.dart, security_service.dart
│   ├── ui/
│   │   ├── auth/                # login, register, otp_verification, forgot_password
│   │   ├── home/                # home_screen.dart
│   │   ├── library/             # library_screen.dart, playlist_detail_screen.dart
│   │   ├── onboarding/          # onboarding_screen.dart
│   │   ├── player/              # mini_player.dart, full_screen_player.dart
│   │   ├── profile/             # profile_screen.dart
│   │   ├── search/              # search_screen.dart
│   │   ├── splash/              # splash_screen.dart
│   │   ├── widgets/             # custom_text_field, error_retry_view, loading_indicator, playlist_form_dialog, track_tile
│   │   └── main_shell.dart
│   └── main.dart
├── test/                        # core_test, models_test, providers_test, widget_test
├── android/                     # minSdk 23, AudioServiceFragmentActivity, POST_NOTIFICATIONS
└── pubspec.yaml
```

</div>

## پیش‌نیازها و نحوه اجرا

- **Flutter SDK** سازگار با Dart `^3.13.5` (در README قبلی روی Flutter 3.47 / Dart 3.13 تست شده است)
- **Android SDK** با حداقل `minSdk = 23` و **JDK 17**
- اتصال اینترنت برای برقراری ارتباط با سرور بک‌اند

<div dir="ltr">

```bash
git clone https://github.com/sadranosaurusrex/soundify.git
cd soundify
flutter pub get
flutter run
```

</div>

### تحلیل ایستا، تست و ساخت APK

<div dir="ltr">

```bash
flutter analyze
flutter test --reporter=expanded

# Split release APK for arm64-v8a
flutter build apk --release --split-per-abi
```

</div>

## نکات فنی

- **وابستگی به سرور خارجی**: پخش موسیقی، احراز هویت، پلی‌لیست‌ها و جست‌وجو از آدرس `https://soundify.easyfound.ir/api/v1` استفاده می‌کنند؛ در صورت در دسترس نبودن سرور، درخواست‌ها با خطای اتصال مواجه می‌شوند.
- **تنظیمات Gradle اندروید**: فایل `android/build.gradle.kts` از مخازن آینه‌ای Aliyun استفاده می‌کند و با API جدید AGP 9 (`finalizeDsl`) مقدار `compileSdk` زیرپروژه‌های کتابخانه‌ای را روی `36` تنظیم می‌کند.
- **نسخه آزمایشی پکیج**: پروژه از `just_audio_background: ^0.0.1-beta.13` استفاده می‌کند.
- **پلتفرم موجود**: تنها پوشه پلتفرم `android/` در مخزن وجود دارد و امضای نسخه Release فعلاً با کلید `debug` انجام می‌شود.

</div>

---

<p align="center">Built by <a href="https://github.com/sadranosaurusrex">@sadranosaurusrex</a></p>
