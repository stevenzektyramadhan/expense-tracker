import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/network/api_client.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/formatters.dart';
import '../../domain/models.dart';
import '../dashboard_providers.dart';

Future<bool> showAllowanceModal(
  BuildContext context, {
  required AllowanceModel? existingAllowance,
  required double initialBaseBudget,
}) async {
  final result = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    builder: (_) => _AllowanceModalSheet(
      existingAllowance: existingAllowance,
      initialBaseBudget: initialBaseBudget,
    ),
  );
  return result ?? false;
}

class _AllowanceModalSheet extends ConsumerStatefulWidget {
  const _AllowanceModalSheet({
    required this.existingAllowance,
    required this.initialBaseBudget,
  });

  final AllowanceModel? existingAllowance;
  final double initialBaseBudget;

  @override
  ConsumerState<_AllowanceModalSheet> createState() =>
      _AllowanceModalSheetState();
}

class _AllowanceModalSheetState extends ConsumerState<_AllowanceModalSheet> {
  static const _monthNames = [
    'Januari',
    'Februari',
    'Maret',
    'April',
    'Mei',
    'Juni',
    'Juli',
    'Agustus',
    'September',
    'Oktober',
    'November',
    'Desember',
  ];

  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _amountController;
  late String _frequency;
  late int _startMonth;
  late int _startYear;
  late int _endMonth;
  late int _endYear;
  bool _isSaving = false;
  String? _serverError;

  static ({int year, int month}) _addMonths(int year, int month, int delta) {
    final total = year * 12 + (month - 1) + delta;
    return (year: total ~/ 12, month: (total % 12) + 1);
  }

  int get _semesterSpanMonths =>
      (_endYear - _startYear) * 12 + (_endMonth - _startMonth) + 1;

  @override
  void initState() {
    super.initState();
    final initialAmount = widget.initialBaseBudget > 0
        ? formatRupiah(widget.initialBaseBudget, withPrefix: false)
        : '';
    _amountController = TextEditingController(text: initialAmount);
    _frequency = widget.existingAllowance?.frequency ?? 'monthly';

    final now = DateTime.now();
    _startMonth = widget.existingAllowance?.month ?? now.month;
    _startYear = widget.existingAllowance?.year ?? now.year;
    final defaultEnd = _addMonths(_startYear, _startMonth, 5);
    final hasSemesterEnd = widget.existingAllowance?.isSemester ?? false;
    _endMonth = hasSemesterEnd
        ? widget.existingAllowance!.resolvedEndMonth
        : defaultEnd.month;
    _endYear = hasSemesterEnd
        ? widget.existingAllowance!.resolvedEndYear
        : defaultEnd.year;
  }

