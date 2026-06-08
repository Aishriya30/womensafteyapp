import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'screens/role_selection_screen.dart';
import 'screens/home_screen.dart';
import 'screens/admin_screen.dart';
import 'screens/splash_screen.dart';
import 'services/auth_provider.dart';

class App extends StatelessWidget {
  const App({super.key});

  @override
  Widget build(BuildContext context) {
    return const MaterialApp(
      debugShowCheckedModeBanner: false,
      home: AuthGate(),
    );
  }
}

class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context) {
    return Consumer<AuthProvider>(
      builder: (context, authProvider, _) {
        print("[AuthGate] Rebuilding. isLoading = ${authProvider.isLoading}, user = ${authProvider.user?.uid}, role = ${authProvider.userRole}");
        
        // Show splash screen while checking auth status or role
        if (authProvider.isLoading) {
          print("[AuthGate] Rendering SplashScreen");
          return const SplashScreen();
        }

        // Redirect to Role Selection if not logged in
        if (authProvider.user == null) {
          print("[AuthGate] Rendering RoleSelectionScreen");
          return const RoleSelectionScreen();
        }

        // If logged in, route based on role
        if (authProvider.userRole == 'admin') {
          print("[AuthGate] Rendering AdminScreen");
          return const AdminScreen();
        } else if (authProvider.userRole == 'user') {
          print("[AuthGate] Rendering HomeScreen");
          return const HomeScreen();
        }

        // Fallback loading indicator if auth is present but role is not resolved yet
        print("[AuthGate] Fallback: Rendering SplashScreen (user present but role unresolved)");
        return const SplashScreen();
      },
    );
  }
}
