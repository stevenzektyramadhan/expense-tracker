import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../../../../core/theme/app_theme.dart';

class PickedReceiptFile {
  const PickedReceiptFile({
    required this.bytes,
    required this.filename,
  });

  final Uint8List bytes;
  final String filename;
}

/// Shows a bottom sheet to choose Gallery or Camera and returns validated image bytes (<= 5MB).
Future<PickedReceiptFile?> pickReceiptImage(
  BuildContext context, {
  ImagePicker? picker,
}) async {
  final p = context.ledger;
  final source = await showModalBottomSheet<ImageSource>(
    context: context,
    builder: (sheetContext) {
      return SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.photo_library_rounded),
              title: const Text('Pilih dari Galeri'),
              onTap: () => Navigator.of(sheetContext).pop(ImageSource.gallery),
            ),
            ListTile(
              leading: const Icon(Icons.camera_alt_rounded),
              title: const Text('Ambil Foto dengan Kamera'),
              onTap: () => Navigator.of(sheetContext).pop(ImageSource.camera),
            ),
          ],
        ),
      );
    },
  );

  if (source == null || !context.mounted) return null;

  try {
    final imagePicker = picker ?? ImagePicker();
    final picked = await imagePicker.pickImage(
      source: source,
      maxWidth: 1600,
      maxHeight: 1600,
      imageQuality: 82,
    );
    if (picked == null) return null;

    final bytes = await picked.readAsBytes();
    if (!context.mounted) return null;

    if (bytes.lengthInBytes > 5 * 1024 * 1024) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('Ukuran gambar maksimal 5MB.'),
          backgroundColor: p.expense,
        ),
      );
      return null;
    }

    return PickedReceiptFile(bytes: bytes, filename: picked.name);
  } catch (e) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Gagal mengambil gambar: $e'),
          backgroundColor: p.expense,
        ),
      );
    }
    return null;
  }
}
