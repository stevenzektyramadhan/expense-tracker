import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/ml/category_model.dart';
import '../../../core/network/api_client.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../dashboard/presentation/dashboard_providers.dart';
import '../../dashboard/presentation/widgets/allowance_modal.dart';
import 'widgets/receipt_picker_helper.dart';

class AddExpenseScreen extends ConsumerStatefulWidget {
  const AddExpenseScreen({
    super.key,
    required this.onSuccessNavigateHome,
    this.embedded = false,
  });

  final VoidCallback onSuccessNavigateHome;
  final bool embedded;

  @override
  ConsumerState<AddExpenseScreen> createState() => _AddExpenseScreenState();
}

class _AddExpenseScreenState extends ConsumerState<AddExpenseScreen> {
  final _formKey = GlobalKey<FormState>();
  final _amountController = TextEditingController();
  final _customCategoryController = TextEditingController();
  final _descriptionController = TextEditingController();

  String _selectedCategory = defaultExpenseCategories.first;
  DateTime _selectedDate = DateTime.now();
  Uint8List? _receiptBytes;
  String? _receiptFilename;
  String? _statusMessage;
  String? _errorMessage;
  bool _isSubmitting = false;
  CategoryModelData? _categoryModel;
  Timer? _suggestDebounce;
  CategoryPrediction? _categorySuggestion;

  @override
  void initState() {
    super.initState();
    _descriptionController.addListener(_onDescriptionChanged);
    _initCategoryModel();
  }

  Future<void> _initCategoryModel() async {
    final loaded = await loadBundledCategoryModel();
    if (!mounted || loaded == null) return;
    _categoryModel = loaded;
    if (_descriptionController.text.trim().length >= 2) {
      _runCategoryPrediction(_descriptionController.text.trim());
    }
  }

  void _onDescriptionChanged() {
    _suggestDebounce?.cancel();
    final trimmed = _descriptionController.text.trim();
    if (trimmed.length < 2) {
      if (_categorySuggestion != null) {
        setState(() => _categorySuggestion = null);
      }
      return;
    }

    _suggestDebounce = Timer(const Duration(milliseconds: 250), () {
      if (!mounted) return;
      _runCategoryPrediction(trimmed);
    });
  }

  void _runCategoryPrediction(String trimmedDescription) {
    final history =
        ref.read(dashboardDataProvider).asData?.value.expenses ?? const [];
    final prediction = predictCategory(
      trimmedDescription,
      _categoryModel,
      userHistory: history,
    );
    if (!mounted) return;
    setState(() {
      _categorySuggestion = prediction.category != null ? prediction : null;
    });
  }

  @override
  void dispose() {
    _suggestDebounce?.cancel();
    _descriptionController.removeListener(_onDescriptionChanged);
    _amountController.dispose();
    _customCategoryController.dispose();
    _descriptionController.dispose();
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
              primary: p.primary,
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

  Future<void> _showReceiptSourceSheet() async {
    final picked = await pickReceiptImage(context);
    if (picked == null || !mounted) return;
    setState(() {
      _receiptBytes = picked.bytes;
      _receiptFilename = picked.filename;
    });
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;

    final amount = parseRupiahInput(_amountController.text);
    final category = _selectedCategory == 'Lainnya' &&
            _customCategoryController.text.trim().isNotEmpty
        ? _customCategoryController.text.trim()
        : _selectedCategory;

    setState(() {
      _isSubmitting = true;
      _errorMessage = null;
      _statusMessage =
          _receiptBytes != null ? 'Mengupload struk…' : 'Menyimpan pengeluaran…';
    });

    try {
      final repo = ref.read(financeRepositoryProvider);
      String? receiptPublicId;

      if (_receiptBytes != null) {
        final uploaded = await repo.uploadReceipt(
          bytes: _receiptBytes!,
          filename: _receiptFilename ?? 'receipt.jpg',
        );
        receiptPublicId = uploaded.publicId;
        if (mounted) {
          setState(() => _statusMessage = 'Menyimpan pengeluaran…');
        }
      }

      await repo.createExpense(
        amount: amount,
        category: category,
        date: _selectedDate,
        description: _descriptionController.text,
        receiptPublicId: receiptPublicId,
      );

      invalidateFinanceQueries(ref);
      if (!mounted) return;

      _amountController.clear();
      _customCategoryController.clear();
      _descriptionController.clear();
      setState(() {
        _selectedCategory = defaultExpenseCategories.first;
        _selectedDate = DateTime.now();
        _receiptBytes = null;
        _receiptFilename = null;
        _categorySuggestion = null;
      });

      widget.onSuccessNavigateHome();
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _errorMessage = e.message);
    } catch (e) {
      if (!mounted) return;
      setState(() => _errorMessage = 'Gagal menyimpan pengeluaran: $e');
    } finally {
      if (mounted) {
        setState(() {
          _isSubmitting = false;
          _statusMessage = null;
        });
      }
    }
  }

