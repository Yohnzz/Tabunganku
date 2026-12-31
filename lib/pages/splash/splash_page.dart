import 'dart:async';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../providers/auth_provider.dart';
import '../../services/api_service.dart';
import '../../views/pages/main_shell_page.dart';
import '../auth/login_page.dart';

class SplashPage extends StatefulWidget {
  const SplashPage({super.key});

  @override
  State<SplashPage> createState() => _SplashPageState();
}

class _SplashPageState extends State<SplashPage>
    with SingleTickerProviderStateMixin {
  static const String _brandText = 'TabunganKu';

  late final AnimationController _fadeController;
  late final Animation<double> _fadeAnim;
  Timer? _typingTimer;
  int _visibleChars = 0;
  String _statusText = 'Memuat data...';

  @override
  void initState() {
    super.initState();
    _fadeController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 450),
      value: 1.0,
    );
    _fadeAnim = CurvedAnimation(
      parent: _fadeController,
      curve: Curves.easeOut,
    );

    _startTypingAndLoad();
  }

  Future<void> _startTypingAndLoad() async {
    _typingTimer = Timer.periodic(const Duration(milliseconds: 90), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (_visibleChars < _brandText.length) {
        setState(() => _visibleChars++);
      } else {
        timer.cancel();
      }
    });

    final minAnimationWait = Future<void>.delayed(
      Duration(milliseconds: (_brandText.length * 90) + 450),
    );
    final preloadTask = _preloadAppData();

    await Future.wait([minAnimationWait, preloadTask]);
    if (!mounted) return;

    await _fadeController.reverse();
    if (!mounted) return;

    final session = Supabase.instance.client.auth.currentSession;
    Navigator.pushReplacement(
      context,
      PageRouteBuilder(
        transitionDuration: const Duration(milliseconds: 250),
        pageBuilder: (_, _, _) =>
            session != null ? const MainShellPage() : const LoginPage(),
        transitionsBuilder: (_, anim, _, child) =>
            FadeTransition(opacity: anim, child: child),
      ),
    );
  }

  Future<void> _preloadAppData() async {
    final session = Supabase.instance.client.auth.currentSession;
    if (session == null) {
      if (mounted) setState(() => _statusText = 'Menyiapkan halaman masuk...');
      return;
    }

    try {
      final auth = context.read<AuthProvider>();
      final api = ApiService();
      await Future.wait([
        auth.loadCustomProfile(),
        api.getTabunganData(),
        api.getPenyimpananSettings(),
        api.getPembelianList(),
        api.getHistories(),
      ]);
      if (mounted) setState(() => _statusText = 'Data siap');
    } catch (_) {
      // Tetap lanjut masuk agar error view di masing-masing tab menangani retry
    }
  }

  @override
  void dispose() {
    _typingTimer?.cancel();
    _fadeController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    const brandGreen = Color(0xFF0F5132);
    final typedText = _brandText.substring(0, _visibleChars);

    return Scaffold(
      backgroundColor: brandGreen,
      body: Center(
        child: FadeTransition(
          opacity: _fadeAnim,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Text(
                    typedText,
                    style: const TextStyle(
                      fontSize: 34,
                      fontWeight: FontWeight.w800,
                      color: Colors.white,
                      letterSpacing: -0.6,
                    ),
                  ),
                  if (_visibleChars < _brandText.length)
                    Container(
                      width: 3,
                      height: 32,
                      margin: const EdgeInsets.only(left: 4),
                      color: Colors.white,
                    ),
                ],
              ),
              const SizedBox(height: 16),
              Text(
                _statusText,
                style: const TextStyle(
                  color: Colors.white70,
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
