import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../config/app_config.dart';
import '../network/api_client.dart';
import '../update/app_update_service.dart';

final appConfigProvider = Provider<AppConfig>((ref) {
  return AppConfig.load();
});

final supabaseClientProvider = Provider<SupabaseClient>((ref) {
  return Supabase.instance.client;
});

final apiClientProvider = Provider<ApiClient>((ref) {
  final config = ref.watch(appConfigProvider);
  final supabaseClient = ref.watch(supabaseClientProvider);
  return ApiClient(
    baseUrl: config.apiBaseUrl,
    supabaseClient: supabaseClient,
  );
});

final appUpdateServiceProvider = Provider<AppUpdateService>((ref) {
  final config = ref.watch(appConfigProvider);
  return AppUpdateService(githubRepo: config.githubRepo);
});

class ThemeModeNotifier extends Notifier<ThemeMode> {
  static const _prefKey = 'kitecatat_theme_mode';
  bool _disposed = false;

  @override
  ThemeMode build() {
    _disposed = false;
    ref.onDispose(() => _disposed = true);
    _restorePreference();
    return ThemeMode.system;
  }

  Future<void> _restorePreference() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (_disposed) return;
      final saved = prefs.getString(_prefKey);
      if (saved == 'light') {
        state = ThemeMode.light;
      } else if (saved == 'dark') {
        state = ThemeMode.dark;
      }
    } catch (_) {
      // Ignore storage failures in test or restricted environments.
    }
  }

  Future<void> toggleForBrightness(Brightness currentBrightness) async {
    final next =
        currentBrightness == Brightness.dark ? ThemeMode.light : ThemeMode.dark;
    await setThemeMode(next);
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    state = mode;
    try {
      final prefs = await SharedPreferences.getInstance();
      if (mode == ThemeMode.system) {
        await prefs.remove(_prefKey);
      } else {
        await prefs.setString(
          _prefKey,
          mode == ThemeMode.dark ? 'dark' : 'light',
        );
      }
    } catch (_) {
      // Non-fatal.
    }
  }
}

final themeModeProvider = NotifierProvider<ThemeModeNotifier, ThemeMode>(
  ThemeModeNotifier.new,
);
