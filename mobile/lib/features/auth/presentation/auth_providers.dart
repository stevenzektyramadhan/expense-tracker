import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/providers/app_providers.dart';
import '../data/auth_repository.dart';

final authRepositoryProvider = Provider<AuthRepository>((ref) {
  return AuthRepository(ref.watch(supabaseClientProvider));
});

final authStateProvider = StreamProvider<AuthState>((ref) {
  return ref.watch(authRepositoryProvider).authStateChanges;
});

final currentUserProvider = Provider<User?>((ref) {
  // Watch auth stream so dependent widgets rebuild on sign-in / sign-out / userUpdated.
  final authState = ref.watch(authStateProvider).asData?.value;
  return authState?.session?.user ?? ref.watch(authRepositoryProvider).currentUser;
});

/// Maps Supabase Auth errors into user-friendly Indonesian messages.
String formatAuthError(Object error) {
  if (error is AuthException) {
    final lower = error.message.toLowerCase();
    if (lower.contains('invalid login credentials')) {
      return 'Email atau password salah.';
    }
    if (lower.contains('email not confirmed')) {
      return 'Email belum diverifikasi. Silakan cek kotak masuk Anda.';
    }
    if (lower.contains('user already registered')) {
      return 'Email sudah terdaftar. Silakan login.';
    }
    return error.message;
  }
  return 'Terjadi kesalahan. Silakan coba lagi.';
}
