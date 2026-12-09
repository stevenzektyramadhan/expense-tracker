import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_client.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../dashboard/domain/models.dart';
import '../../dashboard/presentation/dashboard_providers.dart';
import 'widgets/receipt_picker_helper.dart';

Future<bool> showEditExpenseSheet(
  BuildContext context,
  ExpenseModel expense,
) async {
  final result = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    builder: (_) => _EditExpenseSheet(expense: expense),
  );
  return result ?? false;
}

class _EditExpenseSheet extends ConsumerStatefulWidget {
  const _EditExpenseSheet({required this.expense});

  final ExpenseModel expense;

  @override
  ConsumerState<_EditExpenseSheet> createState() => _EditExpenseSheetState();
}

class _EditExpenseSheetState extends ConsumerState<_EditExpenseSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _amountController;
  late final TextEditingController _descriptionController;
  late final TextEditingController _customCategoryController;
  late String _selectedCategory;
  late DateTime _selectedDate;
  Uint8List? _newReceiptBytes;
  String? _newReceiptFilename;
  bool _isSaving = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _amountController = TextEditingController(
      text: formatRupiah(widget.expense.amount, withPrefix: false),
    );
    _descriptionController = TextEditingController(
      text: widget.expense.description,
    );
    _selectedDate = widget.expense.date.toLocal();

    if (defaultExpenseCategories.contains(widget.expense.category)) {
      _selectedCategory = widget.expense.category;
      _customCategoryController = TextEditingController();
    } else {
      _selectedCategory = 'Lainnya';
      _customCategoryController = TextEditingController(
        text: widget.expense.category,
      );
    }
  }

  @override
  void dispose() {
    _amountController.dispose();
    _descriptionController.dispose();
    _customCategoryController.dispose();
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

  Future<void> _pickNewReceipt() async {
    final picked = await pickReceiptImage(context);
    if (picked == null || !mounted) return;
    setState(() {
      _newReceiptBytes = picked.bytes;
      _newReceiptFilename = picked.filename;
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
      _isSaving = true;
      _errorMessage = null;
    });

    try {
      final repo = ref.read(financeRepositoryProvider);
      String? receiptPublicId;
      if (_newReceiptBytes != null) {
        final uploaded = await repo.uploadReceipt(
          bytes: _newReceiptBytes!,
          filename: _newReceiptFilename ?? 'receipt.jpg',
        );
        receiptPublicId = uploaded.publicId;
      }

      await repo.updateExpense(
        id: widget.expense.id,
        amount: amount,
        category: category,
        date: _selectedDate,
        description: _descriptionController.text,
        receiptPublicId: receiptPublicId,
      );
      invalidateFinanceQueries(ref);
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _errorMessage = e.message);
    } catch (e) {
      if (!mounted) return;
      setState(() => _errorMessage = 'Gagal memperbarui pengeluaran: $e');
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
      padding: EdgeInsets.fromLTRB(20, 4, 20, 24 + bottomInset),
      child: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Edit Pengeluaran',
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
              ),
              validator: (value) {
                if (parseRupiahInput(value ?? '') <= 0) {
                  return 'Nominal harus lebih dari 0.';
                }
                return null;
              },
            ),
            const SizedBox(height: 14),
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
              children: defaultExpenseCategories.map((cat) {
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
                  onSelected: _isSaving
                      ? null
                      : (_) => setState(() => _selectedCategory = cat),
                );
              }).toList(),
            ),
            if (_selectedCategory == 'Lainnya') ...[
              const SizedBox(height: 12),
              TextFormField(
                controller: _customCategoryController,
                decoration: const InputDecoration(
                  labelText: 'Kategori Custom',
                ),
              ),
            ],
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
              controller: _descriptionController,
              maxLines: 2,
              decoration: const InputDecoration(labelText: 'Deskripsi'),
            ),
            const SizedBox(height: 14),
            OutlinedButton.icon(
              onPressed: _isSaving ? null : _pickNewReceipt,
              icon: const Icon(Icons.receipt_long_rounded, size: 18),
              label: Text(
                _newReceiptBytes != null
                    ? 'Struk baru dipilih (${_newReceiptFilename ?? 'gambar'})'
                    : (widget.expense.receiptUrl != null
                          ? 'Ganti Foto Struk'
                          : 'Tambah Foto Struk'),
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
              onPressed: _isSaving ? null : _submit,
              child: _isSaving
                  ? SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.2,
                        color: p.onPrimary,
                      ),
                    )
                  : const Text('Simpan Perubahan'),
            ),
          ],
        ),
      ),
    );
  }
}
