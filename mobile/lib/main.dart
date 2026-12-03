import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'app.dart';
import 'core/config/app_config.dart';
import 'core/storage/secure_supabase_storage.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting('id_ID');

  try {
    await dotenv.load(fileName: '.env');
  } catch (_) {
    // Allows running with --dart-define values when .env is omitted.
  }

  final config = AppConfig.load();
  final projectRef = Uri.tryParse(config.supabaseUrl)?.host.split('.').first;
  final persistKey = (projectRef != null && projectRef.isNotEmpty)
      ? 'sb-$projectRef-auth-token'
      : supabasePersistSessionKey;

  await Supabase.initialize(
    url: config.supabaseUrl,
    publishableKey: config.supabaseAnonKey,
    authOptions: FlutterAuthClientOptions(
      localStorage: SecureSupabaseStorage(persistSessionKey: persistKey),
    ),
  );

  unawaited(cleanupTemporarySensitiveFiles());

  runApp(const ProviderScope(child: KiteCatatApp()));
}
