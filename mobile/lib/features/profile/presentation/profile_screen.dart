import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers/app_providers.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../auth/presentation/auth_providers.dart';
import '../../auth/presentation/update_password_sheet.dart';
import '../../dashboard/presentation/dashboard_providers.dart';
import '../../dashboard/presentation/widgets/allowance_modal.dart';
import '../../income/presentation/income_form_sheet.dart';

class ProfileScreen extends ConsumerStatefulWidget {
  const ProfileScreen({
    super.key,
    required this.onCheckUpdates,
    required this.onLogout,
  });

  final VoidCallback onCheckUpdates;
  final VoidCallback onLogout;

  @override
  ConsumerState<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends ConsumerState<ProfileScreen> {
  String _appVersion = '1.0.0';

  @override
  void initState() {
    super.initState();
    _loadInstalledVersion();
  }

  Future<void> _loadInstalledVersion() async {
    try {
      final info =
          await ref.read(appUpdateServiceProvider).getInstalledVersion();
      if (!mounted) return;
      setState(() => _appVersion = info.versionName);
    } catch (_) {
      // Fallback to default version string.
    }
  }

  Future<void> _showEditNameDialog(String currentName) async {
    final saved = await showDialog<String>(
      context: context,
      builder: (_) => _EditNameDialog(initialName: currentName),
    );

    if (saved == null || !mounted) return;

    try {
      await ref.read(authRepositoryProvider).updateFullName(saved);
    } catch (error) {
      if (!mounted) return;
      AppTheme.showErrorSnackBar(context, formatAuthError(error));
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.ledger;
    final user = ref.watch(currentUserProvider);
    final themeMode = ref.watch(themeModeProvider);
    final dashboardData = ref.watch(dashboardDataProvider).asData?.value;

    final fullName = (user?.userMetadata?['full_name'] as String?)?.trim();
    final displayName =
        (fullName != null && fullName.isNotEmpty) ? fullName : 'Pengguna kiteCatat';
    final email = user?.email ?? 'Akun terhubung';
    final initial = displayName.isNotEmpty ? displayName[0].toUpperCase() : 'K';

    final periodLabel = dashboardData == null
        ? 'Belum diatur'
        : dashboardData.currentFrequency == 'semester'
            ? 'Semesteran'
            : dashboardData.currentFrequency == 'weekly'
                ? 'Mingguan'
                : 'Bulanan';
    final remainingText = dashboardData != null
        ? formatRupiah(dashboardData.remainingBudget)
        : 'Belum diatur';

    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(
        LedgerSpacing.lg,
        LedgerSpacing.md,
        LedgerSpacing.lg,
        LedgerSpacing.xxl + LedgerSpacing.xs,
      ),
      children: [
        Text(
          'Profil',
          style: TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.w700,
            letterSpacing: -0.4,
            color: p.text,
          ),
        ),
        const SizedBox(height: 14),
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: p.surface,
            borderRadius: BorderRadius.circular(LedgerRadius.card),
            border: Border.all(color: p.border),
          ),
          child: Column(
            children: [
              Row(
                children: [
                  Container(
                    width: 52,
                    height: 52,
                    decoration: BoxDecoration(
                      color: p.primary,
                      shape: BoxShape.circle,
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      initial,
                      style: TextStyle(
                        color: p.onPrimary,
                        fontSize: 21,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          displayName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w700,
                            color: p.text,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          email,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 13,
                            color: p.textMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: 'Ubah Nama Profil',
                    onPressed: () => _showEditNameDialog(fullName ?? ''),
                    icon: Icon(
                      Icons.edit_outlined,
                      size: 20,
                      color: p.primaryStrong,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Divider(height: 1, color: p.border),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Periode Aktif',
                          style: TextStyle(color: p.textMuted, fontSize: 11.5),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          periodLabel,
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 13.5,
                            color: p.text,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Container(width: 1, height: 28, color: p.border),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.only(left: 14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Sisa Budget',
                            style: TextStyle(color: p.textMuted, fontSize: 11.5),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            remainingText,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTheme.tabularNumber.copyWith(
                              fontWeight: FontWeight.w700,
                              fontSize: 13.5,
                              color: p.primaryStrong,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        const _SectionLabel(title: 'Pengaturan keuangan'),
        const SizedBox(height: 8),
        _MenuGroupCard(
          children: [
            _ProfileActionTile(
              icon: Icons.account_balance_wallet_outlined,
              iconColor: p.primaryStrong,
              title: 'Atur Uang Saku / Budget',
              subtitle: 'Kelola budget bulanan atau semesteran',
              onTap: () => showAllowanceModal(
                context,
                existingAllowance: dashboardData?.allowance,
                initialBaseBudget: dashboardData?.baseBudget ?? 0,
              ),
            ),
            Divider(height: 1, color: p.border),
            _ProfileActionTile(
              icon: Icons.add_card_rounded,
              iconColor: p.incomeStrong,
              title: 'Catat Pemasukan Tambahan',
              subtitle: 'Tambah top-up ke anggaran aktif',
              onTap: () => showIncomeFormSheet(context),
            ),
          ],
        ),
        const SizedBox(height: 18),
        const _SectionLabel(title: 'Tampilan & aplikasi'),
        const SizedBox(height: 8),
        _MenuGroupCard(
          children: [
            Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        Icons.palette_outlined,
                        size: 20,
                        color: p.warningStrong,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Tema Aplikasi',
                              style: TextStyle(
                                fontWeight: FontWeight.w600,
                                fontSize: 14,
                                color: p.text,
                              ),
                            ),
                            Text(
                              'Pilih mode tampilan yang paling nyaman',
                              style: TextStyle(
                                fontSize: 12,
                                color: p.textMuted,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.all(LedgerSpacing.xs),
                    decoration: BoxDecoration(
                      color: p.surfaceSubtle,
                      borderRadius: BorderRadius.circular(LedgerRadius.control),
                    ),
                    child: Row(
                      children: [
                        _ThemeSegment(
                          label: 'Terang',
                          icon: Icons.light_mode_rounded,
                          selected: themeMode == ThemeMode.light,
                          onTap: () => ref
                              .read(themeModeProvider.notifier)
                              .setThemeMode(ThemeMode.light),
                        ),
                        _ThemeSegment(
                          label: 'Gelap',
                          icon: Icons.dark_mode_rounded,
                          selected: themeMode == ThemeMode.dark,
                          onTap: () => ref
                              .read(themeModeProvider.notifier)
                              .setThemeMode(ThemeMode.dark),
                        ),
                        _ThemeSegment(
                          label: 'Sistem',
                          icon: Icons.settings_suggest_rounded,
                          selected: themeMode == ThemeMode.system,
                          onTap: () => ref
                              .read(themeModeProvider.notifier)
                              .setThemeMode(ThemeMode.system),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            Divider(height: 1, color: p.border),
            _ProfileActionTile(
              icon: Icons.system_update_rounded,
              iconColor: p.primaryStrong,
              title: 'Cek Pembaruan Aplikasi',
              subtitle: 'Versi terpasang v$_appVersion',
              onTap: widget.onCheckUpdates,
            ),
          ],
        ),
        const SizedBox(height: 18),
        const _SectionLabel(title: 'Keamanan & akun'),
        const SizedBox(height: 8),
        _MenuGroupCard(
          children: [
            _ProfileActionTile(
              icon: Icons.lock_reset_rounded,
              iconColor: p.text,
              title: 'Ganti Kata Sandi',
              subtitle: 'Perbarui password akun secara berkala',
              onTap: () => showUpdatePasswordSheet(context),
            ),
            Divider(height: 1, color: p.border),
            _ProfileActionTile(
              icon: Icons.logout_rounded,
              iconColor: p.expenseStrong,
              title: 'Keluar dari Akun',
              titleColor: p.expenseStrong,
              subtitle: 'Akhiri sesi pada perangkat ini',
              onTap: widget.onLogout,
            ),
          ],
        ),
      ],
    );
  }
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel({required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: LedgerSpacing.xs),
      child: Text(
        title,
        style: TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w600,
          color: context.ledger.textMuted,
        ),
      ),
    );
  }
}

class _MenuGroupCard extends StatelessWidget {
  const _MenuGroupCard({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final p = context.ledger;
    return Container(
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(LedgerRadius.card),
        border: Border.all(color: p.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(children: children),
    );
  }
}

class _ProfileActionTile extends StatelessWidget {
  const _ProfileActionTile({
    required this.icon,
    required this.iconColor,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.titleColor,
  });

  final IconData icon;
  final Color iconColor;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final Color? titleColor;

  @override
  Widget build(BuildContext context) {
    final p = context.ledger;
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        child: Row(
          children: [
            Icon(icon, size: 20, color: iconColor),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: titleColor ?? p.text,
                    ),
                  ),
                  const SizedBox(height: 1),
                  Text(
                    subtitle,
                    style: TextStyle(
                      fontSize: 12,
                      color: p.textMuted,
                    ),
                  ),
                ],
              ),
            ),
            Icon(Icons.chevron_right_rounded, size: 20, color: p.textMuted),
          ],
        ),
      ),
    );
  }
}

class _ThemeSegment extends StatelessWidget {
  const _ThemeSegment({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.ledger;
    return Expanded(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(LedgerRadius.control - 2),
        child: AnimatedContainer(
          duration: LedgerMotion.duration(context, 160),
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(
            color: selected ? p.primary : Colors.transparent,
            borderRadius: BorderRadius.circular(LedgerRadius.control - 2),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                icon,
                size: 15,
                color: selected ? p.onPrimary : p.textMuted,
              ),
              const SizedBox(width: 5),
              Text(
                label,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: selected ? p.onPrimary : p.textMuted,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _EditNameDialog extends StatefulWidget {
  const _EditNameDialog({required this.initialName});

  final String initialName;

  @override
  State<_EditNameDialog> createState() => _EditNameDialogState();
}

class _EditNameDialogState extends State<_EditNameDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.initialName);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Ubah Nama Profil'),
      content: Form(
        key: _formKey,
        child: TextFormField(
          controller: _controller,
          autofocus: true,
          textCapitalization: TextCapitalization.words,
          decoration: const InputDecoration(
            labelText: 'Nama Lengkap',
            hintText: 'Masukkan nama lengkap',
          ),
          validator: (value) {
            if ((value?.trim() ?? '').isEmpty) {
              return 'Nama lengkap wajib diisi.';
            }
            return null;
          },
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Batal'),
        ),
        ElevatedButton(
          style: ElevatedButton.styleFrom(
            minimumSize: const Size(100, 44),
          ),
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
