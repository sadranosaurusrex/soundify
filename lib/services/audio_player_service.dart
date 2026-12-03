import 'dart:async';
import 'package:audio_session/audio_session.dart';
import 'package:just_audio/just_audio.dart';
import '../models/track_model.dart';

/// سرویس مدیریت پخش صوت، صف پخش (Playlist) و استریم‌های وضعیت پلیر
class AudioPlayerService {
  static const Map<String, String> _streamHeaders = {
    'User-Agent': 'SoundifyApp/1.0 (Flutter; Android)',
  };

  final AudioPlayer _player;

  List<TrackModel> _playlist = [];
  int _currentIndex = -1;
  StreamSubscription<PlayerState>? _playerStateSub;
  StreamSubscription<int?>? _currentIndexSub;

  // تزریق اختیاری AudioPlayer برای قابلیت تست واحد بدون نیاز به سخت‌افزار صوتی
  AudioPlayerService({AudioPlayer? player}) : _player = player ?? AudioPlayer();

  AudioPlayer get player => _player;
  List<TrackModel> get playlist => _playlist;
  int get currentIndex => _player.currentIndex ?? _currentIndex;

  TrackModel? get currentTrack {
    final idx = currentIndex;
    return (idx >= 0 && idx < _playlist.length) ? _playlist[idx] : null;
  }

  // Streams
  Stream<Duration> get positionStream => _player.positionStream;
  Stream<Duration?> get durationStream => _player.durationStream;
  Stream<PlayerState> get playerStateStream => _player.playerStateStream;
  Stream<SequenceState?> get sequenceStateStream => _player.sequenceStateStream;

  /// راه‌اندازی نشست صوتی (AudioSession) و گوش دادن به رویدادهای تغییر وضعیت پلیر
  Future<void> init() async {
    final session = await AudioSession.instance;
    await session.configure(const AudioSessionConfiguration.music());

    _playerStateSub = _player.playerStateStream.listen((state) {
      if (state.processingState == ProcessingState.completed) {
        if (_playlist.isNotEmpty && currentIndex < _playlist.length - 1) {
          skipToNext();
        }
      }
    });

    _currentIndexSub = _player.currentIndexStream.listen((index) {
      if (index != null && index >= 0 && index < _playlist.length) {
        _currentIndex = index;
      }
    });
  }

  // متد skipToNext در گام کنترل‌های پخش تکمیل می‌شود
  Future<void> skipToNext() async {}

  /// آزادسازی اشتراک استریم‌ها و منابع پلیر برای جلوگیری از Memory Leak
  void dispose() {
    _playerStateSub?.cancel();
    _currentIndexSub?.cancel();
    _player.dispose();
  }
}
