import 'package:flutter/material.dart';
import 'screen/splash_screen.dart';

void main() {
  runApp(const PakaiLagiApp());
}

class PakaiLagiApp extends StatelessWidget {
  const PakaiLagiApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'PakaiLagi',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.green),
        useMaterial3: true,
      ),
      home: const SplashScreen(),
    );
  }
}