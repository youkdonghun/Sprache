import 'dart:convert';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';

/// Saves the same complete archive used by Settings to a user-selected file.
Future<String?> saveFullBackupFile(Map<String, Object?> archive) {
  final content = const JsonEncoder.withIndent('  ').convert(archive);
  final date = DateTime.now();
  final stamp =
      '${date.year.toString().padLeft(4, '0')}'
      '${date.month.toString().padLeft(2, '0')}'
      '${date.day.toString().padLeft(2, '0')}';
  return FilePicker.platform.saveFile(
    dialogTitle: 'Sprache 학습 데이터 저장',
    fileName: 'sprache-backup-$stamp.json',
    type: FileType.custom,
    allowedExtensions: const ['json'],
    bytes: Uint8List.fromList(utf8.encode(content)),
    lockParentWindow: true,
  );
}
