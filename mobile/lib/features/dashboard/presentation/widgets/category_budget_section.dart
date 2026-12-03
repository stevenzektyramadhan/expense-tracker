import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/network/api_client.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/formatters.dart';
import '../../domain/models.dart';
import '../dashboard_providers.dart';

({String label, Color fg, Color bg, Color bar}) categoryBudgetStatusStyle(
  BuildContext context,
  String status,
) {
  final p = context.ledger;
  return switch (status) {
    'exceeded' => (
      label: 'Melebihi Batas',
      fg: p.expenseStrong,
      bg: p.expenseSoft,
      bar: p.expense,
    ),
    'limit_reached' => (
      label: 'Batas Tercapai',
      fg: p.primaryStrong,
      bg: p.primarySoft,
      bar: p.primary,
    ),
    'warning' => (
      label: 'Hampir Penuh',
      fg: p.warningStrong,
      bg: p.warningSoft,
      bar: p.warning,
    ),
    _ => (
      label: 'Aman',
      fg: p.incomeStrong,
      bg: p.incomeSoft,
      bar: p.income,
    ),
  };
}

class CategoryBudgetSection extends ConsumerWidget {
  const CategoryBudgetSection({
    super.key,
    required this.expenseCategories,
  });

  final List<String> expenseCategories;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = context.ledger;
    final budgetsAsync = ref.watch(categoryBudgetsProvider);
    final now = DateTime.now();
    final periodLabel = formatMonthYearId(now);

    final availableCategories = <String>{
      ...defaultExpenseCategories,
      ...expenseCategories,
      ...(budgetsAsync.asData?.value.map((b) => b.category) ?? const []),
    }.toList();

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: p.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Budget Kategori',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: p.text,
                      ),
                    ),
                    Text(
                      periodLabel,
                      style: TextStyle(
                        color: p.textMuted,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
              TextButton.icon(
                onPressed: () => showCategoryBudgetModal(
                  context,
                  categories: availableCategories,
                ),
                icon: const Icon(Icons.add_rounded, size: 18),
                label: const Text('Tambah'),
              ),
            ],
          ),
          const SizedBox(height: 10),
          budgetsAsync.when(
            loading: () => const Padding(
              padding: EdgeInsets.symmetric(vertical: 20),
              child: Center(child: CircularProgressIndicator()),
            ),
            error: (error, _) => Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  error.toString(),
                  style: TextStyle(color: p.expenseStrong, fontSize: 12),
                ),
                const SizedBox(height: 8),
                OutlinedButton(
                  onPressed: () => ref.invalidate(categoryBudgetsProvider),
                  child: const Text('Coba Lagi'),
                ),
              ],
            ),
            data: (budgets) {
              if (budgets.isEmpty) {
                return Container(
                  padding: const EdgeInsets.symmetric(
                    vertical: 18,
                    horizontal: 14,
                  ),
                  decoration: BoxDecoration(
                    color: p.surfaceSubtle,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    'Belum ada batas anggaran per kategori untuk bulan ini. Ketuk + Tambah untuk memantau batas belanja tiap kategori.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: p.textMuted,
                      fontSize: 12,
                      height: 1.4,
                    ),
                  ),
                );
              }

              final alerts = budgets
                  .where(
                    (b) =>
                        b.status == 'warning' ||
                        b.status == 'limit_reached' ||
                        b.status == 'exceeded',
                  )
                  .toList();

              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (alerts.isNotEmpty) ...[
                    _BudgetAlertBanner(alerts: alerts),
                    const SizedBox(height: 10),
                  ],
                  ...budgets.map(
                    (budget) => Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: _BudgetItemCard(
                        budget: budget,
                        onEdit: () => showCategoryBudgetModal(
                          context,
                          categories: availableCategories,
                          existingBudget: budget,
                        ),
                        onDelete: () =>
                            _confirmDeleteBudget(context, ref, budget),
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }

  Future<void> _confirmDeleteBudget(
    BuildContext context,
    WidgetRef ref,
    CategoryBudgetModel budget,
  ) async {
    final p = context.ledger;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Hapus Budget Kategori'),
          content: Text(
            'Hapus batas anggaran untuk kategori "${budget.category}"?',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Batal'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: p.expense,
                minimumSize: const Size(96, 40),
              ),
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text('Hapus'),
            ),
          ],
        );
      },
    );

    if (confirmed != true || !context.mounted) return;

    try {
      await ref
          .read(financeRepositoryProvider)
          .deleteCategoryBudget(budget.id);
      invalidateFinanceQueries(ref);
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Budget "${budget.category}" dihapus.'),
          backgroundColor: p.incomeStrong,
        ),
      );
    } on ApiException catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message), backgroundColor: p.expense),
      );
    }
  }
}

class _BudgetAlertBanner extends StatelessWidget {
  const _BudgetAlertBanner({required this.alerts});

  final List<CategoryBudgetModel> alerts;

