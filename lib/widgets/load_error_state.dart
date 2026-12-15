import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Error + Retry state for list pages (2026-12-15).
///
/// Rendered when a list load failed (timeout / network / server / auth) —
/// replaces the old silent-empty behaviour where a failed load looked
/// identical to "no data" (see docs/02). Pages detect the failure via
/// `ApiService.lastLoadError(tag)` and show this widget in place of their
/// empty state. Labels are passed already-localized by the caller.
class LoadErrorState extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;
  final String retryLabel;

  const LoadErrorState({
    super.key,
    required this.message,
    required this.onRetry,
    this.retryLabel = 'Retry',
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 36, horizontal: 16),
      child: Column(
        children: [
          const Icon(Icons.cloud_off_rounded, size: 44, color: Color(0xFF94A3B8)),
          const SizedBox(height: 12),
          Text(
            message,
            textAlign: TextAlign.center,
            style: GoogleFonts.inter(fontSize: 12.5, color: const Color(0xFF64748B), height: 1.35),
          ),
          const SizedBox(height: 14),
          OutlinedButton.icon(
            onPressed: onRetry,
            icon: const Icon(Icons.refresh_rounded, size: 16),
            label: Text(retryLabel, style: GoogleFonts.inter(fontWeight: FontWeight.bold)),
            style: OutlinedButton.styleFrom(
              foregroundColor: const Color(0xFF2E7D32),
              side: const BorderSide(color: Color(0xFF2E7D32)),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
          ),
        ],
      ),
    );
  }
}
