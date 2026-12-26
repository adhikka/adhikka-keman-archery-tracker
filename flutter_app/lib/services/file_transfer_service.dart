import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

/// Layanan ekspor/impor file aman untuk Android (SAF + Share Sheet).
/// Tidak memerlukan izin legacy WRITE_EXTERNAL_STORAGE.
class FileTransferService {
  const FileTransferService();

  Future<void> shareTextFile({
    required String content,
    required String filename,
    required String mimeType,
    String? subject,
  }) async {
    final tempDir = await getTemporaryDirectory();
    final file = File('${tempDir.path}/$filename');
    await file.writeAsString(content, encoding: utf8, flush: true);

    await SharePlus.instance.share(
      ShareParams(
        files: <XFile>[XFile(file.path, mimeType: mimeType, name: filename)],
        subject: subject ?? filename,
      ),
    );
  }

  Future<String?> pickCsvContent() async {
    final picked = await FilePicker.pickFile(
      dialogTitle: 'Pilih file CSV log panahan',
      type: FileType.custom,
      allowedExtensions: const <String>['csv'],
    );
    if (picked == null) {
      return null;
    }
    final bytes = await picked.readAsBytes();
    return utf8.decode(bytes, allowMalformed: true);
  }
}
