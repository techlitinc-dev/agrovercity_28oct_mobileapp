import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:video_player/video_player.dart';
import '../models/user_model.dart';
import '../services/storage_service.dart';
import '../theme/app_colors.dart';
import 'home_screen.dart';
import 'login_screen.dart';

/// High-Fidelity Brand Splash Screen for Agrovercity Mobile App.
/// Replicating `images_reference/logo_splashscreen.mp4` and `images_reference/logo_theme/logo_cropped.png`.
/// Features:
/// 1. Auto-plays `assets/videos/logo_splashscreen.mp4` with zero latency.
/// 2. Graceful animated native fallback with scale, fade, and floating leaf particles.
/// 3. In-flight session check (`StorageService.getUser()`).
/// 4. Tap-to-skip functionality and smooth FadeTransition to destination.
class SplashScreen extends StatefulWidget {
  final bool forceLoginDestination;

  const SplashScreen({super.key, this.forceLoginDestination = false});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with SingleTickerProviderStateMixin {
  VideoPlayerController? _videoController;
  bool _isVideoInitialized = false;
  bool _hasNavigated = false;
  UserModel? _existingUser;

  // Animation controller for fallback & particle effects
  late AnimationController _animController;
  late Animation<double> _scaleAnimation;
  late Animation<double> _fadeAnimation;
  late Animation<double> _taglineFadeAnimation;

  // Floating leaf particles
  final List<_LeafParticle> _particles = List.generate(
    18,
    (index) => _LeafParticle(
      x: math.Random().nextDouble(),
      y: math.Random().nextDouble(),
      size: 8.0 + math.Random().nextDouble() * 12.0,
      speed: 0.15 + math.Random().nextDouble() * 0.25,
      rotation: math.Random().nextDouble() * math.pi * 2,
    ),
  );

  Timer? _safetyTimeoutTimer;

  @override
  void initState() {
    super.initState();

    // 1. Setup fallback animation
    _animController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2400),
    );

    _scaleAnimation = Tween<double>(begin: 0.85, end: 1.0).animate(
      CurvedAnimation(
        parent: _animController,
        curve: const Interval(0.0, 0.6, curve: Curves.easeOutBack),
      ),
    );

    _fadeAnimation = Tween<double>(begin: 0.4, end: 1.0).animate(
      CurvedAnimation(
        parent: _animController,
        curve: const Interval(0.0, 0.35, curve: Curves.easeIn),
      ),
    );

