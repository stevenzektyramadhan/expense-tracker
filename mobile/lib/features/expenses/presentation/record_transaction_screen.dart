import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_client.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../dashboard/presentation/dashboard_providers.dart';
import 'add_expense_screen.dart';

enum RecordMode { expense, income }

class RecordTransactionScreen extends StatefulWidget {
  const RecordTransactionScreen({
    super.key,
    required this.onSuccessNavigateHome,
  });

  final VoidCallback onSuccessNavigateHome;

  @override
  State<RecordTransactionScreen> createState() =>
      _RecordTransactionScreenState();
}

class _RecordTransactionScreenState extends State<RecordTransactionScreen> {
  RecordMode _mode = RecordMode.expense;

  @override
  Widget build(BuildContext context) {
    final p = context.ledger;

    return ListView(
      padding: const EdgeInsets.fromLTRB(
        LedgerSpacing.lg,
        LedgerSpacing.md,
        LedgerSpacing.lg,
        LedgerSpacing.xxl + LedgerSpacing.xs,
      ),
      children: [
        Text(
          'Catat Transaksi',
          style: TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.w700,
            letterSpacing: -0.4,
            color: p.text,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          _mode == RecordMode.expense
              ? 'Catat pengeluaran harianmu dengan saran kategori AI'
              : 'Tambahkan pemasukan baru ke anggaran aktif',
          style: TextStyle(color: p.textMuted, fontSize: 13),
        ),
        const SizedBox(height: 14),
        Container(
          padding: const EdgeInsets.all(LedgerSpacing.xs),
          decoration: BoxDecoration(
            color: p.surfaceSubtle,
            borderRadius: BorderRadius.circular(LedgerRadius.control),
            border: Border.all(color: p.border),
          ),
          child: Row(
            children: [
              _ModeSwitchPill(
                label: 'Pengeluaran',
                icon: Icons.north_east_rounded,
                selected: _mode == RecordMode.expense,
                activeColor: p.primary,
                activeInk: p.onPrimary,
                onTap: () => setState(() => _mode = RecordMode.expense),
              ),
              _ModeSwitchPill(
                label: 'Pemasukan',
                icon: Icons.south_west_rounded,
                selected: _mode == RecordMode.income,
                activeColor: p.incomeStrong,
                activeInk: p.onIncome,
                onTap: () => setState(() => _mode = RecordMode.income),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        if (_mode == RecordMode.expense)
          AddExpenseScreen(
            embedded: true,
            onSuccessNavigateHome: widget.onSuccessNavigateHome,
          )
        else
          _InlineIncomeForm(
            onSuccessNavigateHome: widget.onSuccessNavigateHome,
          ),
      ],
    );
  }
}

class _ModeSwitchPill extends StatelessWidget {
  const _ModeSwitchPill({
    required this.label,
    required this.icon,
    required this.selected,
    required this.activeColor,
    required this.activeInk,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final bool selected;
  final Color activeColor;
  final Color activeInk;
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
          padding: const EdgeInsets.symmetric(vertical: 11),
          decoration: BoxDecoration(
            color: selected ? activeColor : Colors.transparent,
            borderRadius: BorderRadius.circular(LedgerRadius.control - 2),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                icon,
                size: 16,
                color: selected ? activeInk : p.textMuted,
              ),
              const SizedBox(width: 6),
              Text(
                label,
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                  color: selected ? activeInk : p.textMuted,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _InlineIncomeForm extends ConsumerStatefulWidget {
  const _InlineIncomeForm({required this.onSuccessNavigateHome});

  final VoidCallback onSuccessNavigateHome;

  @override
  ConsumerState<_InlineIncomeForm> createState() => _InlineIncomeFormState();
}

class _InlineIncomeFormState extends ConsumerState<_InlineIncomeForm> {
  final _formKey = GlobalKey<FormState>();
  final _amountController = TextEditingController();
  final _sourceController = TextEditingController();
  final _noteController = TextEditingController();
  DateTime _selectedDate = DateTime.now();
  bool _isSaving = false;
  String? _errorMessage;

  @override
  void dispose() {
    _amountController.dispose();
    _sourceController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final p = context.ledger;
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime(2020),
      lastDate: DateTime.now().add(const Duration(days: 365)),
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: Theme.of(context).colorScheme.copyWith(
                  primary: p.incomeStrong,
                  surface: p.surface,
                ),
          ),
          child: child!,
        );
      },
    );
    if (picked != null) {
      setState(() => _selectedDate = picked);
    }
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;

    final amount = parseRupiahInput(_amountController.text);
    setState(() {
      _isSaving = true;
      _errorMessage = null;
    });

    try {
      await ref.read(financeRepositoryProvider).createIncome(
            amount: amount,
            date: _selectedDate,
            source: _sourceController.text,
            note: _noteController.text,
          );
      invalidateFinanceQueries(ref);
      if (!mounted) return;

      _amountController.clear();
      _sourceController.clear();
      _noteController.clear();
      setState(() => _selectedDate = DateTime.now());

      widget.onSuccessNavigateHome();
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _errorMessage = e.message);
    } catch (e) {
      if (!mounted) return;
      setState(() => _errorMessage = 'Gagal menyimpan pemasukan: $e');
    } finally {
      if (mounted) {
        setState(() => _isSaving = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.ledger;
    const presets = [
      (label: '50rb', value: 50000),
      (label: '100rb', value: 100000),
      (label: '250rb', value: 250000),
      (label: '500rb', value: 500000),
    ];

    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            decoration: BoxDecoration(
              color: p.surface,
              borderRadius: BorderRadius.circular(LedgerRadius.card),
              border: Border.all(color: p.border),
            ),
            clipBehavior: Clip.antiAlias,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.all(LedgerSpacing.md + 2),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Nominal Pemasukan *',
                        style: TextStyle(
                          color: p.textMuted,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 8),
                      TextFormField(
                        controller: _amountController,
                        keyboardType: TextInputType.number,
                        inputFormatters: [
                          FilteringTextInputFormatter.digitsOnly,
                          ThousandSeparatorInputFormatter(),
                        ],
                        style: AppTheme.tabularNumber.copyWith(
                          fontSize: 22,
                          fontWeight: FontWeight.w700,
                          color: p.text,
                        ),
                        decoration: AppTheme.rupiahDecoration(
                          context,
                          hintText: '0',
                          fontSize: 22,
                        ),
                        validator: (value) {
                          if (parseRupiahInput(value ?? '') <= 0) {
                            return 'Nominal pemasukan harus lebih dari 0.';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        children: presets.map((preset) {
                          return ActionChip(
                            label: Text(
                              preset.label,
                              style: AppTheme.tabularNumber.copyWith(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: p.incomeStrong,
                              ),
                            ),
                            backgroundColor: p.incomeSoft,
                            side: BorderSide(
                              color: p.income.withValues(alpha: 0.25),
                            ),
                            shape: const StadiumBorder(),
                            onPressed: _isSaving
                                ? null
                                : () {
                                    _amountController.text = formatRupiah(
                                      preset.value,
                                      withPrefix: false,
                                    );
                                  },
                          );
                        }).toList(),
                      ),
                      const SizedBox(height: 14),
                      TextFormField(
                        controller: _sourceController,
                        textCapitalization: TextCapitalization.sentences,
                        decoration: const InputDecoration(
                          labelText: 'Sumber (Opsional)',
                          hintText: 'Contoh: Freelance, Bonus, Kiriman',
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: _noteController,
                        maxLines: 2,
                        decoration: const InputDecoration(
                          labelText: 'Catatan (Opsional)',
                          hintText: 'Catatan tambahan',
                        ),
                      ),
                    ],
                  ),
                ),
                Divider(height: 1, color: p.border),
                InkWell(
                  onTap: _isSaving ? null : _pickDate,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: LedgerSpacing.md + 2,
                      vertical: LedgerSpacing.md,
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.calendar_today_rounded,
                          size: 18,
                          color: p.incomeStrong,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Tanggal *',
                                style: TextStyle(
                                  color: p.textMuted,
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              Text(
                                formatDateId(_selectedDate),
                                style: TextStyle(
                                  color: p.text,
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Icon(
                          Icons.chevron_right_rounded,
                          color: p.textMuted,
                          size: 20,
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          if (_errorMessage != null) ...[
            const SizedBox(height: LedgerSpacing.md),
            Text(
              _errorMessage!,
              style: TextStyle(color: p.expenseStrong, fontSize: 13),
            ),
          ],
          const SizedBox(height: 18),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: p.incomeStrong,
              foregroundColor: p.onIncome,
            ),
            onPressed: _isSaving ? null : _submit,
            child: _isSaving
                ? SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: p.onIncome,
                    ),
                  )
                : const Text('Simpan Pemasukan'),
          ),
        ],
      ),
    );
  }
}
