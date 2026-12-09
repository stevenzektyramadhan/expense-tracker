import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../dashboard/presentation/main_shell.dart';
import 'auth_providers.dart';
import 'login_screen.dart';
import 'update_password_sheet.dart';
import 'widgets/brand_logo.dart';

/// Routes between [LoginScreen] and [MainShell] based on Supabase auth state.
class AuthGate extends ConsumerWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final authAsync = ref.watch(authStateProvider);
    final currentSession = ref.read(authRepositoryProvider).currentSession;

    return authAsync.when(
      loading: () {
        if (currentSession != null) {
          return _AuthenticatedEntry(user: currentSession.user);
        }
        return const _SplashLoadingView();
      },
      error: (_, _) => const LoginScreen(),
      data: (authState) {
        if (authState.event == AuthChangeEvent.passwordRecovery) {
          return const UpdatePasswordScreen();
        }
        final session = authState.session ?? currentSession;
        if (session == null) {
          return const LoginScreen();
        }
        return _AuthenticatedEntry(user: session.user);
      },
    );
  }
}

class _AuthenticatedEntry extends ConsumerStatefulWidget {
  const _AuthenticatedEntry({required this.user});

  final User user;

  @override
  ConsumerState<_AuthenticatedEntry> createState() =>
      _AuthenticatedEntryState();
}

class _AuthenticatedEntryState extends ConsumerState<_AuthenticatedEntry> {
  bool _promptShown = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _checkMissingName());
  }

  @override
  void didUpdateWidget(covariant _AuthenticatedEntry oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.user.id != widget.user.id) {
      _promptShown = false;
      WidgetsBinding.instance.addPostFrameCallback((_) => _checkMissingName());
    }
  }

  Future<void> _checkMissingName() async {
    if (_promptShown || !mounted) return;
    final fullName = widget.user.userMetadata?['full_name'] as String?;
    if (fullName != null && fullName.trim().isNotEmpty) return;

    _promptShown = true;

    final savedName = await showDialog<String>(
      context: context,
      barrierDismissible: false,
      builder: (_) => const _MissingNameDialog(),
    );

    if (savedName == null || !mounted) return;

    try {
      await ref.read(authRepositoryProvider).updateFullName(savedName);
    } catch (_) {
      // Non-fatal; user can still continue using the dashboard.
    }
  }

  @override
  Widget build(BuildContext context) {
    return const MainShell();
  }
}

class _SplashLoadingView extends StatelessWidget {
  const _SplashLoadingView();

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            BrandBadge(size: 80),
            SizedBox(height: 20),
            CircularProgressIndicator(),
          ],
        ),
      ),
    );
  }
}

class _MissingNameDialog extends StatefulWidget {
  const _MissingNameDialog();

  @override
  State<_MissingNameDialog> createState() => _MissingNameDialogState();
}

class _MissingNameDialogState extends State<_MissingNameDialog> {
  final _formKey = GlobalKey<FormState>();
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Satu langkah lagi!'),
      content: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Demi kenyamanan, boleh kami tahu siapa nama panggilan Anda?',
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _controller,
              autofocus: true,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(
                hintText: 'Masukkan nama Anda…',
              ),
              validator: (value) {
                if (value == null || value.trim().isEmpty) {
                  return 'Nama tidak boleh kosong!';
                }
                return null;
              },
            ),
          ],
        ),
      ),
      actions: [
        ElevatedButton(
          onPressed: () {
            if (_formKey.currentState?.validate() ?? false) {
              Navigator.of(context).pop(_controller.text.trim());
            }
          },
          child: const Text('Simpan'),
        ),
      ],
    );
  }
}