  List<String> _computeOrderedCategories(List<dynamic> expenses) {
    final counts = <String, int>{};
    for (final e in expenses) {
      final cat = (e.category as String).trim();
      if (defaultExpenseCategories.contains(cat)) {
        counts[cat] = (counts[cat] ?? 0) + 1;
      }
    }
    if (counts.isEmpty) {
      return defaultExpenseCategories;
    }
    final frequent = counts.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final frequentNames = frequent.map((e) => e.key).toList();
    return [
      ...frequentNames,
      ...defaultExpenseCategories.where((c) => !frequentNames.contains(c)),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final p = context.ledger;
    final dashboardData = ref.watch(dashboardDataProvider).asData?.value;
    final hasAllowance = dashboardData?.allowance != null;
    final orderedCategories = _computeOrderedCategories(
      dashboardData?.expenses ?? const [],
    );

    const nominalPresets = [
      (label: '10rb', value: 10000),
      (label: '20rb', value: 20000),
      (label: '50rb', value: 50000),
      (label: '100rb', value: 100000),
    ];

    final content = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (!widget.embedded) ...[
          Text(
            'Tambah Pengeluaran',
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.4,
              color: p.text,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            'Catat pengeluaran baru Anda dengan cepat',
            style: TextStyle(color: p.textMuted, fontSize: 13),
          ),
          const SizedBox(height: 14),
        ],
        if (dashboardData != null && !hasAllowance) ...[
          Container(
            margin: const EdgeInsets.only(bottom: 14),
            padding: const EdgeInsets.symmetric(
              horizontal: 14,
              vertical: 12,
            ),
            decoration: BoxDecoration(
              color: p.warningSoft,
              borderRadius: BorderRadius.circular(LedgerRadius.control),
              border: Border.all(
                color: p.warning.withValues(alpha: 0.45),
              ),
            ),
            child: Row(
              children: [
                Icon(
                  Icons.info_outline_rounded,
                  color: p.warningStrong,
                  size: 20,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Uang saku bulan ini belum diatur. Atur terlebih dahulu sebelum mencatat pengeluaran.',
                    style: TextStyle(fontSize: 12, color: p.text),
                  ),
                ),
                TextButton(
                  onPressed: () => showAllowanceModal(
                    context,
                    existingAllowance: null,
                    initialBaseBudget: 0,
                  ),
                  child: const Text('Atur'),
                ),
              ],
            ),
          ),
        ],
        Container(
          decoration: BoxDecoration(
            color: p.surface,
            borderRadius: BorderRadius.circular(LedgerRadius.card),
            border: Border.all(color: p.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Jumlah Pengeluaran *',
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
                          return 'Masukkan nominal pengeluaran lebih dari 0.';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: nominalPresets.map((preset) {
                        return ActionChip(
                          label: Text(
                            preset.label,
                            style: AppTheme.tabularNumber.copyWith(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: p.primaryStrong,
                            ),
                          ),
                          backgroundColor: p.primarySoft,
                          side: BorderSide(
                            color: p.primary.withValues(alpha: 0.25),
                          ),
                          shape: const StadiumBorder(),
                          onPressed: _isSubmitting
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
                  ],
                ),
              ),
                  Divider(height: 1, color: p.border),
                  Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          'Deskripsi',
                          style: TextStyle(
                            color: p.textMuted,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 8),
                        TextFormField(
                          controller: _descriptionController,
                          maxLines: 2,
                          decoration: const InputDecoration(
                            hintText: 'Contoh: kopi susu atau gojek ke kampus',
                          ),
                        ),
                        if (_categorySuggestion?.category != null) ...[
                          const SizedBox(height: 10),
                          _CategorySuggestionChip(
                            suggestion: _categorySuggestion!,
                            currentCategory: _selectedCategory,
                            disabled: _isSubmitting,
                            onApply: (category) =>
                                setState(() => _selectedCategory = category),
                          ),
                        ],
                      ],
                    ),
                  ),
                  Divider(height: 1, color: p.border),
                  Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          'Kategori *',
                          style: TextStyle(
                            color: p.textMuted,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: orderedCategories.map((cat) {
                            final isSelected = _selectedCategory == cat;
                            final catColor = getCategoryColor(cat, palette: p);
                            return ChoiceChip(
                              avatar: Icon(
                                getCategoryIcon(cat),
                                size: 15,
                                color: isSelected ? p.primaryStrong : catColor,
                              ),
                              label: Text(cat),
                              selected: isSelected,
                              showCheckmark: false,
                              materialTapTargetSize:
                                  MaterialTapTargetSize.padded,
                              selectedColor: p.primarySoft,
                              backgroundColor: p.surfaceSubtle,
                              side: BorderSide(
                                color: isSelected ? p.primary : p.border,
                              ),
                              labelStyle: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: isSelected ? p.primaryStrong : p.text,
                              ),
                              onSelected: _isSubmitting
                                  ? null
                                  : (_) =>
                                      setState(() => _selectedCategory = cat),
                            );
                          }).toList(),
                        ),
                        if (_selectedCategory == 'Lainnya') ...[
                          const SizedBox(height: 10),
                          TextFormField(
                            controller: _customCategoryController,
                            decoration: const InputDecoration(
                              hintText: 'Masukkan kategori custom (opsional)',
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: LedgerSpacing.md),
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
                  InkWell(
                    onTap: _isSubmitting ? null : _pickDate,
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
                            color: p.primaryStrong,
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
                                const SizedBox(height: 1),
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
                  Divider(height: 1, color: p.border),
                  if (_receiptBytes == null)
                    InkWell(
                      onTap: _isSubmitting ? null : _showReceiptSourceSheet,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: LedgerSpacing.md + 2,
                          vertical: 14,
                        ),
                        child: Row(
                          children: [
                            Icon(
                              Icons.receipt_long_rounded,
                              size: 18,
                              color: p.textMuted,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                'Upload struk (opsional): galeri atau kamera',
                                style: TextStyle(
                                  color: p.textMuted,
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ),
                            Icon(
                              Icons.add_a_photo_outlined,
                              size: 18,
                              color: p.textMuted,
                            ),
                          ],
                        ),
                      ),
                    )
                  else
                    Padding(
                      padding: const EdgeInsets.all(LedgerSpacing.md),
                      child: Stack(
                        children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(
                              LedgerRadius.control,
                            ),
                            child: Image.memory(
                              _receiptBytes!,
                              height: 170,
                              width: double.infinity,
                              fit: BoxFit.cover,
                            ),
                          ),
                          Positioned(
                            top: 8,
                            right: 8,
                            child: CircleAvatar(
                              backgroundColor: p.scrim.withValues(alpha: 0.85),
                              child: IconButton(
                                onPressed: _isSubmitting
                                    ? null
                                    : () => setState(() {
                                          _receiptBytes = null;
                                          _receiptFilename = null;
                                        }),
                                icon: Icon(
                                  Icons.close_rounded,
                                  color: p.onScrim,
                                  size: 18,
                                ),
                              ),
                            ),
                          ),
                        ],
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
              onPressed: _isSubmitting ? null : _submit,
              child: _isSubmitting
                  ? Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: p.onPrimary,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Text(_statusMessage ?? 'Menyimpan…'),
                      ],
                    )
                  : const Text('Simpan Pengeluaran'),
            ),
          ],
        );

    if (widget.embedded) {
      return Form(key: _formKey, child: content);
    }

    return Form(
      key: _formKey,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
        child: content,
      ),
    );
  }
}