    _taglineFadeAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _animController,
        curve: const Interval(0.25, 0.75, curve: Curves.easeIn),
      ),
    );

    _animController.forward();

    _animController.addStatusListener((status) {
      if (status == AnimationStatus.completed) {
        // Hold for 800ms so user sees the complete logo with blowing leaves
        Future.delayed(const Duration(milliseconds: 800), () {
          _proceedToNextScreen();
        });
      }
    });

    // 2. Perform async checks (Session loading)
    _checkExistingSession();

    // 3. Initialize video player
    _initializeVideoPlayer();

    // 4. Fallback safety timer: ensure app ALWAYS proceeds within 5.0 seconds
    _safetyTimeoutTimer = Timer(const Duration(milliseconds: 5000), () {
      _proceedToNextScreen();
    });
  }

  Future<void> _checkExistingSession() async {
    try {
      final user = await StorageService.getUser();
      if (mounted) {
        setState(() => _existingUser = user);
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
      // Mute to guarantee autoplay compliance on web and mobile devices
      await controller.setVolume(0.0);
      await controller.setLooping(false);
      await controller.play();

      if (mounted) {
        setState(() {
          _isVideoInitialized = true;
        });

        // Listen for video completion
        controller.addListener(() {
          if (controller.value.isInitialized &&
              controller.value.position >= controller.value.duration &&
              controller.value.duration > Duration.zero) {
            _proceedToNextScreen();
          }
        });
      }
    } catch (e) {
      // Fallback animation gracefully handles display
      debugPrint('Video splash player fallback activated: $e');
    }
  }

  void _proceedToNextScreen() {
    if (_hasNavigated || !mounted) return;
    _hasNavigated = true;
    _safetyTimeoutTimer?.cancel();
    _videoController?.pause();

    final Widget destination =
        (!widget.forceLoginDestination && _existingUser != null)
            ? HomeScreen(user: _existingUser!)
            : const LoginScreen();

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
    _animController.dispose();
    _videoController?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: GestureDetector(
        onTap: _proceedToNextScreen, // Tap anywhere to skip
        behavior: HitTestBehavior.opaque,
        child: Stack(
          children: [
            // Layer 1: High-Fidelity Native Animated Logo (Always renders with 100% fidelity)
            _buildAnimatedFallback(),

            // Layer 2: Video Player (Hardware-accelerated on mobile devices)
            if (!kIsWeb &&
                _isVideoInitialized &&
                _videoController != null &&
                _videoController!.value.isPlaying)
              Positioned.fill(
                child: Center(
                  child: AspectRatio(
                    aspectRatio: _videoController!.value.aspectRatio > 0
                        ? _videoController!.value.aspectRatio
                        : 9 / 16,
                    child: VideoPlayer(_videoController!),
                  ),
                ),
              ),

            // Layer 3: Floating Green Leaf Particles
            Positioned.fill(
              child: AnimatedBuilder(
                animation: _animController,
                builder: (context, _) => CustomPaint(
                  painter: _LeafParticlePainter(
                    particles: _particles,
                    progress: _animController.value,
                  ),
                ),
              ),
            ),

            // Layer 4: Subtle "Skip →" Indicator at bottom
            Positioned(
              bottom: 24,
              right: 20,
              child: SafeArea(
                child: TextButton.icon(
                  onPressed: _proceedToNextScreen,
                  icon: const Icon(Icons.arrow_forward_rounded,
                      size: 16, color: AppColors.primaryGreen),
                  label: Text(
                    'छोड़ें / Skip →',
                    style: GoogleFonts.inter(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: AppColors.primaryGreen,
                    ),
                  ),
                  style: TextButton.styleFrom(
                    backgroundColor: Colors.white.withValues(alpha: 0.85),
                    padding: const EdgeInsets.symmetric(
                        horizontal: 12, vertical: 6),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                      side: BorderSide(
                        color: AppColors.primaryGreen.withValues(alpha: 0.2),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAnimatedFallback() {
    return Center(
      child: FadeTransition(
        opacity: _fadeAnimation,
        child: ScaleTransition(
          scale: _scaleAnimation,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // 1. Logo Badge with emerald shadow (matches video opening)
              Container(
                width: 160,
                height: 160,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(36),
                  boxShadow: const [
                    BoxShadow(
                      color: Color(0x3D1B5E20),
                      blurRadius: 28,
                      offset: Offset(0, 12),
                    ),
                  ],
                ),
                clipBehavior: Clip.antiAlias,
                child: Image.asset(
                  'assets/images/splash_badge_clean.png',
                  fit: BoxFit.contain,
                  errorBuilder: (context, error, stackTrace) => Container(
                    decoration: BoxDecoration(
                      color: AppColors.primaryGreen,
                      borderRadius: BorderRadius.circular(36),
                    ),
                    child: const Center(
                      child: Text(
                        'A',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 84,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 28),

              // 2. Brand Typography and Tagline Image (from logo_cropped / video)
              FadeTransition(
                opacity: _taglineFadeAnimation,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 24.0),
                  child: Image.asset(
                    'assets/images/splash_logo_text.png',
                    width: 250,
                    fit: BoxFit.contain,
                    errorBuilder: (context, error, stackTrace) => Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          'Agrovercity',
                          style: GoogleFonts.poppins(
                            fontSize: 32,
                            fontWeight: FontWeight.w800,
                            color: const Color(0xFF1B5E20),
                            letterSpacing: 0.5,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'LEARN • GROW • FEED THE WORLD',
                          style: GoogleFonts.inter(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 2.2,
                            color: const Color(0xFF2E7D32),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Particle model for floating green leaves
class _LeafParticle {
  double x;
  double y;
  double size;
  double speed;
  double rotation;

  _LeafParticle({
    required this.x,
    required this.y,
    required this.size,
    required this.speed,
    required this.rotation,
  });
}

/// Custom painter for blowing green leaf particles matching video
class _LeafParticlePainter extends CustomPainter {
  final List<_LeafParticle> particles;
  final double progress;

  _LeafParticlePainter({required this.particles, required this.progress});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = const Color(0xFF2E7D32).withValues(alpha: 0.35)
      ..style = PaintingStyle.fill;

    for (final p in particles) {
      final currentY = (p.y + progress * p.speed) % 1.0 * size.height;
      final currentX =
          (p.x + math.sin(progress * math.pi * 2 + p.speed) * 0.08) *
              size.width;

      canvas.save();
      canvas.translate(currentX, currentY);
      canvas.rotate(p.rotation + progress * math.pi);

      // Draw small leaf shape
      final path = Path();
      path.moveTo(0, -p.size / 2);
      path.quadraticBezierTo(p.size / 2, 0, 0, p.size / 2);
      path.quadraticBezierTo(-p.size / 2, 0, 0, -p.size / 2);
      path.close();

      canvas.drawPath(path, paint);
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_LeafParticlePainter oldDelegate) => true;
}
