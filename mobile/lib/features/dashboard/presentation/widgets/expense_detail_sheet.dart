import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/network/api_client.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/formatters.dart';
import '../../../expenses/presentation/edit_expense_sheet.dart';
import '../../domain/models.dart';
import '../dashboard_providers.dart';

Future<void> showExpenseDetailSheet(
  BuildContext context,
  ExpenseModel expense,
) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (_) => _ExpenseDetailSheetContent(expense: expense),
  );
}

class _ExpenseDetailSheetContent extends ConsumerStatefulWidget {
  const _ExpenseDetailSheetContent({required this.expense});

  final ExpenseModel expense;

  @override
  ConsumerState<_ExpenseDetailSheetContent> createState() =>
      _ExpenseDetailSheetContentState();
}

class _ExpenseDetailSheetContentState
    extends ConsumerState<_ExpenseDetailSheetContent> {
  bool _isDeleting = false;
  bool _isDeletingReceipt = false;

  Future<void> _confirmDeleteReceipt() async {
    final p = context.ledger;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Hapus Foto Struk'),
          content: const Text(
            'Foto struk pada pengeluaran ini akan dihapus secara permanen.',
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

    if (confirmed != true || !mounted) return;

    setState(() => _isDeletingReceipt = true);
    try {
      await ref
          .read(financeRepositoryProvider)
          .deleteReceipt(widget.expense.id);
      invalidateFinanceQueries(ref);
      if (!mounted) return;
      Navigator.of(context).pop();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('Foto struk berhasil dihapus.'),
          backgroundColor: p.incomeStrong,
        ),
      );
    } on ApiException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message), backgroundColor: p.expense),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Gagal menghapus struk: $e'),
          backgroundColor: p.expense,
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _isDeletingReceipt = false);
      }
    }
  }

  Future<void> _confirmDelete() async {
    final p = context.ledger;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Hapus Pengeluaran'),
          content: const Text(
            'Apakah Anda yakin ingin menghapus pengeluaran ini? Saldo allowance akan dikembalikan.',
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

    if (confirmed != true || !mounted) return;

    setState(() => _isDeleting = true);
    try {
      await ref
          .read(financeRepositoryProvider)
          .deleteExpense(widget.expense.id);
      invalidateFinanceQueries(ref);
      if (!mounted) return;
      Navigator.of(context).pop();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('Pengeluaran dihapus dan saldo dikembalikan.'),
          backgroundColor: p.incomeStrong,
        ),
      );
    } on ApiException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message), backgroundColor: p.expense),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Gagal menghapus pengeluaran: $e'),
          backgroundColor: p.expense,
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _isDeleting = false);
      }
    }
  }

  void _openReceiptZoom(String url) {
    showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return Dialog(
          backgroundColor: Colors.black,
          insetPadding: const EdgeInsets.all(12),
          child: Stack(
            children: [
              InteractiveViewer(
                child: Image.network(url, fit: BoxFit.contain),
              ),
              Positioned(
                top: 8,
                right: 8,
                child: CircleAvatar(
                  backgroundColor: Colors.black54,
                  child: IconButton(
                    onPressed: () => Navigator.of(dialogContext).pop(),
                    icon: const Icon(Icons.close_rounded, color: Colors.white),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = context.ledger;
    final expense = widget.expense;
    final categoryColor = getCategoryColor(expense.category);

    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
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
            const SizedBox(height: 18),
            Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: categoryColor.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Icon(
                    getCategoryIcon(expense.category),
                    color: categoryColor,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        expense.description.isNotEmpty
                            ? expense.description
                            : 'Tidak ada deskripsi',
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w700,
                          color: p.text,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${expense.category} · ${formatDateId(expense.date)}',
                        style: TextStyle(
                          color: p.textMuted,
                          fontSize: 13,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: p.surfaceSubtle,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Nominal Pengeluaran',
                    style: TextStyle(color: p.textMuted),
                  ),
                  Text(
                    '-${formatRupiah(expense.amount)}',
                    style: AppTheme.tabularNumber.copyWith(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      color: p.expenseStrong,
                    ),
                  ),
                ],
              ),
            ),
            if (expense.receiptUrl != null) ...[
              const SizedBox(height: 14),
              GestureDetector(
                onTap: () => _openReceiptZoom(expense.receiptUrl!),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(14),
                  child: Stack(
                    alignment: Alignment.bottomRight,
                    children: [
                      Image.network(
                        expense.receiptUrl!,
                        height: 170,
                        width: double.infinity,
                        fit: BoxFit.cover,
                        errorBuilder: (_, _, _) => Container(
                          height: 80,
                          alignment: Alignment.center,
                          color: p.surfaceSubtle,
                          child: Text(
                            'Gagal memuat gambar struk',
                            style: TextStyle(color: p.textMuted),
                          ),
                        ),
                      ),
                      Container(
                        margin: const EdgeInsets.all(8),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.black54,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: const Text(
                          'Ketuk untuk perbesar',
                          style: TextStyle(fontSize: 11, color: Colors.white),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              if (expense.receiptPublicId != null) ...[
                const SizedBox(height: 6),
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton.icon(
                    onPressed: (_isDeleting || _isDeletingReceipt)
                        ? null
                        : _confirmDeleteReceipt,
                    icon: _isDeletingReceipt
                        ? const SizedBox(
                            width: 14,
                            height: 14,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : Icon(
                            Icons.delete_sweep_outlined,
                            size: 18,
                            color: p.expenseStrong,
                          ),
                    label: Text(
                      'Hapus Struk',
                      style: TextStyle(color: p.expenseStrong),
                    ),
                  ),
                ),
              ],
            ],
            const SizedBox(height: 18),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _isDeleting
                        ? null
                        : () async {
                            final navigator = Navigator.of(context);
                            navigator.pop();
                            await showEditExpenseSheet(
                              navigator.context,
                              expense,
                            );
                          },
                    icon: const Icon(Icons.edit_rounded, size: 18),
                    label: const Text('Edit'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: _isDeleting ? null : _confirmDelete,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: p.expense,
                      minimumSize: const Size.fromHeight(46),
                    ),
                    icon: _isDeleting
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Icon(Icons.delete_outline_rounded, size: 18),
                    label: const Text('Hapus'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
