import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import '../core/constants/api_endpoints.dart';
import '../core/network/api_client.dart';
import '../core/network/api_exceptions.dart';
import '../models/paginated_response.dart';
import '../models/playlist_model.dart';
import '../models/track_model.dart';

class MusicProvider extends ChangeNotifier {
  final ApiClient apiClient;

  // Home data
  List<TrackModel> _featuredTracks = [];
  List<TrackModel> _allTracks = [];
  bool _isLoadingHome = false;
  bool _isLoadingMore = false;
  bool _hasMoreTracks = true;
  int _currentPage = 1;
  String? _homeError;

  // Search data
  List<TrackModel> _searchResults = [];
  bool _isSearching = false;
  String? _searchError;
  String _lastSearchQuery = '';
  int _searchRequestId = 0;
  CancelToken? _searchCancelToken;

  // Favorites data
  List<TrackModel> _favoriteTracks = [];
  final Set<String> _favoriteIds = {};
  bool _isLoadingFavorites = false;

  // Playlists data
  List<PlaylistModel> _playlists = [];
  bool _isLoadingPlaylists = false;
  String? _actionError;

  // Getters
  List<TrackModel> get featuredTracks => _featuredTracks;
  List<TrackModel> get allTracks => _allTracks;
  bool get isLoadingHome => _isLoadingHome;
  bool get isLoadingMore => _isLoadingMore;
  bool get hasMoreTracks => _hasMoreTracks;
  String? get homeError => _homeError;

  List<TrackModel> get searchResults => _searchResults;
  bool get isSearching => _isSearching;
  String? get searchError => _searchError;
  String get lastSearchQuery => _lastSearchQuery;

  List<TrackModel> get favoriteTracks => _favoriteTracks;
  bool get isLoadingFavorites => _isLoadingFavorites;
  bool isFavorite(String trackId) => _favoriteIds.contains(trackId);

  List<PlaylistModel> get playlists => _playlists;
  bool get isLoadingPlaylists => _isLoadingPlaylists;
  String? get actionError => _actionError;

  MusicProvider({required this.apiClient});

  void clearActionError() {
    _actionError = null;
  }

  void clearUserData() {
    _featuredTracks = [];
    _allTracks = [];
    _currentPage = 1;
    _hasMoreTracks = true;
    _homeError = null;
    _searchResults = [];
    _searchError = null;
    _lastSearchQuery = '';
    _favoriteTracks = [];
    _favoriteIds.clear();
    _playlists = [];
    _actionError = null;
    notifyListeners();
  }

  // --- Home Data ---
  Future<void> fetchHomeData() async {
    _isLoadingHome = true;
    _homeError = null;
    _currentPage = 1;
    _hasMoreTracks = true;
    notifyListeners();

    try {
      // 1. Featured tracks
      final featRes = await apiClient.get(
        ApiEndpoints.tracksFeatured,
        queryParameters: {'page_size': 15},
      );
      if (featRes.statusCode == 200 && featRes.data != null) {
        final paginated = PaginatedResponse<TrackModel>.fromJson(
          featRes.data as Map<String, dynamic>,
          (json) => TrackModel.fromJson(json),
        );
        _featuredTracks = paginated.results;
      }

      // 2. All tracks catalog (page 1)
      final allRes = await apiClient.get(
        ApiEndpoints.tracks,
        queryParameters: {'page': 1, 'page_size': 25},
      );
      if (allRes.statusCode == 200 && allRes.data != null) {
        final paginated = PaginatedResponse<TrackModel>.fromJson(
          allRes.data as Map<String, dynamic>,
          (json) => TrackModel.fromJson(json),
        );
        _allTracks = paginated.results;
        _hasMoreTracks = paginated.hasMore;
      }

      // Seed favorite IDs from tracks response, then sync full favorites list
      for (final t in [..._featuredTracks, ..._allTracks]) {
        if (t.isFavorite) _favoriteIds.add(t.id);
      }
      await fetchFavorites();

      _isLoadingHome = false;
      notifyListeners();
    } on ApiException catch (e) {
      _homeError = e.message;
      _isLoadingHome = false;
      notifyListeners();
    } catch (_) {
      _homeError = 'خطایی در دریافت اطلاعات صفحه اصلی رخ داد.';
      _isLoadingHome = false;
      notifyListeners();
    }
  }

