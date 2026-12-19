/// Mobile/desktop implementation of file downloads (non-web platforms).
///
/// The server serves files as bytes; to land them in a place the user can
/// actually find (Downloads), we write to a temp file and hand it to the OS
/// "Save to" dialog (flutter_file_dialog). The returned value is the saved
/// location (content:// URI on Android / absolute path elsewhere), or null
/// when the user cancels or the save fails — callers toast accordingly.
library;

import 'dart:io';

import 'package:flutter_file_dialog/flutter_file_dialog.dart';
import 'package:path_provider/path_provider.dart';

Future<String?> saveTextFileToDownloads(String filename, String content) =>
    saveBytesToDownloads(filename, content.codeUnits,
        mimeType: 'text/plain');

/// Saves [bytes] as [filename] into the user's Downloads (native save
/// dialog). Returns the saved location, or null on cancel/failure.
Future<String?> saveBytesToDownloads(String filename, List<int> bytes,
    {String mimeType = 'application/octet-stream'}) async {
  File? tmp;
  try {
    final dir = await getTemporaryDirectory();
    tmp = File('${dir.path}/$filename');
    await tmp.writeAsBytes(bytes, flush: true);
    final savedPath = await FlutterFileDialog.saveFile(
      params: SaveFileDialogParams(
        sourceFilePath: tmp.path,
        mimeTypesFilter: [mimeType],
        localOnly: false,
      ),
    );
    return savedPath;
  } catch (_) {
    return null;
  } finally {
    try {
      tmp?.delete();
    } catch (_) {}
  }
}
