// ==========================================================================
// SHARED APP-PERMISSION METADATA
// Single source of truth for the app's runtime permissions (Camera, Photos &
// Files, Location, Microphone). Used by:
//   - PermissionsSettingsPage  (settings > Permissions & Privacy)
// Permissions are requested by the OS at the moment a feature needs them
// (in-context, e.g. "Take Photo" in the AI scanner); there is no upfront
// onboarding prompt. Keep titles/purposes in sync with the website's
// site-permissions panel.
// ==========================================================================

import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart' as ph;

class AppPermissionItem {
  final String key;
  final IconData icon;
  final Color color;
  final String titleEn;
  final String purposeEn;
  final ph.Permission mobile;
  const AppPermissionItem({
    required this.key,
    required this.icon,
    required this.color,
    required this.titleEn,
    required this.purposeEn,
    required this.mobile,
  });
}

/// Display order is fixed: camera, photos, location, microphone.
final List<AppPermissionItem> kAppPermissions = [
  AppPermissionItem(
    key: 'camera',
    icon: Icons.photo_camera_outlined,
    color: const Color(0xFF1D4ED8),
    titleEn: 'Camera',
    purposeEn: 'AI Crop Scanner, AI Crop Doctor, KYC & document captures',
    mobile: ph.Permission.camera,
  ),
  AppPermissionItem(
    key: 'photos',
    icon: Icons.photo_library_outlined,
    color: const Color(0xFF7B1FA2),
    titleEn: 'Photos & Files',
    purposeEn: 'Document vault, product photos, profile photo',
    mobile: ph.Permission.photos,
  ),
  AppPermissionItem(
    key: 'location',
    icon: Icons.location_on_outlined,
    color: const Color(0xFF0288D1),
    titleEn: 'Location',
    purposeEn: 'Nearby mandi rates, weather, transport check-in',
    mobile: ph.Permission.locationWhenInUse,
  ),
  AppPermissionItem(
    key: 'microphone',
    icon: Icons.mic_none_rounded,
    color: const Color(0xFFB45309),
    titleEn: 'Microphone',
    purposeEn: 'Voice search and the AI assistant',
    mobile: ph.Permission.microphone,
  ),
];

String permissionPurposeHi(String key) {
  switch (key) {
    case 'camera':
      return 'AI क्रॉप स्कैनर, AI क्रॉप डॉक्टर, KYC व दस्तावेज़ कैप्चर';
    case 'photos':
      return 'दस्तावेज़ वॉल्ट, प्रोडक्ट फोटो, प्रोफाइल फोटो';
    case 'location':
      return 'नज़दीकी मंडी भाव, मौसम, ट्रांसपोर्ट चेक-इन';
    default:
      return 'वॉयस सर्च और AI सहायक';
  }
}

String permissionPurposeMr(String key) {
  switch (key) {
    case 'camera':
      return 'AI क्रॉप स्कॅनर, AI क्रॉप डॉक्टर, KYC व दस्तऐवज कॅप्चर';
    case 'photos':
      return 'दस्तऐवज व्हॉल्ट, प्रोडक्ट फोटो, प्रोफाइल फोटो';
    case 'location':
      return 'जवळचे बाजार भाव, हवामान, ट्रास्पोर्ट चेक-इन';
    default:
      return 'व्हॉइस शोध आणि AI सहाय्यक';
  }
}

/// Feature hint used by the web "Try it" probe (browsers only prompt on use).
String permissionWebFeatureHint(String lang, String key) {
  switch (key) {
    case 'camera':
      return tr(lang, 'the AI Crop Scanner', 'AI क्रॉप स्कैनर', 'AI क्रॉप स्कॅनर');
    case 'photos':
      return tr(lang, 'uploading a photo or document', 'फोटो या दस्तावेज़ अपलोड', 'फोटो किंवा दस्तऐवज अपलोड');
    case 'location':
      return tr(lang, 'nearby mandi rates or check-in', 'नज़दीकी मंडी भाव या चेक-इन', 'जवळचे बाजार भाव किंवा चेक-इन');
    default:
      return tr(lang, 'voice search', 'वॉयस सर्च', 'व्हॉइस शोध');
  }
}

// Local trLang alias so this library has no dependency on the farmer module.
String tr(String lang, String en, String hi, String mr) =>
    lang == 'mr' ? mr : (lang == 'hi' ? hi : en);
