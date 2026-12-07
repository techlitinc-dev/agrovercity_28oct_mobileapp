/// Stub for non-web platforms — downloading is handled by the OS share
/// sheet in a future pass; returns false so callers can show a fallback.
bool downloadTextFile(String filename, String content) => false;

/// Stub for non-web platforms — see [downloadTextFile].
bool downloadBytes(String filename, List<int> bytes,
        {String mimeType = 'application/octet-stream'}) =>
    false;