  Future<void> loadMoreTracks() async {
    if (_isLoadingMore || !_hasMoreTracks || _isLoadingHome) return;

    _isLoadingMore = true;
    notifyListeners();

    try {
      final nextPage = _currentPage + 1;
      final res = await apiClient.get(
        ApiEndpoints.tracks,
        queryParameters: {'page': nextPage, 'page_size': 25},
      );

      if (res.statusCode == 200 && res.data != null) {
        final paginated = PaginatedResponse<TrackModel>.fromJson(
          res.data as Map<String, dynamic>,
          (json) => TrackModel.fromJson(json),
        );
        _allTracks = [..._allTracks, ...paginated.results];
        _currentPage = nextPage;
        _hasMoreTracks = paginated.hasMore;
        for (final t in paginated.results) {
          if (t.isFavorite) _favoriteIds.add(t.id);
        }
      }
    } catch (_) {
      // Fail silently on scroll load-more; user can retry
    }

    _isLoadingMore = false;
    notifyListeners();
  }

  // --- Search Tracks (with Debounce + CancelToken + race-condition guard) ---
  Future<void> searchTracks(String query) async {
    final trimmed = query.trim();
    _lastSearchQuery = trimmed;
    final requestId = ++_searchRequestId;

    _searchCancelToken?.cancel();
    _searchCancelToken = null;

    if (trimmed.isEmpty) {
      _searchResults = [];
      _isSearching = false;
      _searchError = null;
      notifyListeners();
      return;
    }

    final cancelToken = CancelToken();
    _searchCancelToken = cancelToken;

    _isSearching = true;
    _searchError = null;
    notifyListeners();

    try {
      final res = await apiClient.get(
        ApiEndpoints.tracks,
        queryParameters: {'q': trimmed, 'page_size': 30},
        cancelToken: cancelToken,
      );

      if (requestId != _searchRequestId) return;

      if (res.statusCode == 200 && res.data != null) {
        final paginated = PaginatedResponse<TrackModel>.fromJson(
          res.data as Map<String, dynamic>,
          (json) => TrackModel.fromJson(json),
        );
        _searchResults = paginated.results;
      }
    } on ApiException catch (e) {
      if (requestId != _searchRequestId || cancelToken.isCancelled) return;
      _searchError = e.message;
    } catch (_) {
      if (requestId != _searchRequestId || cancelToken.isCancelled) return;
      _searchError = 'خطایی در جستجو رخ داد.';
    }

    if (requestId == _searchRequestId) {
      _isSearching = false;
      notifyListeners();
    }
  }

  // --- Favorites Management ---
  Future<void> fetchFavorites() async {
    _isLoadingFavorites = true;
    notifyListeners();

    try {
      final res = await apiClient.get(
        ApiEndpoints.favorites,
        queryParameters: {'page_size': 50},
      );

      if (res.statusCode == 200 && res.data != null) {
        final paginated = PaginatedResponse<TrackModel>.fromJson(
          res.data as Map<String, dynamic>,
          (json) => TrackModel.fromJson(json),
        );
        _favoriteTracks = paginated.results;
        _favoriteIds.clear();
        for (var t in _favoriteTracks) {
          _favoriteIds.add(t.id);
        }
      }
    } catch (_) {}

    _isLoadingFavorites = false;
    notifyListeners();
  }

  Future<void> toggleFavorite(TrackModel track) async {
    final currentlyFavorite = _favoriteIds.contains(track.id);
    _actionError = null;

    // Optimistic UI update
    if (currentlyFavorite) {
      _favoriteIds.remove(track.id);
      _favoriteTracks.removeWhere((t) => t.id == track.id);
    } else {
      _favoriteIds.add(track.id);
      _favoriteTracks.insert(0, track.copyWith(isFavorite: true));
    }
    notifyListeners();

    try {
      if (currentlyFavorite) {
        await apiClient.delete(ApiEndpoints.favoriteItem(track.id));
      } else {
        await apiClient.post(
          ApiEndpoints.favorites,
          data: {'track_id': track.id},
        );
      }
    } on ApiException catch (e) {
      _actionError = e.message;
      _revertFavoriteOptimisticUpdate(track, currentlyFavorite);
    } catch (_) {
      _actionError = 'خطا در به‌روزرسانی علاقه‌مندی‌ها.';
      _revertFavoriteOptimisticUpdate(track, currentlyFavorite);
    }
  }

  void _revertFavoriteOptimisticUpdate(TrackModel track, bool wasFavorite) {
    if (wasFavorite) {
      _favoriteIds.add(track.id);
      _favoriteTracks.insert(0, track.copyWith(isFavorite: true));
    } else {
      _favoriteIds.remove(track.id);
      _favoriteTracks.removeWhere((t) => t.id == track.id);
    }
    notifyListeners();
  }

