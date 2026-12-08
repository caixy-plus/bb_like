import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/bili_models.dart';
import 'bili_api.dart';

/// Global state holder for authentication, preferences, favorites, history, and API access.
class AppController extends ChangeNotifier {
  AppController({BiliApi? api}) : api = api ?? BiliApi();

  final BiliApi api;

  static const String _kThemeModeKey = 'bilipure_theme_mode';
  static const String _kCookieKey = 'bilipure_auth_cookie';
  static const String _kFavoritesKey = 'bilipure_favorites';
  static const String _kHistoryKey = 'bilipure_history';
  static const String _kSearchHistoryKey = 'bilipure_search_history';
  static const String _kDanmakuEnabledKey = 'bilipure_danmaku_enabled';
  static const String _kDanmakuOpacityKey = 'bilipure_danmaku_opacity';
  static const String _kDanmakuFontSizeKey = 'bilipure_danmaku_fontsize';

  SharedPreferences? _prefs;

  ThemeMode _themeMode = ThemeMode.light;
  ThemeMode get themeMode => _themeMode;

  UserInfo? _currentUser;
  UserInfo? get currentUser => _currentUser;

  List<VideoItem> _favorites = const [];
  List<VideoItem> get favorites => List.unmodifiable(_favorites);

  List<VideoItem> _history = const [];
  List<VideoItem> get history => List.unmodifiable(_history);

  List<String> _searchHistory = const [];
  List<String> get searchHistory => List.unmodifiable(_searchHistory);

  bool _danmakuEnabled = true;
  bool get danmakuEnabled => _danmakuEnabled;

  double _danmakuOpacity = 0.88;
  double get danmakuOpacity => _danmakuOpacity;

  double _danmakuFontSize = 15.0;
  double get danmakuFontSize => _danmakuFontSize;

  /// Loads persisted settings, initializes Bilibili session, and refreshes user info.
  Future<void> init({bool fetchRemote = true}) async {
    _prefs = await SharedPreferences.getInstance();

    final themeIdx = _prefs!.getInt(_kThemeModeKey);
    if (themeIdx != null && themeIdx >= 0 && themeIdx < ThemeMode.values.length) {
      _themeMode = ThemeMode.values[themeIdx];
    }

    _danmakuEnabled = _prefs!.getBool(_kDanmakuEnabledKey) ?? true;
    _danmakuOpacity = _prefs!.getDouble(_kDanmakuOpacityKey) ?? 0.88;
    _danmakuFontSize = _prefs!.getDouble(_kDanmakuFontSizeKey) ?? 15.0;

    _favorites = _loadVideoList(_kFavoritesKey);
    _history = _loadVideoList(_kHistoryKey);
    _searchHistory = _prefs!.getStringList(_kSearchHistoryKey) ?? const [];

    final savedCookie = _prefs!.getString(_kCookieKey) ?? '';
    if (savedCookie.isNotEmpty) {
      api.setAuthCookies(savedCookie);
    }

    notifyListeners();

    if (fetchRemote) {
      try {
        await api.ensureInitialized();
        if (savedCookie.isNotEmpty) {
          _currentUser = await api.fetchCurrentUser();
          notifyListeners();
        }
      } catch (_) {
        // Offline or transient network error on startup should not block app launch.
      }
    }
  }

  List<VideoItem> _loadVideoList(String key) {
    final raw = _prefs?.getString(key);
    if (raw == null || raw.isEmpty) return const [];
    try {
      final list = jsonDecode(raw) as List<dynamic>;
      return list
          .whereType<Map<String, dynamic>>()
          .map(VideoItem.fromJson)
          .toList();
    } catch (_) {
      return const [];
    }
  }

  Future<void> _saveVideoList(String key, List<VideoItem> items) async {
    final encoded = jsonEncode(items.map((e) => e.toJson()).toList());
    await _prefs?.setString(key, encoded);
  }

  void setThemeMode(ThemeMode mode) {
    if (_themeMode == mode) return;
    _themeMode = mode;
    _prefs?.setInt(_kThemeModeKey, mode.index);
    notifyListeners();
  }

