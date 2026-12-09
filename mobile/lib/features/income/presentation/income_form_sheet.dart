import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_client.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../dashboard/domain/models.dart';
import '../../dashboard/presentation/dashboard_providers.dart';

Future<bool> showIncomeFormSheet(
  BuildContext context, {
  IncomeModel? existingIncome,
}) async {
  final result = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    builder: (_) => _IncomeFormSheet(existingIncome: existingIncome),
  );
  return result ?? false;
}

class _IncomeFormSheet extends ConsumerStatefulWidget {
  const _IncomeFormSheet({this.existingIncome});

  final IncomeModel? existingIncome;

  @override
  ConsumerState<_IncomeFormSheet> createState() => _IncomeFormSheetState();
}

class _IncomeFormSheetState extends ConsumerState<_IncomeFormSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _amountController;
  late final TextEditingController _sourceController;
  late final TextEditingController _noteController;
  late DateTime _selectedDate;
  bool _isSaving = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    final existing = widget.existingIncome;
    _amountController = TextEditingController(
      text: existing != null
          ? formatRupiah(existing.amount, withPrefix: false)
          : '',
    );
    _sourceController = TextEditingController(text: existing?.source ?? '');
    _noteController = TextEditingController(text: existing?.note ?? '');
    _selectedDate = existing?.date.toLocal() ?? DateTime.now();
  }

  @override
  void dispose() {
    _amountController.dispose();
    _sourceController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime(2020),
      lastDate: DateTime.now().add(const Duration(days: 365)),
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
      final repo = ref.read(financeRepositoryProvider);
      if (widget.existingIncome == null) {
        await repo.createIncome(
          amount: amount,
          date: _selectedDate,
          source: _sourceController.text,
          note: _noteController.text,
        );
      } else {
        await repo.updateIncome(
          id: widget.existingIncome!.id,
          amount: amount,
          date: _selectedDate,
          source: _sourceController.text,
          note: _noteController.text,
        );
      }

      invalidateFinanceQueries(ref);
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _errorMessage = e.message);
    } catch (e) {
      if (!mounted) return;
      setState(() => _errorMessage = 'Gagal menyimpan pendapatan: $e');
    } finally {
      if (mounted) {
        setState(() => _isSaving = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.ledger;
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    final isEdit = widget.existingIncome != null;

    const presets = [
      (label: '50rb', value: 50000),
      (label: '100rb', value: 100000),
      (label: '250rb', value: 250000),
      (label: '500rb', value: 500000),
    ];

    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(20, 4, 20, 24 + bottomInset),
      child: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              isEdit ? 'Edit Pendapatan Tambahan' : 'Tambah Pendapatan Tambahan',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w700,
                color: p.text,
              ),
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _amountController,
              keyboardType: TextInputType.number,
              inputFormatters: [
                FilteringTextInputFormatter.digitsOnly,
                ThousandSeparatorInputFormatter(),
              ],
              style: AppTheme.tabularNumber.copyWith(
                fontSize: 20,
                fontWeight: FontWeight.w700,
              ),
              decoration: AppTheme.rupiahDecoration(
                context,
                labelText: 'Nominal *',
                hintText: '100.000',
              ),
              validator: (value) {
                if (parseRupiahInput(value ?? '') <= 0) {
                  return 'Nominal pendapatan harus lebih dari 0.';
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
            const SizedBox(height: 14),
            InkWell(
              onTap: _isSaving ? null : _pickDate,
              borderRadius: BorderRadius.circular(12),
              child: InputDecorator(
                decoration: const InputDecoration(
                  labelText: 'Tanggal *',
                  suffixIcon: Icon(Icons.calendar_today_rounded, size: 18),
                ),
                child: Text(formatDateId(_selectedDate)),
              ),
            ),
            const SizedBox(height: 14),
            TextFormField(
              controller: _noteController,
              maxLines: 2,
              decoration: const InputDecoration(
                labelText: 'Catatan (Opsional)',
                hintText: 'Catatan tambahan',
              ),
            ),
            if (_errorMessage != null) ...[
              const SizedBox(height: 14),
              Text(
                _errorMessage!,
                style: TextStyle(color: p.expenseStrong, fontSize: 13),
              ),
            ],
            const SizedBox(height: 20),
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
                        strokeWidth: 2.2,
                        color: p.onIncome,
                      ),
                    )
                  : Text(isEdit ? 'Simpan Perubahan' : 'Simpan Pendapatan'),
            ),
          ],
        ),
      ),
    );
  }
}
