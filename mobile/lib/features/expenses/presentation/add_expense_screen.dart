import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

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
  });

  final VoidCallback onSuccessNavigateHome;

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
  bool _isSubmitting = false;

  @override
  void dispose() {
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

    final p = context.ledger;
    final amount = parseRupiahInput(_amountController.text);
    final category = _selectedCategory == 'Lainnya' &&
            _customCategoryController.text.trim().isNotEmpty
        ? _customCategoryController.text.trim()
        : _selectedCategory;

    setState(() {
      _isSubmitting = true;
      _statusMessage =
          _receiptBytes != null ? 'Mengupload struk...' : 'Menyimpan pengeluaran...';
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
          setState(() => _statusMessage = 'Menyimpan pengeluaran...');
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
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('Pengeluaran berhasil ditambahkan!'),
          backgroundColor: p.incomeStrong,
        ),
      );
      widget.onSuccessNavigateHome();
    } on ApiException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.message),
          backgroundColor: p.expense,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Gagal menyimpan pengeluaran: $e'),
          backgroundColor: p.expense,
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          _isSubmitting = false;
          _statusMessage = null;
        });
      }
    }
  }

  List<String> _computeFrequentCategories(List<dynamic> expenses) {
    final counts = <String, int>{};
    for (final e in expenses) {
      final cat = (e.category as String).trim();
      if (defaultExpenseCategories.contains(cat)) {
        counts[cat] = (counts[cat] ?? 0) + 1;
      }
    }
    if (counts.isEmpty) {
      return defaultExpenseCategories.take(4).toList();
    }
    final sorted = counts.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    return sorted.take(4).map((e) => e.key).toList();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.ledger;
    final dashboardData = ref.watch(dashboardDataProvider).asData?.value;
    final hasAllowance = dashboardData?.allowance != null;
    final frequentCategories = _computeFrequentCategories(
      dashboardData?.expenses ?? const [],
    );

    return Form(
      key: _formKey,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Tambah Pengeluaran',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w700,
                color: p.text,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              'Catat pengeluaran baru Anda dengan cepat',
              style: TextStyle(color: p.textMuted, fontSize: 13),
            ),
            if (dashboardData != null && !hasAllowance) ...[
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 12,
                ),
                decoration: BoxDecoration(
                  color: p.warningSoft,
                  borderRadius: BorderRadius.circular(14),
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
            const SizedBox(height: 14),
            _SectionCard(
              label: 'Jumlah Pengeluaran *',
              child: TextFormField(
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
            ),
            const SizedBox(height: 12),
            _SectionCard(
              label: 'Kategori *',
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  DropdownButtonFormField<String>(
                    initialValue: _selectedCategory,
                    dropdownColor: p.surface,
                    items: defaultExpenseCategories
                        .map(
                          (cat) =>
                              DropdownMenuItem(value: cat, child: Text(cat)),
                        )
                        .toList(),
                    onChanged: _isSubmitting
                        ? null
                        : (value) {
                            if (value != null) {
                              setState(() => _selectedCategory = value);
                            }
                          },
                  ),
                  const SizedBox(height: 10),
                  Text(
                    'Sering digunakan',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: p.textMuted,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: frequentCategories.map((cat) {
                      final isSelected = _selectedCategory == cat;
                      return ChoiceChip(
                        label: Text(cat),
                        selected: isSelected,
                        showCheckmark: false,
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
                            : (_) => setState(() => _selectedCategory = cat),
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
            const SizedBox(height: 12),
            _SectionCard(
              label: 'Tanggal *',
              child: InkWell(
                onTap: _isSubmitting ? null : _pickDate,
                borderRadius: BorderRadius.circular(12),
                child: InputDecorator(
                  decoration: const InputDecoration(
                    suffixIcon: Icon(Icons.calendar_today_rounded, size: 18),
                  ),
                  child: Text(formatDateId(_selectedDate)),
                ),
              ),
            ),
            const SizedBox(height: 12),
            _SectionCard(
              label: 'Deskripsi',
              child: TextFormField(
                controller: _descriptionController,
                maxLines: 2,
                decoration: const InputDecoration(
                  hintText: 'Masukkan deskripsi pengeluaran (opsional)',
                ),
              ),
            ),
            const SizedBox(height: 12),
            _SectionCard(
              label: 'Upload Struk (Opsional)',
              child: _receiptBytes == null
                  ? InkWell(
                      onTap: _isSubmitting ? null : _showReceiptSourceSheet,
                      borderRadius: BorderRadius.circular(12),
                      child: Container(
                        padding: const EdgeInsets.symmetric(vertical: 18),
                        decoration: BoxDecoration(
                          color: p.surfaceSubtle,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: p.border),
                        ),
                        child: Column(
                          children: [
                            Icon(
                              Icons.receipt_long_rounded,
                              size: 28,
                              color: p.textMuted,
                            ),
                            const SizedBox(height: 6),
                            Text(
                              'Pilih foto struk (Galeri / Kamera)',
                              style: TextStyle(
                                color: p.textMuted,
                                fontSize: 12,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ],
                        ),
                      ),
                    )
                  : Stack(
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(12),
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
                            backgroundColor: Colors.black87,
                            child: IconButton(
                              onPressed: _isSubmitting
                                  ? null
                                  : () => setState(() {
                                        _receiptBytes = null;
                                        _receiptFilename = null;
                                      }),
                              icon: const Icon(
                                Icons.close_rounded,
                                color: Colors.white,
                                size: 18,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
            ),
            const SizedBox(height: 18),
            ElevatedButton(
              onPressed: _isSubmitting ? null : _submit,
              child: _isSubmitting
                  ? Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Text(_statusMessage ?? 'Menyimpan...'),
                      ],
                    )
                  : const Text('Simpan Pengeluaran'),
            ),
          ],
        ),
      ),
    );
  }
}

class _SectionCard extends StatelessWidget {
  const _SectionCard({required this.label, required this.child});

  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final p = context.ledger;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: p.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(
              color: p.textMuted,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 8),
          child,
        ],
      ),
    );
  }
}
