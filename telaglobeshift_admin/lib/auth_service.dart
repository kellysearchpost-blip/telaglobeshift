
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class AuthService {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _db =
      FirebaseFirestore.instance;

  Stream<User?> get authStateChanges =>
      _auth.authStateChanges();

  User? get currentUser => _auth.currentUser;

  static bool isAuthorizedAdmin(
    Map<String, dynamic>? profile,
  ) {
    if (profile == null) return false;

    final companyId = profile['companyId'];

    return profile['role'] == 'admin' &&
        profile['active'] == true &&
        companyId is String &&
        companyId.trim().isNotEmpty;
  }

  Stream<DocumentSnapshot<Map<String, dynamic>>>
      adminProfile(String uid) {
    return _db.collection('users').doc(uid).snapshots();
  }

  Future<void> signIn({
    required String email,
    required String password,
  }) async {
    final credential =
        await _auth.signInWithEmailAndPassword(
      email: email.trim(),
      password: password,
    );

    try {
      final user = credential.user;

      if (user == null) {
        throw Exception('Unable to authenticate.');
      }

      final document = await _db
          .collection('users')
          .doc(user.uid)
          .get(const GetOptions(source: Source.server));

      if (!isAuthorizedAdmin(document.data())) {
        throw Exception(
          'Access denied. An active administrator '
          'account is required.',
        );
      }
    } catch (_) {
      await _auth.signOut();
      rethrow;
    }
  }

  Future<void> signOut() async {
    await _auth.signOut();
  }

  String errorMessage(Object error) {
    if (error is FirebaseAuthException) {
      switch (error.code) {
        case 'invalid-email':
          return 'Enter a valid email address.';

        case 'user-not-found':
        case 'wrong-password':
        case 'invalid-credential':
          return 'Incorrect email or password.';

        case 'user-disabled':
          return 'This account has been disabled.';

        case 'too-many-requests':
          return 'Too many attempts. Try again later.';

        case 'network-request-failed':
          return 'Check your internet connection.';

        default:
          return error.message ?? 'Authentication failed.';
      }
    }

    return error.toString().replaceFirst(
      'Exception: ',
      '',
    );
  }
}
