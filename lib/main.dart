import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'firebase_options.dart';
import 'pages/splash_page.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );
  runApp(const BantayApp());
}

class BantayApp extends StatelessWidget {
  const BantayApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'BANTAY',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
            seedColor: const Color(0xFF2E7D32)),
        useMaterial3: true,
      ),
      home: const SplashPage(),
    );
  }
}