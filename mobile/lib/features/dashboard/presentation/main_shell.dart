import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers/app_providers.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/update/app_update_dialog.dart';
import '../../auth/presentation/auth_providers.dart';
import '../../auth/presentation/update_password_sheet.dart';
import '../../auth/presentation/widgets/brand_logo.dart';
import '../../expenses/presentation/add_expense_screen.dart';
import '../../income/presentation/income_screen.dart';
import '../../summary/presentation/summary_screen.dart';
import 'dashboard_screen.dart';

class MainShell extends ConsumerStatefulWidget {
  const MainShell({super.key});

  @override
  ConsumerState<MainShell> createState() => _MainShellState();
}

class _MainShellState extends ConsumerState<MainShell> {
  int _currentIndex = 0;
  final Set<int> _loadedTabs = {0};
  bool _hasCheckedAutoUpdate = false;
  bool _isCheckingUpdate = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _checkForUpdates(silent: true);
    });
  }

  void _selectTab(int index) {
    setState(() {
      _currentIndex = index;
      _loadedTabs.add(index);
    });
  }

  Future<void> _checkForUpdates({required bool silent}) async {
    if (kIsWeb || !Platform.isAndroid || _isCheckingUpdate) return;
    if (silent && _hasCheckedAutoUpdate) return;
    if (silent) {
      _hasCheckedAutoUpdate = true;
    }

    _isCheckingUpdate = true;
    try {
      final updateService = ref.read(appUpdateServiceProvider);
      final result = await updateService.checkForUpdate();
      if (!mounted) return;

      if (result.hasUpdate && result.release != null) {
        await showAppUpdateDialog(
          context,
          updateService: updateService,
          release: result.release!,
          currentVersion: result.currentVersion,
        );
      } else if (!silent) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Aplikasi sudah versi terbaru (v${result.currentVersion}).',
            ),
          ),
        );
      }
    } catch (e) {
      if (!silent && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Gagal mengecek pembaruan: $e'),
            backgroundColor: context.ledger.expense,
          ),
        );
      }
    } finally {
      _isCheckingUpdate = false;
    }
  }

  static const _tabTitles = [
    'Beranda',
    'Tambah',
    'Pemasukan',
    'Ringkasan',
  ];

  Future<void> _confirmLogout() async {
    final p = context.ledger;
    final shouldLogout = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Keluar dari Akun'),
          content: const Text('Apakah Anda yakin ingin keluar?'),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Batal'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: p.expense,
                minimumSize: const Size(100, 42),
              ),
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text('Ya, Keluar'),
            ),
          ],
        );
      },
    );

    if (shouldLogout == true) {
      await ref.read(authRepositoryProvider).signOut();
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.ledger;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final screens = <Widget>[
      DashboardScreen(
        onNavigateTab: _selectTab,
      ),
      _loadedTabs.contains(1)
          ? AddExpenseScreen(
              onSuccessNavigateHome: () => _selectTab(0),
            )
          : const SizedBox.shrink(),
      _loadedTabs.contains(2)
          ? const IncomeScreen()
          : const SizedBox.shrink(),
      _loadedTabs.contains(3)
          ? SummaryScreen(
              onNavigateHome: () => _selectTab(0),
            )
          : const SizedBox.shrink(),
    ];

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 16,
        title: Row(
          children: [
            const BrandTitle(fontSize: 20),
            Container(
              width: 1,
              height: 18,
              margin: const EdgeInsets.symmetric(horizontal: 10),
              color: p.border,
            ),
            Flexible(
              child: Text(
                _tabTitles[_currentIndex],
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: p.textMuted,
                ),
              ),
            ),
          ],
        ),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Container(height: 1, color: p.border),
        ),
        actions: [
          IconButton(
            onPressed: () => ref
                .read(themeModeProvider.notifier)
                .toggleForBrightness(Theme.of(context).brightness),
            tooltip: isDark ? 'Mode Terang' : 'Mode Gelap',
            icon: Icon(
              isDark ? Icons.light_mode_outlined : Icons.dark_mode_outlined,
              color: p.textMuted,
              size: 21,
            ),
          ),
          PopupMenuButton<String>(
            tooltip: 'Menu Akun',
            color: p.surface,
            icon: Icon(Icons.more_vert_rounded, color: p.textMuted),
            onSelected: (value) {
              if (value == 'update') {
                _checkForUpdates(silent: false);
              } else if (value == 'password') {
                showUpdatePasswordSheet(context);
              } else if (value == 'logout') {
                _confirmLogout();
              }
            },
            itemBuilder: (menuContext) => [
              PopupMenuItem<String>(
                value: 'update',
                child: Row(
                  children: [
                    Icon(Icons.system_update_rounded, size: 18, color: p.text),
                    const SizedBox(width: 10),
                    const Text('Cek Pembaruan'),
                  ],
                ),
              ),
              PopupMenuItem<String>(
                value: 'password',
                child: Row(
                  children: [
                    Icon(Icons.lock_reset_rounded, size: 18, color: p.text),
                    const SizedBox(width: 10),
                    const Text('Ganti Kata Sandi'),
                  ],
                ),
              ),
              PopupMenuItem<String>(
                value: 'logout',
                child: Row(
                  children: [
                    Icon(
                      Icons.logout_rounded,
                      size: 18,
                      color: p.expenseStrong,
                    ),
                    const SizedBox(width: 10),
                    Text(
                      'Keluar',
                      style: TextStyle(color: p.expenseStrong),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
      body: IndexedStack(index: _currentIndex, children: screens),
      bottomNavigationBar: _CalmBottomNav(
        currentIndex: _currentIndex,
        onTap: _selectTab,
      ),
    );
  }
}

class _CalmBottomNav extends StatelessWidget {
  const _CalmBottomNav({
    required this.currentIndex,
    required this.onTap,
  });

  final int currentIndex;
  final ValueChanged<int> onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.ledger;
    const items = [
      (icon: Icons.home_outlined, activeIcon: Icons.home_rounded, label: 'Beranda'),
      (
        icon: Icons.add_circle_outline_rounded,
        activeIcon: Icons.add_circle_rounded,
        label: 'Tambah',
      ),
      (
        icon: Icons.account_balance_wallet_outlined,
        activeIcon: Icons.account_balance_wallet_rounded,
        label: 'Income',
      ),
      (
        icon: Icons.bar_chart_outlined,
        activeIcon: Icons.bar_chart_rounded,
        label: 'Ringkasan',
      ),
    ];

    return Container(
      decoration: BoxDecoration(
        color: p.surfaceRaised,
        border: Border(top: BorderSide(color: p.border)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 12,
            offset: const Offset(0, -2),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
          child: Row(
            children: List.generate(items.length, (index) {
              final item = items[index];
              final isActive = index == currentIndex;
              return Expanded(
                child: InkWell(
                  onTap: () => onTap(index),
                  borderRadius: BorderRadius.circular(12),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        AnimatedContainer(
                          duration: const Duration(milliseconds: 180),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: isActive ? p.primarySoft : Colors.transparent,
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Icon(
                            isActive ? item.activeIcon : item.icon,
                            size: 21,
                            color: isActive ? p.primaryStrong : p.textMuted,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          item.label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight:
                                isActive ? FontWeight.w700 : FontWeight.w500,
                            color: isActive ? p.primaryStrong : p.textMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            }),
          ),
        ),
      ),
    );
  }
}