  // --- Playlists CRUD ---
  Future<void> fetchPlaylists() async {
    _isLoadingPlaylists = true;
    notifyListeners();

    try {
      final res = await apiClient.get(
        ApiEndpoints.playlists,
        queryParameters: {'page_size': 50},
      );

      if (res.statusCode == 200 && res.data != null) {
        final paginated = PaginatedResponse<PlaylistModel>.fromJson(
          res.data as Map<String, dynamic>,
          (json) => PlaylistModel.fromJson(json),
        );
        _playlists = paginated.results;
      }
    } catch (_) {}

    _isLoadingPlaylists = false;
    notifyListeners();
  }

  Future<PlaylistModel?> createPlaylist({
    required String name,
    String? description,
    bool isPublic = false,
  }) async {
    _actionError = null;
    try {
      final res = await apiClient.post(
        ApiEndpoints.playlists,
        data: {
          'name': name.trim(),
          if (description != null && description.isNotEmpty)
            'description': description.trim(),
          'is_public': isPublic,
        },
      );

      if (res.statusCode == 201 && res.data != null) {
        final newPlaylist = PlaylistModel.fromJson(res.data as Map<String, dynamic>);
        _playlists.insert(0, newPlaylist);
        notifyListeners();
        return newPlaylist;
      }
    } on ApiException catch (e) {
      _actionError = e.message;
    } catch (_) {
      _actionError = 'خطا در ایجاد پلی‌لیست.';
    }
    return null;
  }

  Future<bool> updatePlaylist({
    required int id,
    String? name,
    String? description,
    bool? isPublic,
  }) async {
    _actionError = null;
    try {
      final res = await apiClient.patch(
        ApiEndpoints.playlistDetail(id),
        data: {
          'name': ?name?.trim(),
          'description': ?description?.trim(),
          'is_public': ?isPublic,
        },
      );

      if (res.statusCode == 200 && res.data != null) {
        final updated = PlaylistModel.fromJson(res.data as Map<String, dynamic>);
        final index = _playlists.indexWhere((p) => p.id == id);
        if (index != -1) {
          _playlists[index] = updated;
          notifyListeners();
        }
        return true;
      }
    } on ApiException catch (e) {
      _actionError = e.message;
    } catch (_) {
      _actionError = 'خطا در ویرایش پلی‌لیست.';
    }
    return false;
  }

  Future<bool> deletePlaylist(int id) async {
    _actionError = null;
    try {
      final res = await apiClient.delete(ApiEndpoints.playlistDetail(id));
      if (res.statusCode == 204 || res.statusCode == 200) {
        _playlists.removeWhere((p) => p.id == id);
        notifyListeners();
        return true;
      }
    } on ApiException catch (e) {
      _actionError = e.message;
    } catch (_) {
      _actionError = 'خطا در حذف پلی‌لیست.';
    }
    return false;
  }

  Future<PlaylistModel?> getPlaylistDetails(int id) async {
    _actionError = null;
    try {
      final res = await apiClient.get(ApiEndpoints.playlistDetail(id));
      if (res.statusCode == 200 && res.data != null) {
        final detailed = PlaylistModel.fromJson(res.data as Map<String, dynamic>);
        final index = _playlists.indexWhere((p) => p.id == id);
        if (index != -1) {
          _playlists[index] = detailed;
          notifyListeners();
        }
        return detailed;
      }
    } on ApiException catch (e) {
      _actionError = e.message;
    } catch (_) {
      _actionError = 'خطا در دریافت جزئیات پلی‌لیست.';
    }
    return null;
  }

  Future<bool> addTrackToPlaylist({
    required int playlistId,
    required String trackId,
  }) async {
    _actionError = null;
    try {
      final res = await apiClient.post(
        ApiEndpoints.playlistTracks(playlistId),
        data: {'track_id': trackId},
      );
      if (res.statusCode == 201) {
        await getPlaylistDetails(playlistId);
        return true;
      }
    } on ApiException catch (e) {
      _actionError = e.message;
    } catch (_) {
      _actionError = 'خطا در افزودن آهنگ به پلی‌لیست.';
    }
    return false;
  }

  Future<bool> removeTrackFromPlaylist({
    required int playlistId,
    required String trackId,
  }) async {
    _actionError = null;
    try {
      final res = await apiClient.delete(
        ApiEndpoints.playlistTrackItem(playlistId, trackId),
      );
      if (res.statusCode == 204 || res.statusCode == 200) {
        await getPlaylistDetails(playlistId);
        return true;
      }
    } on ApiException catch (e) {
      _actionError = e.message;
    } catch (_) {
      _actionError = 'خطا در حذف آهنگ از پلی‌لیست.';
    }
    return false;
  }

  @override
  void dispose() {
    _searchCancelToken?.cancel();
    super.dispose();
  }
}
