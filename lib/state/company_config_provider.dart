import 'dart:convert';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../core/network/api_client.dart';
import '../core/network/api_endpoints.dart';
import '../models/company_config_model.dart';

const String _kCompanyConfigCacheKey = 'gw_company_config_json';

class CompanyConfigNotifier extends Notifier<CompanyConfigModel> {
  static Future<void> clearPersistedCache() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_kCompanyConfigCacheKey);
    } catch (_) {}
  }

  @override
  CompanyConfigModel build() {
    Future.microtask(_loadCachedConfig);
    return const CompanyConfigModel();
  }

  Future<void> _loadCachedConfig() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_kCompanyConfigCacheKey);
      if (raw != null && raw.isNotEmpty) {
        final decoded = jsonDecode(raw);
        if (decoded is Map<String, dynamic>) {
          state = CompanyConfigModel.fromJson(
            decoded,
            isLoadedFromServer: false,
          );
        }
      }
    } catch (_) {}
  }

  Future<void> _cacheConfig(Map<String, dynamic> json) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_kCompanyConfigCacheKey, jsonEncode(json));
    } catch (_) {}
  }

  /// Fetches live company configuration JSON from the backend API.
  Future<void> fetchConfig() async {
    try {
      final client = ref.read(apiClientProvider);
      final response = await client.get(ApiEndpoints.companySettings);
      if (response is Map<String, dynamic>) {
        state = CompanyConfigModel.fromJson(response, isLoadedFromServer: true);
        await _cacheConfig(response);
      }
    } catch (_) {
      // Backend may not be connected yet; retain cached/schema defaults.
    }
  }

  /// Persists updated company settings JSON to backend (`PUT /erp/company-settings`).
  Future<bool> saveSettings(Map<String, dynamic> payload) async {
    try {
      final client = ref.read(apiClientProvider);
      final response = await client.put(
        ApiEndpoints.companySettings,
        body: payload,
      );
      if (response is Map<String, dynamic>) {
        state = CompanyConfigModel.fromJson(response, isLoadedFromServer: true);
        await _cacheConfig(response);
        return true;
      }
      final merged = {...state.toJson(), ...payload};
      state = CompanyConfigModel.fromJson(merged, isLoadedFromServer: true);
      await _cacheConfig(merged);
      return true;
    } catch (_) {
      return false;
    }
  }
}

final companyConfigProvider =
    NotifierProvider<CompanyConfigNotifier, CompanyConfigModel>(
      CompanyConfigNotifier.new,
    );