class _CategorySuggestionChip extends StatelessWidget {
  const _CategorySuggestionChip({
    required this.suggestion,
    required this.currentCategory,
    required this.onApply,
    this.disabled = false,
  });

  final CategoryPrediction suggestion;
  final String currentCategory;
  final ValueChanged<String> onApply;
  final bool disabled;

  @override
  Widget build(BuildContext context) {
    final suggested = suggestion.category;
    if (suggested == null) return const SizedBox.shrink();

    final p = context.ledger;
    final isApplied = currentCategory == suggested;
    final confidencePct = (suggestion.confidence * 100).round();
    final sourceLabel = suggestion.source == 'history'
        ? 'dari riwayat'
        : '$confidencePct% yakin';

    return Wrap(
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 8,
      runSpacing: 6,
      children: [
        ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 44),
          child: OutlinedButton.icon(
            onPressed: (disabled || isApplied) ? null : () => onApply(suggested),
            style: OutlinedButton.styleFrom(
              backgroundColor: isApplied ? p.primarySoft : p.warningSoft,
              foregroundColor: isApplied ? p.primaryStrong : p.warningStrong,
              disabledBackgroundColor: p.primarySoft.withValues(alpha: 0.85),
              disabledForegroundColor: p.primaryStrong,
              side: BorderSide(color: isApplied ? p.primary : p.brandWarm),
              shape: const StadiumBorder(),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            ),
            icon: Icon(
              isApplied ? Icons.check_rounded : Icons.auto_awesome_rounded,
              size: 16,
            ),
            label: Text(
              isApplied ? 'Sesuai saran: $suggested' : 'Saran: $suggested',
              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
            ),
          ),
        ),
        Text(
          isApplied ? 'Kategori terpilih' : 'Ketuk untuk pilih ($sourceLabel)',
          style: TextStyle(fontSize: 12, color: p.textMuted),
        ),
      ],
    );
  }
}