  @override
  Widget build(BuildContext context) {
    final p = context.ledger;
    final hasExceeded = alerts.any((b) => b.status == 'exceeded');
    final fg = hasExceeded ? p.expenseStrong : p.warningStrong;
    final bg = hasExceeded ? p.expenseSoft : p.warningSoft;
    final border = hasExceeded ? p.expense : p.warning;
    final names = alerts.map((b) => '${b.category} (${b.spentPercent}%)').join(', ');

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: border.withValues(alpha: 0.45)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.notifications_active_rounded, color: fg, size: 17),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              hasExceeded
                  ? 'Peringatan budget terlampaui: $names'
                  : 'Pengingat budget mendekati batas: $names',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: p.text,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _BudgetItemCard extends StatelessWidget {
  const _BudgetItemCard({
    required this.budget,
    required this.onEdit,
    required this.onDelete,
  });

  final CategoryBudgetModel budget;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final p = context.ledger;
    final style = categoryBudgetStatusStyle(context, budget.status);
    final isOver = budget.remaining < 0;

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: p.surfaceSubtle,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Row(
                  children: [
                    Flexible(
                      child: Text(
                        budget.category,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: p.text,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: style.bg,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        style.label,
                        style: TextStyle(
                          color: style.fg,
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                onPressed: onEdit,
                icon: Icon(Icons.edit_outlined, size: 17, color: p.textMuted),
                visualDensity: VisualDensity.compact,
                tooltip: 'Edit budget',
              ),
              IconButton(
                onPressed: onDelete,
                icon: Icon(
                  Icons.delete_outline_rounded,
                  size: 17,
                  color: p.expenseStrong,
                ),
                visualDensity: VisualDensity.compact,
                tooltip: 'Hapus budget',
              ),
            ],
          ),
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: LinearProgressIndicator(
              value: budget.progressRatio,
              minHeight: 5,
              backgroundColor: p.surface,
              valueColor: AlwaysStoppedAnimation<Color>(style.bar),
            ),
          ),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Flexible(
                child: Text(
                  'Terpakai ${formatRupiah(budget.spent)} dari ${formatRupiah(budget.amount)}',
                  style: AppTheme.tabularNumber.copyWith(
                    color: p.textMuted,
                    fontSize: 11,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                'Sisa: ${formatRupiah(budget.remaining)}',
                style: AppTheme.tabularNumber.copyWith(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: isOver ? p.expenseStrong : p.text,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

Future<bool> showCategoryBudgetModal(
  BuildContext context, {
  required List<String> categories,
  CategoryBudgetModel? existingBudget,
}) async {
  final result = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    builder: (_) => _CategoryBudgetModalContent(
      categories: categories,
      existingBudget: existingBudget,
    ),
  );
  return result ?? false;
}

class _CategoryBudgetModalContent extends ConsumerStatefulWidget {
  const _CategoryBudgetModalContent({
    required this.categories,
    this.existingBudget,
  });

  final List<String> categories;
  final CategoryBudgetModel? existingBudget;

  @override
  ConsumerState<_CategoryBudgetModalContent> createState() =>
      _CategoryBudgetModalContentState();
}

class _CategoryBudgetModalContentState
    extends ConsumerState<_CategoryBudgetModalContent> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _amountController;
  late String _selectedCategory;
  bool _isSaving = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    final existing = widget.existingBudget;
    _selectedCategory = existing?.category ??
        (widget.categories.isNotEmpty
            ? widget.categories.first
            : defaultExpenseCategories.first);
    _amountController = TextEditingController(
      text: existing != null
          ? formatRupiah(existing.amount, withPrefix: false)
          : '',
    );
  }

  @override
  void dispose() {
    _amountController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;

    final amount = parseRupiahInput(_amountController.text);
    final now = DateTime.now();

    setState(() {
      _isSaving = true;
      _errorMessage = null;
    });

    try {
      await ref.read(financeRepositoryProvider).saveCategoryBudget(
            month: widget.existingBudget?.month ?? now.month,
            year: widget.existingBudget?.year ?? now.year,
            category: _selectedCategory,
            amount: amount,
          );
      invalidateFinanceQueries(ref);
      if (!mounted) return;
      Navigator.of(context).pop(true);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Budget "$_selectedCategory" disimpan.'),
          backgroundColor: context.ledger.incomeStrong,
        ),
      );
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _errorMessage = e.message);
    } catch (e) {
      if (!mounted) return;
      setState(() => _errorMessage = 'Gagal menyimpan budget: $e');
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
    final options = widget.categories.contains(_selectedCategory)
        ? widget.categories
        : [...widget.categories, _selectedCategory];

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
              widget.existingBudget == null
                  ? 'Tambah Budget Kategori'
                  : 'Edit Budget Kategori',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w700,
                color: p.text,
              ),
            ),
            const SizedBox(height: 16),
            DropdownButtonFormField<String>(
              initialValue: _selectedCategory,
              dropdownColor: p.surface,
              decoration: const InputDecoration(labelText: 'Kategori'),
              items: options
                  .map((c) => DropdownMenuItem(value: c, child: Text(c)))
                  .toList(),
              onChanged: (_isSaving || widget.existingBudget != null)
                  ? null
                  : (value) {
                      if (value != null) {
                        setState(() => _selectedCategory = value);
                      }
                    },
            ),
            const SizedBox(height: 14),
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
                labelText: 'Batas per Bulan *',
                hintText: '500.000',
              ),
              validator: (value) {
                if (parseRupiahInput(value ?? '') <= 0) {
                  return 'Batas anggaran harus lebih dari 0.';
                }
                return null;
              },
            ),
            if (_errorMessage != null) ...[
              const SizedBox(height: 12),
              Text(
                _errorMessage!,
                style: TextStyle(color: p.expenseStrong, fontSize: 13),
              ),
            ],
            const SizedBox(height: 20),
            ElevatedButton(
              onPressed: _isSaving ? null : _save,
              child: _isSaving
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.2,
                        color: Colors.white,
                      ),
                    )
                  : const Text('Simpan Batas'),
            ),
          ],
        ),
      ),
    );
  }
}
