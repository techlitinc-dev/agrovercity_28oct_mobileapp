// ==========================================================================
// SHARED MEDIA PICKERS (2026-12-19 user decision — every photo/document
// upload across all personas offers the right two options):
// - pickImageWithSource: "Take Photo" (opens the mobile system camera,
//   permission handled) + "Choose from gallery" — for IMAGE features
//   (produce lots, diary, land, equipment, business, ad banners…).
// - pickDocumentFile: file_picker PDF/JPG/PNG — for DOCUMENT features
//   (land records, document vault).
// Reference behavior extracted from AiCropScannerPage.
// ==========================================================================

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:image_picker/image_picker.dart';
import 'package:permission_handler/permission_handler.dart' as ph;

import '../screens/farmer/farmer_page_common.dart';

String _t(String lang, String en, String hi, String mr) => trLang(lang, en, hi, mr);

/// Camera/Gallery chooser bottom sheet — returns the picked [ImageSource]
/// or null when cancelled.
Future<ImageSource?> showMediaSourceSheet(BuildContext context,
    {String lang = 'en'}) {
  return showModalBottomSheet<ImageSource>(
    context: context,
    shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18))),
    builder: (ctx) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ListTile(
            leading: const Icon(Icons.photo_camera_outlined),
            title: Text(_t(lang, 'Take Photo', 'फोटो खींचें', 'फोटो काढा'),
                style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w600)),
            onTap: () => Navigator.pop(ctx, ImageSource.camera),
          ),
          ListTile(
            leading: const Icon(Icons.photo_library_outlined),
            title: Text(_t(lang, 'Choose from gallery', 'गैलरी से चुनें', 'गॅलरीतून निवडा'),
                style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w600)),
            onTap: () => Navigator.pop(ctx, ImageSource.gallery),
          ),
        ],
      ),
    ),
  );
}

/// Full image-pick flow: chooser → camera permission (when Camera) →
/// ImagePicker. Returns null on cancel/denial (a permission toast is shown
/// on denial). [mounted] guards the caller's context via [context].
Future<XFile?> pickImageWithSource(
  BuildContext context, {
  String lang = 'en',
  int maxWidth = 1600,
  int maxHeight = 1600,
  int imageQuality = 85,
}) async {
  final source = await showMediaSourceSheet(context, lang: lang);
  if (source == null || !context.mounted) return null;
  if (source == ImageSource.camera && !kIsWeb) {
    final status = await ph.Permission.camera.request();
    if (!status.isGranted) {
      if (context.mounted) {
        farmerToast(
          context,
          status.isPermanentlyDenied
              ? _t(lang, 'Camera permission is blocked — enable it in Settings → Permissions & Privacy.',
                  'कैमरा अनुमति अवरुद्ध है — सेटिंग्स → Permissions & Privacy में सक्षम करें।',
                  'कॅमेरा परवानगी अवरुद्ध आहे — सेटिंग्ज → Permissions & Privacy मध्ये सक्षम करा.')
              : _t(lang, 'Camera permission is required to take a photo.',
                  'फोटो खींचने के लिए कैमरा अनुमति आवश्यक है।', 'फोटो काढण्यासाठी कॅमेरा परवानगी आवश्यक आहे.'),
          Colors.red.shade700,
        );
      }
      return null;
    }
  }
  return ImagePicker().pickImage(
    source: source,
    maxWidth: maxWidth.toDouble(),
    maxHeight: maxHeight.toDouble(),
    imageQuality: imageQuality,
  );
}

/// Document picker (file_picker) for DOCUMENT features — PDFs and images.
/// Returns null on cancel; [bytes] are read via [PlatformFile.xFile] so it
/// works identically on web and mobile (never touches dart:io paths).
Future<PlatformFile?> pickDocumentFile({
  List<String> allowedExtensions = const ['pdf', 'jpg', 'jpeg', 'png'],
}) async {
  try {
    final files = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: allowedExtensions,
    );
    if (files.isEmpty) return null;
    return files.first;
  } catch (_) {
    return null;
  }
}

/// Bytes + size for a picked document (convenience wrapper around xFile).
Future<List<int>?> readPickedBytes(PlatformFile file) => file.xFile.readAsBytes();
