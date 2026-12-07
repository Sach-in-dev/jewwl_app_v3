import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

/// Connects the app (Android APK, iOS, or Web) to the Varso PC sync server
/// running via ngrok or localhost. Falls back gracefully to offline storage.
class SyncClient extends ChangeNotifier {
  SyncClient._({http.Client? httpClient})
      : _http = httpClient ?? http.Client();

  static final SyncClient instance = SyncClient._();

  static const String _storageKey = 'jewwl_sync_server_url';
  static const String defaultSyncUrl =
      String.fromEnvironment('SYNC_URL', defaultValue: '');

  http.Client _http;
  String? _savedUrl;
  bool _isConnected = false;
  String? _lastError;
  DateTime? _lastSyncedAt;
  Future<void>? _loading;

  /// Replaces the HTTP client (for unit testing).
  @visibleForTesting
  void setHttpClientForTest(http.Client client) {
    _http = client;
  }

  /// Resets in-memory state (for unit testing).
  @visibleForTesting
  void resetForTest() {
    _savedUrl = null;
    _isConnected = false;
    _lastError = null;
    _lastSyncedAt = null;
    _loading = null;
  }

  static String normalizeUrl(String raw) {
    var trimmed = raw.trim();
    if (trimmed.isEmpty) return '';
    while (trimmed.endsWith('/')) {
      trimmed = trimmed.substring(0, trimmed.length - 1);
    }
    if (!trimmed.startsWith('http://') && !trimmed.startsWith('https://')) {
      final isLocal = trimmed.startsWith('localhost') ||
          trimmed.startsWith('127.') ||
          trimmed.startsWith('10.') ||
          trimmed.startsWith('192.168.') ||
          RegExp(r'^172\.(1[6-9]|2\d|3[01])\.').hasMatch(trimmed);
      trimmed = '${isLocal ? 'http' : 'https'}://$trimmed';
    }
    return trimmed;
  }

  String get serverUrl {
    if (_savedUrl != null && _savedUrl!.isNotEmpty) return _savedUrl!;
    if (defaultSyncUrl.isNotEmpty) return normalizeUrl(defaultSyncUrl);
    if (kIsWeb &&
        Uri.base.hasAuthority &&
        (Uri.base.scheme == 'http' || Uri.base.scheme == 'https')) {
      return Uri.base.origin;
    }
    return '';
  }

  bool get isConfigured => serverUrl.isNotEmpty;
  bool get isConnected => _isConnected;
  String? get lastError => _lastError;
  DateTime? get lastSyncedAt => _lastSyncedAt;

  Future<void> load() => _loading ??= _load();

  Future<void> _load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = prefs.getString(_storageKey);
      if (saved != null && saved.trim().isNotEmpty) {
        _savedUrl = normalizeUrl(saved);
      }
      notifyListeners();
    } catch (e) {
      debugPrint('SyncClient load error: $e');
    }
  }

  Map<String, String> get _headers => const {
        'Content-Type': 'application/json',
        'Accept': 'application/json',
        'ngrok-skip-browser-warning': 'true',
      };

  Future<Map<String, dynamic>?> checkHealth([String? overrideUrl]) async {
    await load();
    final base = overrideUrl != null ? normalizeUrl(overrideUrl) : serverUrl;
    if (base.isEmpty) return null;
    try {
      final response = await _http
          .get(Uri.parse('$base/api/health'), headers: _headers)
          .timeout(const Duration(seconds: 8));
      if (response.statusCode >= 200 && response.statusCode < 300) {
        final decoded = jsonDecode(response.body);
        if (decoded is Map<String, dynamic> &&
            decoded['ok'] == true &&
            decoded['app'] == 'varso') {
          _markOnline();
          return decoded;
        }
      }
      _markOffline('Server responded with ${response.statusCode}');
    } catch (e) {
      _markOffline('Could not reach server: $e');
    }
    return null;
  }

  /// Validates [rawUrl] against `/api/health`, saves it if reachable, and returns
  /// the health payload on success or null on failure (check [lastError]).
  Future<Map<String, dynamic>?> connectAndSave(String rawUrl) async {
    await load();
    final normalized = normalizeUrl(rawUrl);
    if (normalized.isEmpty) {
      await clearServerUrl();
      return null;
    }
    final health = await checkHealth(normalized);
    if (health == null) return null;

    _savedUrl = normalized;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_storageKey, normalized);
    } catch (e) {
      debugPrint('SyncClient save error: $e');
    }
    notifyListeners();
    return health;
  }

  Future<void> clearServerUrl() async {
    _savedUrl = null;
    _isConnected = false;
    _lastError = null;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_storageKey);
    } catch (e) {
      debugPrint('SyncClient clear error: $e');
    }
    notifyListeners();
  }

  Future<Map<String, dynamic>?> getJson(String path) async {
    await load();
    final base = serverUrl;
    if (base.isEmpty) return null;
    try {
      final response = await _http
          .get(Uri.parse('$base$path'), headers: _headers)
          .timeout(const Duration(seconds: 12));
      if (response.statusCode >= 200 && response.statusCode < 300) {
        final decoded = jsonDecode(response.body);
        if (decoded is Map<String, dynamic>) {
          _markOnline();
          return decoded;
        }
      }
      _markOffline('HTTP ${response.statusCode}');
    } catch (e) {
      _markOffline('$e');
    }
    return null;
  }

  Future<Map<String, dynamic>?> sendJson(
    String method,
    String path,
    Map<String, dynamic> body, {
    Duration timeout = const Duration(seconds: 15),
  }) async {
    await load();
    final base = serverUrl;
    if (base.isEmpty) return null;
    try {
      final uri = Uri.parse('$base$path');
      final encoded = jsonEncode(body);
      final http.Response response;
      switch (method) {
        case 'PUT':
          response =
              await _http.put(uri, headers: _headers, body: encoded).timeout(timeout);
          break;
        case 'PATCH':
          response =
              await _http.patch(uri, headers: _headers, body: encoded).timeout(timeout);
          break;
        case 'POST':
        default:
          response =
              await _http.post(uri, headers: _headers, body: encoded).timeout(timeout);
      }
      if (response.statusCode >= 200 && response.statusCode < 300) {
        final decoded = jsonDecode(response.body);
        if (decoded is Map<String, dynamic>) {
          _markOnline();
          return decoded;
        }
      }
      _markOffline('HTTP ${response.statusCode}');
    } catch (e) {
      _markOffline('$e');
    }
    return null;
  }

  void _markOnline() {
    final changed = !_isConnected || _lastError != null;
    _isConnected = true;
    _lastError = null;
    _lastSyncedAt = DateTime.now();
    if (changed) notifyListeners();
  }

  void _markOffline(String reason) {
    final changed = _isConnected || _lastError != reason;
    _isConnected = false;
    _lastError = reason;
    if (changed) notifyListeners();
  }
}