  @override
  void dispose() {
    _amountController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;

    final amount = parseRupiahInput(_amountController.text);
    if (_frequency == 'semester' &&
        (_semesterSpanMonths < 2 || _semesterSpanMonths > 12)) {
      setState(
        () => _serverError =
            'Durasi periode semester harus antara 2 hingga 12 bulan.',
      );
      return;
    }

    setState(() {
      _isSaving = true;
      _serverError = null;
    });

    try {
      await ref.read(financeRepositoryProvider).saveAllowance(
            baseAmount: amount,
            frequency: _frequency,
            startMonth: _frequency == 'semester' ? _startMonth : null,
            startYear: _frequency == 'semester' ? _startYear : null,
            endMonth: _frequency == 'semester' ? _endMonth : null,
            endYear: _frequency == 'semester' ? _endYear : null,
          );
      invalidateFinanceQueries(ref);
      if (!mounted) return;
      Navigator.of(context).pop(true);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('Uang saku berhasil disimpan.'),
          backgroundColor: context.ledger.incomeStrong,
        ),
      );
    } on ApiException catch (e) {
      final minAmount = e.payload?['minimumBaseAmount'];
      final extra = minAmount is num
          ? ' Minimal uang saku awal: ${formatRupiah(minAmount)}.'
          : '';
      if (!mounted) return;
      setState(() => _serverError = '${e.message}$extra');
    } catch (e) {
      if (!mounted) return;
      setState(() => _serverError = 'Gagal menyimpan uang saku: $e');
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

    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(20, 16, 20, 24 + bottomInset),
      child: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: p.borderStrong,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Text(
              widget.existingAllowance == null
                  ? 'Atur Uang Saku'
                  : 'Edit Uang Saku',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w700,
                color: p.text,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'Nominal ini adalah budget awal sebelum pendapatan tambahan.',
              style: TextStyle(color: p.textMuted, fontSize: 13),
            ),
            const SizedBox(height: 18),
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
                labelText: 'Nominal Uang Saku Awal *',
                hintText: '500.000',
              ),
              validator: (value) {
                final amount = parseRupiahInput(value ?? '');
                if (amount <= 0) {
                  return 'Nominal uang saku harus lebih dari 0.';
                }
                return null;
              },
            ),
            const SizedBox(height: 16),
            Text(
              'Periode Budget',
              style: TextStyle(color: p.textMuted, fontSize: 13),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: _FrequencyOption(
                    label: 'Bulanan',
                    selected: _frequency == 'monthly',
                    onTap: () => setState(() {
                      _frequency = 'monthly';
                      _serverError = null;
                    }),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _FrequencyOption(
                    label: 'Mingguan',
                    selected: _frequency == 'weekly',
                    onTap: () => setState(() {
                      _frequency = 'weekly';
                      _serverError = null;
                    }),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _FrequencyOption(
                    label: 'Semesteran',
                    selected: _frequency == 'semester',
                    onTap: () => setState(() {
                      _frequency = 'semester';
                      _serverError = null;
                      if (_semesterSpanMonths < 2) {
                        final nextEnd = _addMonths(_startYear, _startMonth, 5);
                        _endMonth = nextEnd.month;
                        _endYear = nextEnd.year;
                      }
                    }),
                  ),
                ),
              ],
            ),
            if (_frequency == 'semester') ...[
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: p.surfaceSubtle,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: p.border),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'Mulai Semester',
                      style: TextStyle(
                        color: p.text,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 8),
                    _MonthYearSelectorRow(
                      month: _startMonth,
                      year: _startYear,
                      monthNames: _monthNames,
                      onMonthChanged: (m) {
                        final nextEnd = _addMonths(_startYear, m, 5);
                        setState(() {
                          _startMonth = m;
                          _endMonth = nextEnd.month;
                          _endYear = nextEnd.year;
                          _serverError = null;
                        });
                      },
                      onYearChanged: (y) {
                        final nextEnd = _addMonths(y, _startMonth, 5);
                        setState(() {
                          _startYear = y;
                          _endMonth = nextEnd.month;
                          _endYear = nextEnd.year;
                          _serverError = null;
                        });
                      },
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'Selesai Semester',
                      style: TextStyle(
                        color: p.text,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 8),
                    _MonthYearSelectorRow(
                      month: _endMonth,
                      year: _endYear,
                      monthNames: _monthNames,
                      onMonthChanged: (m) => setState(() {
                        _endMonth = m;
                        _serverError = null;
                      }),
                      onYearChanged: (y) => setState(() {
                        _endYear = y;
                        _serverError = null;
                      }),
                    ),
                    const SizedBox(height: 10),
                    Builder(
                      builder: (_) {
                        final nominal = parseRupiahInput(_amountController.text);
                        final span = _semesterSpanMonths;
                        final validSpan = span >= 2 && span <= 12;
                        final previewText = !validSpan
                            ? 'Pilih bulan selesai 2–12 bulan dari bulan mulai.'
                            : nominal > 0
                                ? 'Durasi $span bulan · ~${formatRupiah((nominal / span).round())}/bulan'
                                : 'Durasi $span bulan';
                        return Text(
                          previewText,
                          style: TextStyle(
                            fontSize: 12,
                            color: validSpan ? p.textMuted : p.expenseStrong,
                          ),
                        );
                      },
                    ),
                  ],
                ),
              ),
            ],
            if (_serverError != null) ...[
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: p.expenseSoft,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: p.expense.withValues(alpha: 0.4),
                  ),
                ),
                child: Text(
                  _serverError!,
                  style: TextStyle(color: p.expenseStrong, fontSize: 13),
                ),
              ),
            ],
            const SizedBox(height: 20),
            ElevatedButton(
              onPressed: _isSaving ? null : _submit,
              child: _isSaving
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.2,
                        color: Colors.white,
                      ),
                    )
                  : const Text('Simpan Uang Saku'),
            ),
          ],
        ),
      ),
    );
  }
}

class _FrequencyOption extends StatelessWidget {
  const _FrequencyOption({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.ledger;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected ? p.primarySoft : p.surfaceSubtle,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: selected ? p.primary : p.border,
            width: selected ? 1.5 : 1,
          ),
        ),
        child: Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: selected ? p.primaryStrong : p.textMuted,
          ),
        ),
      ),
    );
  }
}

class _MonthYearSelectorRow extends StatelessWidget {
  const _MonthYearSelectorRow({
    required this.month,
    required this.year,
    required this.monthNames,
    required this.onMonthChanged,
    required this.onYearChanged,
  });

  final int month;
  final int year;
  final List<String> monthNames;
  final ValueChanged<int> onMonthChanged;
  final ValueChanged<int> onYearChanged;

  @override
  Widget build(BuildContext context) {
    final p = context.ledger;
    final currentYear = DateTime.now().year;
    final years = <int>{
      currentYear - 1,
      currentYear,
      currentYear + 1,
      currentYear + 2,
      year,
    }.toList()
      ..sort();

    return Row(
      children: [
        Expanded(
          flex: 3,
          child: DropdownButtonFormField<int>(
            initialValue: month,
            isExpanded: true,
            dropdownColor: p.surface,
            decoration: const InputDecoration(
              contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            ),
            items: List.generate(
              12,
              (index) => DropdownMenuItem(
                value: index + 1,
                child: Text(
                  monthNames[index],
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 13),
                ),
              ),
            ),
            onChanged: (value) {
              if (value != null) onMonthChanged(value);
            },
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          flex: 2,
          child: DropdownButtonFormField<int>(
            initialValue: year,
            isExpanded: true,
            dropdownColor: p.surface,
            decoration: const InputDecoration(
              contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            ),
            items: years
                .map(
                  (y) => DropdownMenuItem(
                    value: y,
                    child: Text('$y', style: const TextStyle(fontSize: 13)),
                  ),
                )
                .toList(),
            onChanged: (value) {
              if (value != null) onYearChanged(value);
            },
          ),
        ),
      ],
    );
  }
}
