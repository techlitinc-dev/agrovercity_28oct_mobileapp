import 'package:flutter_test/flutter_test.dart';

import 'package:agrovercity_mobile/screens/ecosystem/invite_earn_page.dart';
import 'package:agrovercity_mobile/services/api_service.dart';

/// 2026-12-25 hardening pair:
/// 1. Invite & Earn — the dead-domain rewrite is domain-agnostic and the
///    shared message always carries a working register link (user report:
///    "link shared on WhatsApp opens site can't be reached").
/// 2. Vault uploads — the multipart MIME is detected from MAGIC BYTES
///    (extension fallback), so a genuine PDF named "document" or ".jpg" is
///    no longer refused by the vault whitelist with "upload a PDF"
///    (user report: "user uploaded pdf but error says upload pdf").
void main() {
  const apiBase = 'http://65.20.92.22:8000';
  const good = 'http://65.20.92.22:5173/register?ref=ABC123';

  group('fixedInviteLink', () {
    test('rewrites the never-registered agrovercity.in domain', () {
      expect(
        fixedInviteLink(
            apiBase: apiBase, inviteCode: 'ABC123', link: 'https://agrovercity.in/r/ABC123'),
        good,
      );
    });

    test('rewrites ANY non-API host (server env may emit another dead domain)', () {
      expect(
        fixedInviteLink(
            apiBase: apiBase, inviteCode: 'ABC123', link: 'https://www.agrovercity.com/r/ABC123'),
        good,
      );
      expect(
        fixedInviteLink(
            apiBase: apiBase, inviteCode: 'ABC123', link: 'https://agrovercity.in/r/ABC123'),
        good,
      );
    });

    test('empty link falls back to the register URL', () {
      expect(fixedInviteLink(apiBase: apiBase, inviteCode: 'ABC123', link: ''), good);
    });

    test('keeps links already pointing at the API host (website beside it)', () {
      const mine = 'http://65.20.92.22:5173/register?ref=ABC123';
      expect(fixedInviteLink(apiBase: apiBase, inviteCode: 'ABC123', link: mine), mine);
    });

    test('without an invite code the link is left untouched', () {
      const l = 'https://agrovercity.in/r/ABC123';
      expect(fixedInviteLink(apiBase: apiBase, inviteCode: '', link: l), l);
    });
  });

  group('fixedInviteMessage', () {
    test('rewrites a dead URL inside the server share message', () {
      final msg = fixedInviteMessage(
        apiBase: apiBase,
        inviteCode: 'ABC123',
        serverMessage:
            'Join Agrovercity! https://agrovercity.in/r/ABC123 — code ABC123',
      );
      expect(msg, contains(good));
      expect(msg, contains('code ABC123'));
      expect(msg, isNot(contains('agrovercity.in/r')));
    });

    test('appends the working link when the server message has no URL', () {
      final msg = fixedInviteMessage(
        apiBase: apiBase,
        inviteCode: 'ABC123',
        serverMessage: 'Join Agrovercity with my code ABC123',
      );
      expect(msg, contains(good));
    });

    test('empty server message falls back to code text + link', () {
      final msg = fixedInviteMessage(
        apiBase: apiBase,
        inviteCode: 'ABC123',
        serverMessage: '',
      );
      expect(msg, contains('ABC123'));
      expect(msg, contains(good));
    });
  });

  group('ApiService.vaultMimeTypeForBytes (magic bytes first)', () {
    List<int> pdf() => [0x25, 0x50, 0x44, 0x46, 0x2D, 0x31, 0x2E, 0x34]; // %PDF-1.4
    List<int> png() => [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A];
    List<int> jpeg() => [0xFF, 0xD8, 0xFF, 0xE0, 0x00, 0x10];
    List<int> webp() => [
          0x52, 0x49, 0x46, 0x46, 0x24, 0x00, 0x00, 0x00, 0x57, 0x45, 0x42, 0x50, // RIFF....WEBP
        ];
    List<int> heic() => [
          0x00, 0x00, 0x00, 0x18, 0x66, 0x74, 0x79, 0x70, 0x68, 0x65, 0x69, 0x63, // ....ftypheic
        ];

    test('a genuine PDF with a WRONG extension still goes out as application/pdf', () {
      // The exact user scenario: real PDF bytes, misleading/no name.
      expect(ApiService.vaultMimeTypeForBytes('photo.jpg', pdf()), 'application/pdf');
      expect(ApiService.vaultMimeTypeForBytes('document', pdf()), 'application/pdf');
      expect(ApiService.vaultMimeTypeForBytes('712_-_Dindori--Nashik.pdf', pdf()),
          'application/pdf');
    });

    test('PNG / JPEG / WEBP / HEIC magic wins over the extension', () {
      expect(ApiService.vaultMimeTypeForBytes('scan.png', png()), 'image/png');
      expect(ApiService.vaultMimeTypeForBytes('scan.pdf', png()), 'image/png');
      expect(ApiService.vaultMimeTypeForBytes('photo.jpg', jpeg()), 'image/jpeg');
      expect(ApiService.vaultMimeTypeForBytes('photo.pdf', jpeg()), 'image/jpeg');
      expect(ApiService.vaultMimeTypeForBytes('doc.webp', webp()), 'image/webp');
      expect(ApiService.vaultMimeTypeForBytes('doc.heic', heic()), 'image/heic');
    });

    test('unknown bytes fall back to the filename extension', () {
      expect(ApiService.vaultMimeTypeForBytes('x.png', [1, 2, 3, 4, 5, 6]), 'image/png');
      expect(ApiService.vaultMimeTypeForBytes('x.pdf', const <int>[]), 'application/pdf');
      expect(ApiService.vaultMimeTypeForBytes('x', const <int>[]), 'image/jpeg');
    });
  });
}
