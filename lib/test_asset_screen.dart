import 'package:flutter/material.dart';

class TestAssetScreen extends StatelessWidget {
  const TestAssetScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Image.asset('assets/images/logo.png', height: 120),
          const SizedBox(height: 20),
          Image.asset('assets/images/women_safety_bg.jpeg', height: 200),
        ],
      ),
    );
  }
}
