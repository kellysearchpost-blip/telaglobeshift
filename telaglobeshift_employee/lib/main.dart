
import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import 'firebase_options.dart';
import 'app_theme.dart';
import 'auth_service.dart';
import 'login_page.dart';
import 'home_page.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );

  runApp(const TelaglobeShiftEmployee());
}

class TelaglobeShiftEmployee extends StatelessWidget {
  const TelaglobeShiftEmployee({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'TelaglobeShift',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      home: const AuthGate(),
    );
  }
}

class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context) {
    final authService = AuthService();

    return StreamBuilder<User?>(
      stream: authService.authStateChanges,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return const AccessDeniedPage(
            message: 'Unable to verify authentication.',
          );
        }

        if (snapshot.connectionState ==
            ConnectionState.waiting) {
          return const LoadingPage();
        }

        final user = snapshot.data;

        if (user == null) {
          return const LoginPage();
        }

        return StreamBuilder<
            DocumentSnapshot<Map<String, dynamic>>>(
          key: ValueKey(user.uid),
          stream: authService.employeeProfile(user.uid),
          builder: (context, profileSnapshot) {
            if (profileSnapshot.hasError) {
              return const AccessDeniedPage(
                message: 'Unable to verify your account.',
              );
            }

            if (profileSnapshot.connectionState ==
                ConnectionState.waiting) {
              return const LoadingPage();
            }

            final profile = profileSnapshot.data?.data();

            if (profile == null) {
              return const AccessDeniedPage(
                message:
                    'Employee profile not found. '
                    'Contact your administrator.',
              );
            }

            if (profile['role'] != 'employee') {
              return const AccessDeniedPage(
                message:
                    'This application is for employees only.',
              );
            }

            if (profile['active'] != true) {
              return const AccessDeniedPage(
                message:
                    'Your employee account is inactive.',
              );
            }

            final companyId = profile['companyId'];

            if (companyId is! String ||
                companyId.trim().isEmpty) {
              return const AccessDeniedPage(
                message:
                    'You have not been assigned to a company.',
              );
            }

            return HomePage(employee: profile);
          },
        );
      },
    );
  }
}

class LoadingPage extends StatelessWidget {
  const LoadingPage({super.key});

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      body: Center(
        child: CircularProgressIndicator(
          color: AppTheme.primary,
        ),
      ),
    );
  }
}

class AccessDeniedPage extends StatelessWidget {
  final String message;

  const AccessDeniedPage({
    super.key,
    required this.message,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              maxWidth: 360,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.lock_outline_rounded,
                  size: 70,
                  color: Colors.red,
                ),
                const SizedBox(height: 20),
                const Text(
                  'Access Denied',
                  style: TextStyle(
                    fontSize: 25,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  message,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 25),
                ElevatedButton(
                  onPressed: () async {
                    await AuthService().signOut();
                  },
                  child: const Text('Back to Sign In'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
