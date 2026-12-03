/// Cross-platform text-file download. On web the content is saved via a
/// Blob anchor; on other platforms this is a no-op returning false.
library;

export 'file_download_stub.dart' if (dart.library.html) 'file_download_web.dart';
