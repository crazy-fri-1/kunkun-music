import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';

/// 目录选择与文件导出统一入口。
class PlatformFileDialog {
  const PlatformFileDialog._();

  static Future<String?> pickDirectory({String? dialogTitle}) {
    return FilePicker.getDirectoryPath(dialogTitle: dialogTitle);
  }

  static Future<String?> saveFile({
    required String fileName,
    required Uint8List bytes,
    String mimeType = 'application/octet-stream',
    String? dialogTitle,
  }) async {
    final uri = await FilePicker.saveFile(
      fileName: fileName,
      bytes: bytes,
      mimeType: mimeType,
      dialogTitle: dialogTitle,
    );
    return uri?.toString();
  }
}
