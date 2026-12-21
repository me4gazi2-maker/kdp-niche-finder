import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/kdp_models.dart';

class StorageService {
  static const _savedKey = 'kdp_saved_niches_v1';
  static const _useBackendKey = 'kdp_use_backend';
  static const _backendUrlKey = 'kdp_backend_url';
  static const _marketplaceKey = 'kdp_marketplace';
  static const _googleKey = 'kdp_google_books_key';
  static const _rapidKey = 'kdp_rapidapi_key';
  static const _rapidHost = 'kdp_rapidapi_host';
  static const _keepaKey = 'kdp_keepa_key';

  Future<AppSettings> loadSettings() async {
    final prefs = await SharedPreferences.getInstance();
    return AppSettings(
      useBackend: prefs.getBool(_useBackendKey) ?? false,
      backendUrl: prefs.getString(_backendUrlKey) ?? 'http://10.0.2.2:8000',
      defaultMarketplace: prefs.getString(_marketplaceKey) ?? 'us',
      googleBooksKey: prefs.getString(_googleKey) ?? '',
      rapidApiKey: prefs.getString(_rapidKey) ?? '',
      rapidApiHost:
          prefs.getString(_rapidHost) ?? 'real-time-amazon-data.p.rapidapi.com',
      keepaKey: prefs.getString(_keepaKey) ?? '',
    );
  }

  Future<void> saveSettings(AppSettings s) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_useBackendKey, s.useBackend);
    await prefs.setString(_backendUrlKey, s.backendUrl.trim());
    await prefs.setString(_marketplaceKey, s.defaultMarketplace);
    await prefs.setString(_googleKey, s.googleBooksKey.trim());
    await prefs.setString(_rapidKey, s.rapidApiKey.trim());
    await prefs.setString(_rapidHost, s.rapidApiHost.trim());
    await prefs.setString(_keepaKey, s.keepaKey.trim());
  }

  Future<List<SavedNiche>> loadSavedNiches() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_savedKey);
    if (raw == null || raw.isEmpty) return [];
    final list = jsonDecode(raw) as List<dynamic>;
    return list
        .map((e) => SavedNiche.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<void> saveNiches(List<SavedNiche> items) async {
    final prefs = await SharedPreferences.getInstance();
    final encoded = jsonEncode(items.map((e) => e.toJson()).toList());
    await prefs.setString(_savedKey, encoded);
  }
}
