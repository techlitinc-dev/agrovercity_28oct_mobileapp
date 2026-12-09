import 'dart:async';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';
import '../models/user_model.dart';
import '../services/storage_service.dart';
import 'home_screen.dart';
import 'login_screen.dart';
import 'onboarding/permission_onboarding_screen.dart';

/// Brand splash screen — shows ONLY the reference logo video
/// (`images_reference/logo_splashscreen.mp4`, packaged at
/// `assets/videos/logo_splashscreen.mp4`).
///
/// Design contract:
/// 1. Full-screen `BoxFit.cover` playback of the 1080x1920 portrait video —
///    fills every mobile aspect ratio edge-to-edge (white video background
///    makes cover-cropping invisible; no letterboxing/black bars).
/// 2. Zero per-frame UI work: no fallback animation layers, no particle
///    painters — nothing repaints while the decoder initializes, so the
///    splash cannot jank or hang.
/// 3. Navigation: on video completion, tap-anywhere-to-skip, or a hard 5s
///    safety timer (whichever comes first) — the app can never stall here.
/// 4. The session check runs in parallel with playback; routing is
///    dashboard / registration (first launch) / login.
class SplashScreen extends StatefulWidget {
  final bool forceLoginDestination;

  const SplashScreen({super.key, this.forceLoginDestination = false});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  VideoPlayerController? _videoController;
  bool _isVideoInitialized = false;
  bool _hasNavigated = false;
  UserModel? _existingUser;

  /// Dashboard requires BOTH a stored user AND a valid access token —
  /// a stale user without a token (backup restore, expiry, cleared
  /// session) routes to Login instead.
  bool _hasValidSession = false;
  bool _hasLaunchedBefore = true; // pessimistic default: show Login tab

  Timer? _safetyTimeoutTimer;

  @override
  void initState() {
    super.initState();
    _bootstrap();
  }

  Future<void> _bootstrap() async {
    // 1. Session check FIRST — navigation routing depends on it.
    await _checkExistingSession();
    if (!mounted) return;

    // 2. Web startup cost: after the first launch, skip the splash video
    //    entirely and go straight to the app (video only on first run).
    if (kIsWeb && _hasLaunchedBefore) {
      _proceedToNextScreen();
      return;
    }

    // 3. Video playback (best-effort; safety timer guarantees progress)
    _initializeVideoPlayer();

    // 4. Hard backstop: never stay on the splash beyond 5 seconds
    _safetyTimeoutTimer = Timer(const Duration(seconds: 5), () {
      _proceedToNextScreen();
    });
  }

  Future<void> _checkExistingSession() async {
    try {
      final user = await StorageService.getUser();
      final token = await StorageService.getAccessToken();
      final launched = await StorageService.hasLaunchedBefore();
      if (mounted) {
        setState(() {
          _existingUser = user;
          _hasValidSession = user != null &&
              token != null &&
              token.isNotEmpty &&
              token.startsWith('eyJ');
          _hasLaunchedBefore = launched;
        });
      }
    } catch (_) {
      // Continue safely
    }
  }

  Future<void> _initializeVideoPlayer() async {
    try {
      final controller =
          VideoPlayerController.asset('assets/videos/logo_splashscreen.mp4');
      _videoController = controller;

      await controller.initialize();
      // Muted autoplay compliance (web + mobile)
      await controller.setVolume(0.0);
      await controller.setLooping(false);
      await controller.play();

      if (!mounted) return;
      setState(() => _isVideoInitialized = true);

      // Navigate when playback reaches the end (~3.76s)
      controller.addListener(() {
        final value = controller.value;
        if (value.isInitialized &&
            value.duration > Duration.zero &&
            value.position >= value.duration) {
          _proceedToNextScreen();
        }
      });
    } catch (e) {
      // Codec/init failure: the safety timer still guarantees navigation
      debugPrint('Splash video unavailable, safety timer will proceed: $e');
    }
  }

  void _proceedToNextScreen() {
    if (_hasNavigated || !mounted) return;
    _hasNavigated = true;
    _safetyTimeoutTimer?.cancel();
    try {
      _videoController?.pause();
    } catch (_) {}
    _navigate();
  }

  Future<void> _navigate() async {
    // Session routing:
    // 1. Valid session (user + token) → selected persona dashboard (HomeScreen)
    // 2. First-time app open          → Registration tab (new user onboarding)
    // 3. Returning, logged out/stale  → Login tab
    Widget destination;
    if (!widget.forceLoginDestination && _hasValidSession) {
      destination = HomeScreen(user: _existingUser!);
    } else if (!widget.forceLoginDestination && !_hasLaunchedBefore) {
      destination = const LoginScreen(initialTab: 1);
    } else {
      destination = const LoginScreen();
    }
    StorageService.markLaunched();

    // First-launch gate: exactly once per install, the permissions
    // onboarding (camera / photos / location / microphone) sits on top of
    // whichever destination was picked and forwards to it on continue/skip.
    if (!await StorageService.hasPermissionsOnboarding()) {
      final lang = await StorageService.getLanguage();
      if (!mounted) return;
      destination =
          PermissionOnboardingScreen(next: destination, lang: lang);
    }
    if (!mounted) return;

    Navigator.of(context).pushReplacement(
      PageRouteBuilder(
        transitionDuration: const Duration(milliseconds: 650),
        pageBuilder: (context, animation, secondaryAnimation) => destination,
        transitionsBuilder: (context, animation, secondaryAnimation, child) {
          return FadeTransition(opacity: animation, child: child);
        },
      ),
    );
  }

  @override
  void dispose() {
    _safetyTimeoutTimer?.cancel();
    _videoController?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = _videoController;
    return Scaffold(
      backgroundColor: Colors.white,
      body: GestureDetector(
        onTap: _proceedToNextScreen, // Tap anywhere to skip (no visible chrome)
        behavior: HitTestBehavior.opaque,
        child: Stack(
          fit: StackFit.expand,
          children: [
            // Only layer: the reference logo video, cover-fitted to the screen
            if (_isVideoInitialized && controller != null)
              FittedBox(
                fit: BoxFit.cover,
                child: SizedBox(
                  width: controller.value.size.width > 0
                      ? controller.value.size.width
                      : 1080,
                  height: controller.value.size.height > 0
                      ? controller.value.size.height
                      : 1920,
                  child: VideoPlayer(controller),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
