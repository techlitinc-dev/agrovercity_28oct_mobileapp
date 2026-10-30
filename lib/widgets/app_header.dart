import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../theme/app_colors.dart';

class AppHeader extends StatelessWidget {
  final String selectedLanguage;
  final ValueChanged<String> onLanguageChanged;

  const AppHeader({
    super.key,
    required this.selectedLanguage,
    required this.onLanguageChanged,
  });

  String _getLanguageLabel(String code) {
    switch (code) {
      case 'mr':
        return 'मराठी';
      case 'hi':
        return 'हिन्दी';
      case 'en':
      default:
        return 'English';
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 12.0),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          // Logo & Title
          Row(
            children: [
              Container(
                width: 50,
                height: 50,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(12),
                  boxShadow: [
                    BoxShadow(
                      color: AppColors.primaryGreen.withValues(alpha: 0.12),
                      blurRadius: 8,
                      offset: const Offset(0, 3),
                    ),
                  ],
                ),
                clipBehavior: Clip.antiAlias,
                child: Image.asset(
                  'assets/images/app_logo_emblem.png',
                  fit: BoxFit.cover,
                  errorBuilder: (context, error, stackTrace) => Container(
                    color: AppColors.primaryGreen,
                    child: const Icon(Icons.eco, color: Colors.white, size: 28),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'AGROVERCITY',
                    style: GoogleFonts.inter(
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.5,
                      color: AppColors.primaryDarkGreen,
                    ),
                  ),
                  const SizedBox(height: 1),
                  Text(
                    'कृषि डिजिटल सेतु',
                    style: GoogleFonts.notoSansDevanagari(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: AppColors.primaryGreen,
                    ),
                  ),
                ],
              ),
            ],
          ),

          // Language Selector Dropdown Pill
          PopupMenuButton<String>(
            initialValue: selectedLanguage,
            onSelected: onLanguageChanged,
            offset: const Offset(0, 40),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
            elevation: 4,
            itemBuilder: (context) => [
              PopupMenuItem(
                value: 'mr',
                child: Row(
                  children: [
                    Icon(
                      Icons.check,
                      size: 18,
                      color: selectedLanguage == 'mr'
                          ? AppColors.primaryGreen
                          : Colors.transparent,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      'मराठी (Marathi)',
                      style: GoogleFonts.notoSansDevanagari(
                        fontWeight: selectedLanguage == 'mr'
                            ? FontWeight.bold
                            : FontWeight.normal,
                      ),
                    ),
                  ],
                ),
              ),
              PopupMenuItem(
                value: 'hi',
                child: Row(
                  children: [
                    Icon(
                      Icons.check,
                      size: 18,
                      color: selectedLanguage == 'hi'
                          ? AppColors.primaryGreen
                          : Colors.transparent,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      'हिन्दी (Hindi)',
                      style: GoogleFonts.notoSansDevanagari(
                        fontWeight: selectedLanguage == 'hi'
                            ? FontWeight.bold
                            : FontWeight.normal,
                      ),
                    ),
                  ],
                ),
              ),
              PopupMenuItem(
                value: 'en',
                child: Row(
                  children: [
                    Icon(
                      Icons.check,
                      size: 18,
                      color: selectedLanguage == 'en'
                          ? AppColors.primaryGreen
                          : Colors.transparent,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      'English',
                      style: GoogleFonts.inter(
                        fontWeight: selectedLanguage == 'en'
                            ? FontWeight.bold
                            : FontWeight.normal,
                      ),
                    ),
                  ],
                ),
              ),
            ],
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(24),
                border: Border.all(color: const Color(0xFFD0E3D7), width: 1),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.03),
                    blurRadius: 4,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.language,
                    size: 19,
                    color: AppColors.primaryDarkGreen,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    _getLanguageLabel(selectedLanguage),
                    style: GoogleFonts.notoSansDevanagari(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: AppColors.primaryDarkGreen,
                    ),
                  ),
                  const SizedBox(width: 4),
                  const Icon(
                    Icons.keyboard_arrow_down_rounded,
                    size: 18,
                    color: AppColors.primaryDarkGreen,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
