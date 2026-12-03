import 'package:flutter_dotenv/flutter_dotenv.dart';

/// Application runtime configuration loaded from `--dart-define` or `.env`.
class AppConfig {
  const AppConfig({
    required this.supabaseUrl,
    required this.supabaseAnonKey,
    required this.apiBaseUrl,
    this.githubRepo = defaultGithubRepo,
  });

  static const String defaultGithubRepo = 'stevenzektyramadhan/expense-tracker';

  final String supabaseUrl;
  final String supabaseAnonKey;
  final String apiBaseUrl;
  final String githubRepo;

  static const _envSupabaseUrl = String.fromEnvironment('SUPABASE_URL');
  static const _envSupabaseAnonKey = String.fromEnvironment('SUPABASE_ANON_KEY');
  static const _envApiBaseUrl = String.fromEnvironment('API_BASE_URL');
  static const _envGithubRepo = String.fromEnvironment('GITHUB_REPO');

  static AppConfig load() {
    final supabaseUrl = _resolveValue(_envSupabaseUrl, 'SUPABASE_URL');
    final supabaseAnonKey = _resolveValue(
      _envSupabaseAnonKey,
      'SUPABASE_ANON_KEY',
    );
    final rawBaseUrl = _resolveValue(
      _envApiBaseUrl,
      'API_BASE_URL',
      fallback: 'http://10.0.2.2:3000',
    );
    final githubRepo = _resolveValue(
      _envGithubRepo,
      'GITHUB_REPO',
      fallback: defaultGithubRepo,
    );

    if (supabaseUrl.isEmpty || supabaseAnonKey.isEmpty) {
      throw StateError(
        'SUPABASE_URL dan SUPABASE_ANON_KEY harus diisi di mobile/.env atau via --dart-define.',
      );
    }

    final normalizedBaseUrl = rawBaseUrl.endsWith('/')
        ? rawBaseUrl.substring(0, rawBaseUrl.length - 1)
        : rawBaseUrl;

    return AppConfig(
      supabaseUrl: supabaseUrl,
      supabaseAnonKey: supabaseAnonKey,
      apiBaseUrl: normalizedBaseUrl,
      githubRepo: githubRepo,
    );
  }

  static String _resolveValue(
    String dartDefineValue,
    String envKey, {
    String fallback = '',
  }) {
    if (dartDefineValue.isNotEmpty) return dartDefineValue;
    final dotenvValue = dotenv.maybeGet(envKey)?.trim();
    if (dotenvValue != null && dotenvValue.isNotEmpty) return dotenvValue;
    return fallback;
  }
}
