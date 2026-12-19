/// Server upload cap guard (live-verified 2026-12-19):
/// `POST /v1/uploads` and `POST /v1/vault/documents` both reject files over
/// 5 MB (400 "file exceeds 5 MB" / 413 FILE_TOO_LARGE). This helper keeps
/// every upload under the cap *before* the request leaves the app:
///
///  - bytes already under the cap are returned unchanged;
///  - oversized images are re-encoded smaller (pure Flutter codecs, no
///    native deps) until they fit — the result is PNG, so the filename in
///    the returned record switches to `.png` to match the magic bytes;
///  - anything else oversized (PDFs etc.) is returned unchanged — callers
///    pre-check [isOversizedNonImage] and show a friendly trilingual
///    "choose a file under 5 MB" message instead of a raw server error.
library;

import 'dart:typed_data';
import 'dart:ui' as ui;

/// ~4.75 MB working cap — comfortable margin under the server's 5 MB limit.
const int uploadCapBytes = 4 * 1024 * 1024 + 768 * 1024;

/// True when [filename] is not an image (cannot be shrunk) and [size] breaks
/// the cap — callers reject these with a clear message before uploading.
bool isOversizedNonImage(int size, String filename) {
  if (size <= uploadCapBytes) return false;
  final ext =
      filename.contains('.') ? filename.split('.').last.toLowerCase() : '';
  const imageExts = {'jpg', 'jpeg', 'png', 'webp', 'heic', 'bmp'};
  return !imageExts.contains(ext);
}

Future<({Uint8List bytes, String filename})> prepareUploadBytes(
    Uint8List bytes, String filename) async {
  if (bytes.length <= uploadCapBytes) return (bytes: bytes, filename: filename);
  var width = 1600;
  while (width >= 480) {
    final shrunk = await _reencodePng(bytes, targetWidth: width);
    if (shrunk != null && shrunk.length <= uploadCapBytes) {
      final pngName = filename.contains('.')
          ? '${filename.split('.').first}.png'
          : '$filename.png';
      return (bytes: shrunk, filename: pngName);
    }
    width -= 280;
  }
  return (bytes: bytes, filename: filename);
}

Future<Uint8List?> _reencodePng(Uint8List bytes,
    {required int targetWidth}) async {
  try {
    final codec =
        await ui.instantiateImageCodec(bytes, targetWidth: targetWidth);
    final frame = await codec.getNextFrame();
    final img = frame.image;
    final pictureRecorder = ui.PictureRecorder();
    final canvas = ui.Canvas(pictureRecorder);
    canvas.drawImage(img, ui.Offset.zero, ui.Paint());
    final picture = pictureRecorder.endRecording();
    final raster = await picture.toImage(img.width, img.height);
    final data = await raster.toByteData(format: ui.ImageByteFormat.png);
    img.dispose();
    raster.dispose();
    picture.dispose();
    if (data == null) return null;
    return data.buffer.asUint8List();
  } catch (_) {
    return null;
  }
}
