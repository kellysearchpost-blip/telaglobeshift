
import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import 'firebase_options.dart';
import 'app_theme.dart';
import 'auth_service.dart';
import 'login_page.dart';
import 'admin_layout.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );

  runApp(const TelaglobeShiftAdmin());
}

class TelaglobeShiftAdmin extends StatelessWidget {
  const TelaglobeShiftAdmin({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'TelaglobeShift Admin',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      home: const AuthGate(),
    );
  }
}

class AuthGate extends StatefulWidget {
  const AuthGate({super.key});

  @override
  State<AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<AuthGate> {
  final _authService = AuthService();

  late final Stream<User?> _authStream;

  @override
  void initState() {
    super.initState();
    _authStream = _authService.authStateChanges;
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      stream: _authStream,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return const Scaffold(
            body: Center(
              child: Text(
                'Authentication unavailable.',
              ),
            ),
          );
        }

        if (snapshot.connectionState ==
            ConnectionState.waiting) {
          return const LoadingScreen();
        }

        final user = snapshot.data;

        if (user == null) {
          return const LoginPage();
        }

        return AdminProfileGate(
          key: ValueKey(user.uid),
          uid: user.uid,
        );
      },
    );
  }
}

class AdminProfileGate extends StatefulWidget {
  final String uid;

  const AdminProfileGate({
    super.key,
    required this.uid,
  });

  @override
  State<AdminProfileGate> createState() =>
      _AdminProfileGateState();
}

class _AdminProfileGateState
    extends State<AdminProfileGate> {
  final _authService = AuthService();

  late final Stream<
      DocumentSnapshot<Map<String, dynamic>>>
      _profileStream;

  @override
  void initState() {
    super.initState();

    _profileStream =
        _authService.adminProfile(widget.uid);
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<
        DocumentSnapshot<Map<String, dynamic>>>(
      stream: _profileStream,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return _accessDenied(
            'Unable to verify administrator account.',
          );
        }

        if (!snapshot.hasData) {
          return const LoadingScreen();
        }

        final profile = snapshot.data!.data();

        if (!AuthService.isAuthorizedAdmin(profile)) {
          return _accessDenied(
            'An active administrator account is required.',
          );
        }

        return AdminLayout(
          admin: profile!,
        );
      },
    );
  }

  Widget _accessDenied(String message) {
    return Scaffold(
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment:
                MainAxisAlignment.center,
            children: [
              const Icon(
                Icons.lock_outline,
                color: Colors.red,
                size: 60,
              ),

              const SizedBox(height: 20),

              const Text(
                'Access denied',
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

              const SizedBox(height: 24),

              ElevatedButton(
                onPressed: () async {
                  try {
                    await _authService.signOut();
                  } catch (_) {
                    if (!mounted) return;

                    ScaffoldMessenger.of(this.context)
                        .showSnackBar(
                      const SnackBar(
                        content: Text(
                          'Unable to sign out. Try again.',
                        ),
                      ),
                    );
                  }
                },
                child: const Text('Return to login'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class LoadingScreen extends StatelessWidget {
  const LoadingScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      body: Center(
        child: Column(
          mainAxisAlignment:
              MainAxisAlignment.center,
          children: [
            Icon(
              Icons.admin_panel_settings_outlined,
              color: AppTheme.primary,
              size: 60,
            ),

            SizedBox(height: 24),

            CircularProgressIndicator(
              color: AppTheme.primary,
            ),

            SizedBox(height: 18),

            Text('TelaglobeShift Admin'),
          ],
        ),
      ),
    );
  }
}
