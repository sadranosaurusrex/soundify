import 'dart:async';
import 'package:audio_session/audio_session.dart';
import 'package:just_audio/just_audio.dart';
import 'package:just_audio_background/just_audio_background.dart';
import '../core/constants/api_endpoints.dart';
import '../models/track_model.dart';

class AudioPlayerService {
  static const Map<String, String> _streamHeaders = {
    'User-Agent': 'SoundifyApp/1.0 (Flutter; Android)',
  };

  final AudioPlayer _player;

  List<TrackModel> _playlist = [];
  int _currentIndex = -1;
  StreamSubscription<PlayerState>? _playerStateSub;
  StreamSubscription<int?>? _currentIndexSub;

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

  AudioSource _buildAudioSource(TrackModel track) {
    final url = track.streamUrl.isNotEmpty
        ? track.streamUrl
        : ApiEndpoints.trackStream(track.id);

    return AudioSource.uri(
      Uri.parse(url),
      headers: _streamHeaders,
      tag: MediaItem(
        id: track.id,
        album: track.album ?? 'Soundify',
        title: track.title,
        artist: track.artist,
        artUri: (track.coverUrl != null && track.coverUrl!.isNotEmpty)
            ? Uri.tryParse(track.coverUrl!)
            : null,
        duration: Duration(seconds: track.duration),
      ),
    );
  }

  Future<void> setPlaylist(List<TrackModel> tracks, {int initialIndex = 0}) async {
    if (tracks.isEmpty) return;
    _playlist = List.from(tracks);
    _currentIndex = initialIndex.clamp(0, tracks.length - 1);

    final audioSources = _playlist.map(_buildAudioSource).toList();

    try {
      final concatenatingSource = ConcatenatingAudioSource(
        useLazyPreparation: true,
        children: audioSources,
      );

      await _player.setAudioSource(
        concatenatingSource,
        initialIndex: _currentIndex,
        initialPosition: Duration.zero,
      );

      await _player.play();
    } catch (_) {
      if (_currentIndex < _playlist.length) {
        await playSingleTrack(_playlist[_currentIndex]);
      }
    }
  }

  Future<void> playSingleTrack(TrackModel track) async {
    _playlist = [track];
    _currentIndex = 0;

    final source = _buildAudioSource(track);
    await _player.setAudioSource(source);
    await _player.play();
  }

  Future<void> play() async => await _player.play();
  Future<void> pause() async => await _player.pause();

  Future<void> seek(Duration position) async {
    await _player.seek(position);
  }

  Future<void> skipToNext() async {
    if (_player.hasNext) {
      await _player.seekToNext();
    } else if (_playlist.isNotEmpty && currentIndex < _playlist.length - 1) {
      _currentIndex = currentIndex + 1;
      await setPlaylist(_playlist, initialIndex: _currentIndex);
    }
  }

  Future<void> skipToPrevious() async {
    if (_player.position.inSeconds > 4) {
      await _player.seek(Duration.zero);
    } else if (_player.hasPrevious) {
      await _player.seekToPrevious();
    } else if (_playlist.isNotEmpty && currentIndex > 0) {
      _currentIndex = currentIndex - 1;
      await setPlaylist(_playlist, initialIndex: _currentIndex);
    }
  }

  Future<void> stop() async {
    await _player.stop();
  }

  void dispose() {
    _playerStateSub?.cancel();
    _currentIndexSub?.cancel();
    _player.dispose();
  }
}
