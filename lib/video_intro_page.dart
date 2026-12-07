import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'api_service.dart';
import 'screens/admin/admin_dashboard_page.dart';
import 'screens/admin_event/admin_event_dashboard_page.dart';
import 'screens/auth/login_page.dart';
import 'screens/user/user_shell.dart';
import 'widgets/app_error_view.dart';

class VideoIntroPage extends StatefulWidget {
  const VideoIntroPage({super.key});

  @override
  State<VideoIntroPage> createState() => _VideoIntroPageState();
}

class _VideoIntroPageState extends State<VideoIntroPage>
    with TickerProviderStateMixin {
  late final AnimationController _petalController;
  late final AnimationController _entryController;
  late final Animation<double> _fadeAnimation;
  late final Animation<double> _scaleAnimation;

  late final List<_SakuraPetal> _petals;

  bool _navigated = false;
  bool _openingApp = false;
  String _statusText = 'Menghubungkan ke server...';

  @override
  void initState() {
    super.initState();

    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);

    // 1. Animasi masuk (fade & scale) untuk logo dan teks
    _entryController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 800),
    );

    _fadeAnimation = CurvedAnimation(
      parent: _entryController,
      curve: Curves.easeOut,
    );

    _scaleAnimation = Tween<double>(begin: 0.92, end: 1.0).animate(
      CurvedAnimation(
        parent: _entryController,
        curve: Curves.easeOutBack,
      ),
    );

    // 2. Animasi loop untuk partikel kelopak sakura
    _petalController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 10),
    )..repeat();

    final random = math.Random(42);
    _petals = List.generate(22, (_) => _SakuraPetal.random(random));

    _entryController.forward();

    // Jalankan pengecekan sesi setelah frame pertama dirender
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _startAppFlow();
    });
  }

  Future<void> _startAppFlow() async {
    // Beri jeda minimal agar animasi intro terlihat mulus dan tidak sekadar berkedip
    await Future<void>.delayed(const Duration(milliseconds: 1400));
    if (!mounted || _navigated) return;

    await _openApp();
  }

  Future<void> _openApp() async {
    if (_navigated || _openingApp || !mounted) return;
    _openingApp = true;

    try {
      final loggedIn = await ApiService.isLoggedIn().timeout(
        const Duration(seconds: 10),
      );

      if (!mounted || _navigated) return;

      if (!loggedIn) {
        _navigateTo(const LoginPage());
        return;
      }

      if (mounted) {
        setState(() {
          _statusText = 'Memuat profil akun...';
        });
      }

      final user = await ApiService.getMe().timeout(
        const Duration(seconds: 20),
      );

      if (!mounted || _navigated) return;

      final role = user['role']?.toString().trim().toLowerCase();
      debugPrint('[NativeIntro] Role akun: $role');

      switch (role) {
        case 'admin':
          _navigateTo(const AdminDashboardPage());
          break;
        case 'admin_event':
          _navigateTo(const AdminEventDashboardPage());
          break;
        case 'user':
          _navigateTo(const UserShell());
          break;
        default:
          await ApiService.logout().timeout(const Duration(seconds: 5));
          if (!mounted || _navigated) return;
          _navigateTo(const LoginPage());
      }
    } on TimeoutException catch (error) {
      debugPrint('[NativeIntro] Pemeriksaan akun timeout: $error');
      if (!mounted || _navigated) return;
      _showNavigationError(
        'Koneksi terlalu lama. Periksa internet lalu coba lagi.',
      );
    } catch (error, stackTrace) {
      debugPrint('[NativeIntro] Gagal membuka aplikasi: $error');
      debugPrintStack(stackTrace: stackTrace);

      final message = error.toString().toLowerCase();
      final invalidSession = message.contains('401') ||
          message.contains('unauthorized') ||
          message.contains('token') ||
          message.contains('kedaluwarsa');

      if (invalidSession) {
        try {
          await ApiService.logout().timeout(const Duration(seconds: 5));
        } catch (logoutError) {
          debugPrint('[NativeIntro] Gagal menghapus sesi: $logoutError');
        }

        if (!mounted || _navigated) return;
        _navigateTo(const LoginPage());
      } else {
        _showNavigationError(
          'Tidak dapat memuat sesi akun. Silakan coba lagi.',
        );
      }
    }
  }

  void _navigateTo(Widget page) {
    if (!mounted || _navigated) return;
    _navigated = true;

    // Kembalikan System UI bar sebelum berpindah halaman
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);

    Navigator.of(context).pushReplacement(
      PageRouteBuilder<void>(
        pageBuilder: (_, __, ___) => page,
        transitionsBuilder: (_, animation, __, child) {
          return FadeTransition(opacity: animation, child: child);
        },
        transitionDuration: const Duration(milliseconds: 350),
      ),
    );
  }

  void _showNavigationError(String message) {
    if (!mounted || _navigated) return;
    _navigated = true;

    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);

    Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(
        builder: (_) => Scaffold(
          body: AppErrorView(
            message: message,
            onRetry: () {
              Navigator.of(context).pushReplacement(
                MaterialPageRoute<void>(
                  builder: (_) => const VideoIntroPage(),
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  @override
  void dispose() {
    _petalController.dispose();
    _entryController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0A090C),
      body: Stack(
        fit: StackFit.expand,
        children: [
          // Latar radial halus agar logo menonjol seperti di video
          Container(
            decoration: const BoxDecoration(
              gradient: RadialGradient(
                center: Alignment(0, -0.15),
                radius: 0.9,
                colors: [
                  Color(0xFF1F1418),
                  Color(0xFF0A090C),
                ],
              ),
            ),
          ),

          // Layer partikel kelopak sakura jatuh
          RepaintBoundary(
            child: AnimatedBuilder(
              animation: _petalController,
              builder: (context, _) {
                return CustomPaint(
                  painter: _SakuraPainter(
                    petals: _petals,
                    progress: _petalController.value,
                  ),
                );
              },
            ),
          ),

          // Konten utama di tengah
          SafeArea(
            child: Center(
              child: FadeTransition(
                opacity: _fadeAnimation,
                child: ScaleTransition(
                  scale: _scaleAnimation,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 32),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        // Logo Aplikasi
                        Container(
                          width: 210,
                          height: 210,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(42),
                            boxShadow: [
                              BoxShadow(
                                color: const Color(0xFFD32F2F)
                                    .withValues(alpha: 0.22),
                                blurRadius: 36,
                                spreadRadius: 4,
                              ),
                            ],
                          ),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(42),
                            child: Image.asset(
                              'assets/images/app_logo.png',
                              fit: BoxFit.cover,
                            ),
                          ),
                        ),
                        const SizedBox(height: 24),

                        // Tagline
                        const Text(
                          '光 • JAPAN EVENT & TICKETING',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: Color(0xFFE5C485),
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            letterSpacing: 1.6,
                          ),
                        ),
                        const SizedBox(height: 14),

                        // Animasi Progress Bawaan Flutter (Indeterminate)
                        SizedBox(
                          width: 190,
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(4),
                            child: const LinearProgressIndicator(
                              minHeight: 3.5,
                              backgroundColor: Color(0xFF262329),
                              valueColor: AlwaysStoppedAnimation<Color>(
                                Color(0xFFE0533C),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),

                        // Teks status dinamis
                        AnimatedSwitcher(
                          duration: const Duration(milliseconds: 250),
                          child: Text(
                            _statusText,
                            key: ValueKey<String>(_statusText),
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              color: Colors.white60,
                              fontSize: 12,
                              letterSpacing: 0.3,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SakuraPetal {
  const _SakuraPetal({
    required this.xFactor,
    required this.yOffset,
    required this.size,
    required this.speedMultiplier,
    required this.swayAmplitude,
    required this.swayPhase,
    required this.rotationSpeed,
    required this.opacity,
  });

  factory _SakuraPetal.random(math.Random random) {
    return _SakuraPetal(
      xFactor: random.nextDouble(),
      yOffset: random.nextDouble(),
      size: 5.0 + random.nextDouble() * 5.5,
      speedMultiplier: 1 + random.nextInt(2), // Integer agar loop mulus tanpa patah
      swayAmplitude: 12.0 + random.nextDouble() * 18.0,
      swayPhase: random.nextDouble() * math.pi * 2,
      rotationSpeed: (random.nextBool() ? 1 : -1) * (1 + random.nextInt(2)),
      opacity: 0.35 + random.nextDouble() * 0.5,
    );
  }

  final double xFactor;
  final double yOffset;
  final double size;
  final int speedMultiplier;
  final double swayAmplitude;
  final double swayPhase;
  final int rotationSpeed;
  final double opacity;
}

class _SakuraPainter extends CustomPainter {
  const _SakuraPainter({
    required this.petals,
    required this.progress,
  });

  final List<_SakuraPetal> petals;
  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..style = PaintingStyle.fill;

    for (final petal in petals) {
      final cycle = (petal.yOffset + progress * petal.speedMultiplier) % 1.0;
      final y = -20 + cycle * (size.height + 40);
      final sway = math.sin(cycle * math.pi * 2 + petal.swayPhase) *
          petal.swayAmplitude;
      final x = (petal.xFactor * size.width + sway) % size.width;
      final angle = cycle * math.pi * 2 * petal.rotationSpeed;

      paint.color = const Color(0xFFF4A7B9).withValues(alpha: petal.opacity);

      canvas.save();
      canvas.translate(x, y);
      canvas.rotate(angle);

      // Bentuk kelopak oval meruncing
      final path = Path()
        ..moveTo(0, -petal.size)
        ..quadraticBezierTo(petal.size * 0.85, 0, 0, petal.size)
        ..quadraticBezierTo(-petal.size * 0.85, 0, 0, -petal.size)
        ..close();

      canvas.drawPath(path, paint);
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(covariant _SakuraPainter oldDelegate) {
    return oldDelegate.progress != progress;
  }
}