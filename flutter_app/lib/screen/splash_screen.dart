import 'package:flutter/material.dart';
import '../services/api_client.dart';
import 'auth_screen.dart';
import 'home_screen.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulse;
  bool _navigating = false;

  @override
  void initState() {
    super.initState();
    // Animasi berkedip pelan untuk tulisan "Ketuk untuk mulai"
    _pulse = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    )..repeat(reverse: true);
  }

  Future<void> _continue() async {
    if (_navigating) return; // cegah ketukan ganda
    _navigating = true;

    final token = await ApiClient.getToken();
    if (!mounted) return;

    Navigator.of(context).pushReplacement(
      MaterialPageRoute(
        builder: (_) =>
            token != null ? const HomeScreen() : const AuthScreen(),
      ),
    );
  }

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: GestureDetector(
        behavior: HitTestBehavior.opaque, // seluruh layar bisa diketuk
        onTap: _continue,
        child: SizedBox.expand(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.recycling, size: 100, color: Colors.green),
              const SizedBox(height: 15),
              Text(
                'PakaiLagi',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                      fontSize: 50,
                      fontWeight: FontWeight.bold,
                      color: Colors.green,
                    ),
              ),
              const SizedBox(height: 8),
              const Text(
                'Beri barang Anda kehidupan kedua',
                style: TextStyle(color: Colors.grey),
              ),
              const SizedBox(height: 48),
              FadeTransition(
                opacity: Tween<double>(begin: 0.3, end: 1.0).animate(_pulse),
                child: const Text(
                  'Ketuk untuk mulai',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: Colors.green,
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