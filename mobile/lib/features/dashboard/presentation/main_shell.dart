import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers/app_providers.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/update/app_update_dialog.dart';
import '../../auth/presentation/auth_providers.dart';
import '../../auth/presentation/widgets/brand_logo.dart';
import '../../expenses/presentation/record_transaction_screen.dart';
import '../../profile/presentation/profile_screen.dart';
import '../../summary/presentation/summary_screen.dart';
import '../../transactions/presentation/transactions_screen.dart';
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
        AppTheme.showInfoSnackBar(
          context,
          'Aplikasi sudah versi terbaru (v${result.currentVersion}).',
        );
      }
    } catch (e) {
      if (!silent && mounted) {
        AppTheme.showErrorSnackBar(context, 'Gagal mengecek pembaruan: $e');
      }
    } finally {
      _isCheckingUpdate = false;
    }
  }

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
                foregroundColor: p.onExpense,
                minimumSize: const Size(100, 44),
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
      DashboardScreen(onNavigateTab: _selectTab),
      _loadedTabs.contains(1)
          ? TransactionsScreen(onNavigateTab: _selectTab)
          : const SizedBox.shrink(),
      _loadedTabs.contains(2)
          ? RecordTransactionScreen(
              onSuccessNavigateHome: () => _selectTab(0),
            )
          : const SizedBox.shrink(),
      _loadedTabs.contains(3)
          ? SummaryScreen(onNavigateHome: () => _selectTab(0))
          : const SizedBox.shrink(),
      _loadedTabs.contains(4)
          ? ProfileScreen(
              onCheckUpdates: () => _checkForUpdates(silent: false),
              onLogout: _confirmLogout,
            )
          : const SizedBox.shrink(),
    ];

    return Scaffold(
      appBar: AppBar(
        backgroundColor: p.canvas,
        titleSpacing: 16,
        toolbarHeight: 54,
        title: const Row(
          children: [
            BrandBadge(size: 30),
            SizedBox(width: 8),
            BrandTitle(fontSize: 19),
          ],
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: LedgerSpacing.sm),
            child: Semantics(
              button: true,
              label: isDark ? 'Ganti ke mode terang' : 'Ganti ke mode gelap',
              child: Tooltip(
                message: isDark ? 'Mode Terang' : 'Mode Gelap',
                child: InkWell(
                  onTap: () => ref
                      .read(themeModeProvider.notifier)
                      .toggleForBrightness(Theme.of(context).brightness),
                  borderRadius: BorderRadius.circular(LedgerRadius.pill),
                  child: SizedBox(
                    width: 44,
                    height: 44,
                    child: Center(
                      child: Container(
                        width: 38,
                        height: 38,
                        decoration: BoxDecoration(
                          color: p.surface,
                          shape: BoxShape.circle,
                          border: Border.all(color: p.border),
                        ),
                        child: Icon(
                          isDark
                              ? Icons.light_mode_outlined
                              : Icons.dark_mode_outlined,
                          color: p.text,
                          size: 19,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
      body: IndexedStack(index: _currentIndex, children: screens),
      bottomNavigationBar: _EditorialBottomNav(
        currentIndex: _currentIndex,
        onTap: _selectTab,
      ),
    );
  }
}

class _EditorialBottomNav extends StatelessWidget {
  const _EditorialBottomNav({
    required this.currentIndex,
    required this.onTap,
  });

  final int currentIndex;
  final ValueChanged<int> onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.ledger;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Container(
      decoration: BoxDecoration(
        color: p.surfaceRaised,
        border: Border(top: BorderSide(color: p.border)),
        boxShadow: isDark
            ? null
            : [
                BoxShadow(
                  color: p.shadow,
                  blurRadius: 12,
                  offset: const Offset(0, -3),
                ),
              ],
      ),
      child: SafeArea(
        top: false,
        child: Material(
          type: MaterialType.transparency,
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: LedgerSpacing.xs,
              vertical: 6,
            ),
            child: Row(
              children: [
                _NavTabSlot(
                  icon: Icons.home_outlined,
                  activeIcon: Icons.home_rounded,
                  label: 'Beranda',
                  isActive: currentIndex == 0,
                  onTap: () => onTap(0),
                ),
                _NavTabSlot(
                  icon: Icons.receipt_long_outlined,
                  activeIcon: Icons.receipt_long_rounded,
                  label: 'Transaksi',
                  isActive: currentIndex == 1,
                  onTap: () => onTap(1),
                ),
                Expanded(
                  child: Center(
                    heightFactor: 1,
                    child: Semantics(
                      button: true,
                      label: 'Catat Transaksi',
                      child: InkWell(
                        onTap: () => onTap(2),
                        borderRadius: BorderRadius.circular(LedgerRadius.pill),
                        child: AnimatedContainer(
                          duration: LedgerMotion.duration(context, 180),
                          width: 48,
                          height: 48,
                          decoration: BoxDecoration(
                            color: p.brandWarm,
                            shape: BoxShape.circle,
                            border: currentIndex == 2
                                ? Border.all(color: p.primary, width: 2.5)
                                : null,
                            boxShadow: isDark
                                ? null
                                : [
                                    BoxShadow(
                                      color: p.shadow,
                                      blurRadius: 8,
                                      offset: const Offset(0, 3),
                                    ),
                                  ],
                          ),
                          child: Icon(
                            Icons.add_rounded,
                            color: p.onBrandWarm,
                            size: 26,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              _NavTabSlot(
                icon: Icons.bar_chart_outlined,
                activeIcon: Icons.bar_chart_rounded,
                label: 'Ringkasan',
                isActive: currentIndex == 3,
                onTap: () => onTap(3),
              ),
              _NavTabSlot(
                icon: Icons.person_outline_rounded,
                activeIcon: Icons.person_rounded,
                label: 'Profil',
                isActive: currentIndex == 4,
                onTap: () => onTap(4),
              ),
            ],
          ),
        ),
        ),
      ),
    );
  }
}

class _NavTabSlot extends StatelessWidget {
  const _NavTabSlot({
    required this.icon,
    required this.activeIcon,
    required this.label,
    required this.isActive,
    required this.onTap,
  });

  final IconData icon;
  final IconData activeIcon;
  final String label;
  final bool isActive;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.ledger;
    return Expanded(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(LedgerRadius.control),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: LedgerSpacing.xs),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              AnimatedContainer(
                duration: LedgerMotion.duration(context, 180),
                padding: const EdgeInsets.symmetric(
                  horizontal: LedgerSpacing.md,
                  vertical: LedgerSpacing.xs,
                ),
                decoration: BoxDecoration(
                  color: isActive ? p.primarySoft : Colors.transparent,
                  borderRadius: BorderRadius.circular(LedgerRadius.pill),
                ),
                child: Icon(
                  isActive ? activeIcon : icon,
                  size: 21,
                  color: isActive ? p.primaryStrong : p.textMuted,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: isActive ? FontWeight.w700 : FontWeight.w500,
                  color: isActive ? p.primaryStrong : p.textMuted,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
