import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Hardware-backed encrypted [LocalStorage] for Supabase Auth sessions on Android.
///
/// Uses Android KeyStore (AES-256-GCM) via [MethodChannel] and automatically
/// migrates any legacy plaintext session from [SharedPreferences] before deleting it.
class SecureSupabaseStorage extends LocalStorage {
  SecureSupabaseStorage({
    required this.persistSessionKey,
    MethodChannel? channel,
  }) : _channel = channel ??
            const MethodChannel('com.kitecatat.kitecatat_mobile/secure_storage');

  final String persistSessionKey;
  final MethodChannel _channel;
  SharedPreferences? _fallbackPrefs;

  bool get _useAndroidKeystore => !kIsWeb && Platform.isAndroid;

  @override
  Future<void> initialize() async {
    if (!_useAndroidKeystore) {
      _fallbackPrefs = await SharedPreferences.getInstance();
      return;
    }

    // One-time migration from legacy plaintext SharedPreferences storage.
    try {
      final prefs = await SharedPreferences.getInstance();
      final legacyKeys = <String>{
        persistSessionKey,
        supabasePersistSessionKey,
      };
      for (final legacyKey in legacyKeys) {
        final legacyValue = prefs.getString(legacyKey);
        if (legacyValue != null && legacyValue.isNotEmpty) {
          final alreadyMigrated = await hasAccessToken();
          if (!alreadyMigrated) {
            await persistSession(legacyValue);
          }
          await prefs.remove(legacyKey);
        }
      }
    } catch (_) {
      // Non-fatal: continue with fresh secure storage.
    }
  }

  @override
  Future<bool> hasAccessToken() async {
    if (!_useAndroidKeystore) {
      return _fallbackPrefs?.containsKey(persistSessionKey) ?? false;
    }
    try {
      final exists = await _channel.invokeMethod<bool>(
        'containsKey',
        {'key': persistSessionKey},
      );
      return exists ?? false;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<String?> accessToken() async {
    if (!_useAndroidKeystore) {
      return _fallbackPrefs?.getString(persistSessionKey);
    }
    try {
      return await _channel.invokeMethod<String>(
        'read',
        {'key': persistSessionKey},
      );
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> persistSession(String persistSessionString) async {
    if (!_useAndroidKeystore) {
      await _fallbackPrefs?.setString(persistSessionKey, persistSessionString);
      return;
    }
    await _channel.invokeMethod<void>(
      'write',
      {'key': persistSessionKey, 'value': persistSessionString},
    );
  }

  @override
  Future<void> removePersistedSession() async {
    if (!_useAndroidKeystore) {
      await _fallbackPrefs?.remove(persistSessionKey);
      return;
    }
    await _channel.invokeMethod<void>(
      'delete',
      {'key': persistSessionKey},
    );
  }
}

/// Removes stale exported CSV files and old downloaded APK files from app cache.
Future<void> cleanupTemporarySensitiveFiles() async {
  if (kIsWeb) return;
  try {
    final tempDir = await getTemporaryDirectory();
    if (await tempDir.exists()) {
      await for (final entity in tempDir.list()) {
        if (entity is File) {
          final name = entity.uri.pathSegments.isNotEmpty
              ? entity.uri.pathSegments.last
              : '';
          if (name.startsWith('transaksi-') && name.endsWith('.csv')) {
            try {
              await entity.delete();
            } catch (_) {}
          }
        }
      }
    }

    final updatesDir = Directory('${tempDir.path}/updates');
    if (await updatesDir.exists()) {
      await for (final entity in updatesDir.list()) {
        if (entity is File && entity.path.toLowerCase().endsWith('.apk')) {
          try {
            await entity.delete();
          } catch (_) {}
        }
      }
    }
  } catch (_) {
    // Non-fatal cleanup.
  }
}