  void toggleLightDark() {
    setThemeMode(
      _themeMode == ThemeMode.dark ? ThemeMode.light : ThemeMode.dark,
    );
  }

  void setDanmakuEnabled(bool enabled) {
    if (_danmakuEnabled == enabled) return;
    _danmakuEnabled = enabled;
    _prefs?.setBool(_kDanmakuEnabledKey, enabled);
    notifyListeners();
  }

  void setDanmakuOpacity(double opacity) {
    _danmakuOpacity = opacity.clamp(0.2, 1.0);
    _prefs?.setDouble(_kDanmakuOpacityKey, _danmakuOpacity);
    notifyListeners();
  }

  void setDanmakuFontSize(double fontSize) {
    _danmakuFontSize = fontSize.clamp(12.0, 22.0);
    _prefs?.setDouble(_kDanmakuFontSizeKey, _danmakuFontSize);
    notifyListeners();
  }

  bool isFavorite(String bvid) {
    return _favorites.any((v) => v.bvid == bvid);
  }

  Future<bool> toggleFavorite(VideoItem item) async {
    final list = List<VideoItem>.from(_favorites);
    final idx = list.indexWhere((v) => v.bvid == item.bvid);
    bool added;
    if (idx >= 0) {
      list.removeAt(idx);
      added = false;
    } else {
      list.insert(0, item);
      added = true;
    }
    _favorites = list;
    notifyListeners();
    await _saveVideoList(_kFavoritesKey, _favorites);
    return added;
  }

  Future<void> recordHistory(VideoItem item) async {
    if (item.bvid.isEmpty) return;
    final list = List<VideoItem>.from(_history)
      ..removeWhere((v) => v.bvid == item.bvid)
      ..insert(0, item);
    if (list.length > 100) {
      list.removeRange(100, list.length);
    }
    _history = list;
    notifyListeners();
    await _saveVideoList(_kHistoryKey, _history);
  }

  Future<void> clearHistory() async {
    _history = const [];
    notifyListeners();
    await _prefs?.remove(_kHistoryKey);
  }

  Future<void> addSearchKeyword(String keyword) async {
    final trimmed = keyword.trim();
    if (trimmed.isEmpty) return;
    final list = List<String>.from(_searchHistory)
      ..remove(trimmed)
      ..insert(0, trimmed);
    if (list.length > 15) {
      list.removeRange(15, list.length);
    }
    _searchHistory = list;
    notifyListeners();
    await _prefs?.setStringList(_kSearchHistoryKey, _searchHistory);
  }

  Future<void> removeSearchKeyword(String keyword) async {
    final list = List<String>.from(_searchHistory)..remove(keyword);
    _searchHistory = list;
    notifyListeners();
    await _prefs?.setStringList(_kSearchHistoryKey, _searchHistory);
  }

  Future<void> clearSearchHistory() async {
    _searchHistory = const [];
    notifyListeners();
    await _prefs?.remove(_kSearchHistoryKey);
  }

  /// Persists cookies obtained from QR login and refreshes [currentUser].
  Future<void> loginWithCookies(String cookieHeader) async {
    api.setAuthCookies(cookieHeader);
    await _prefs?.setString(_kCookieKey, api.rawAuthCookieHeader);
    try {
      _currentUser = await api.fetchCurrentUser();
    } catch (_) {
      _currentUser = null;
    }
    notifyListeners();
  }

  Future<void> logout() async {
    api.clearAuthCookies();
    _currentUser = null;
    await _prefs?.remove(_kCookieKey);
    notifyListeners();
  }
}

/// InheritedNotifier scope providing [AppController] to the widget tree.
class AppScope extends InheritedNotifier<AppController> {
  const AppScope({
    super.key,
    required AppController controller,
    required super.child,
  }) : super(notifier: controller);

  static AppController of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<AppScope>();
    assert(scope != null, 'No AppScope found in widget tree');
    return scope!.notifier!;
  }
}
