import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../models/user_model.dart';
import '../services/storage_service.dart';
import '../widgets/agrovercity_menu_sheet.dart';

/// Full screen view of the Agrovercity Menu exactly reflecting `images_reference/menu/menu.png`
/// with the dark green branded header at the top and the interactive 14-tool menu sheet sliding up.
class MenuScreen extends StatefulWidget {
  final UserModel? user;
  final String initialSelectedId;

  const MenuScreen({
    super.key,
    this.user,
    this.initialSelectedId = 'shopping_mall',
  });

  @override
  State<MenuScreen> createState() => _MenuScreenState();
}

class _MenuScreenState extends State<MenuScreen> {
  String _selectedLanguage = 'en';

  @override
  void initState() {
    super.initState();
    // Start from the app's saved language so the sheet labels match the
    // rest of the app (2026-12-18 — previously the toggle was dead: it
    // never reached the sheet, which always fell back to its own default).
    StorageService.getLanguage().then((lang) {
      if (mounted) setState(() => _selectedLanguage = lang);
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0F3E22), // Deep forest green header background
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            // Top App Bar as shown in `menu.png` reference image:
            // [Agrovercity Emblem] AGROVERCITY                   language
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 12.0),
              child: Row(
                children: [
                  // Logo Emblem in rounded square
                  Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.25),
                        width: 1,
                      ),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: Image.asset(
                      'assets/images/app_logo_emblem.png',
                      fit: BoxFit.contain,
                      errorBuilder: (context, error, stackTrace) => const Icon(
                        Icons.eco_rounded,
                        color: Colors.white,
                        size: 26,
                      ),
                    ),
                  ),

                  const SizedBox(width: 10),

                  // Brand Title
                  Text(
                    'AGROVERCITY',
                    style: GoogleFonts.inter(
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                      color: Colors.white,
                      letterSpacing: 0.5,
                    ),
                  ),

                  const Spacer(),

                  // "language" text toggle
                  GestureDetector(
                    onTap: _toggleLanguage,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      child: Text(
                        'language',
                        style: GoogleFonts.inter(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w500,
                          color: Colors.white.withValues(alpha: 0.95),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 6),

            // Main Menu Sheet
            Expanded(
              child: AgrovercityMenuSheet(
                initialSelectedId: widget.initialSelectedId,
                lang: _selectedLanguage,
                onClose: () {
                  if (Navigator.canPop(context)) {
                    Navigator.pop(context);
                  }
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _toggleLanguage() {
    setState(() {
      if (_selectedLanguage == 'en') {
        _selectedLanguage = 'mr';
      } else if (_selectedLanguage == 'mr') {
        _selectedLanguage = 'hi';
      } else {
        _selectedLanguage = 'en';
      }
    });
    StorageService.saveLanguage(_selectedLanguage);

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Language switched to ${_selectedLanguage.toUpperCase()}'),
        duration: const Duration(seconds: 1),
      ),
    );
  }
}
