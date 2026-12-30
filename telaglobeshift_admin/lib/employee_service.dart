
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import 'firebase_options.dart';

class EmployeeService {
  final FirebaseFirestore _db =
      FirebaseFirestore.instance;

  final FirebaseAuth _auth =
      FirebaseAuth.instance;

  // ==========================================
  // GET COMPANY EMPLOYEES
  // ==========================================

  Stream<QuerySnapshot<Map<String, dynamic>>>
      employees(String companyId) {
    return _db
        .collection('users')
        .where('companyId', isEqualTo: companyId)
        .where('role', isEqualTo: 'employee')
        .snapshots(includeMetadataChanges: true);
  }

  // ==========================================
  // GET ACTIVE SHIFTS
  // ==========================================

  Stream<QuerySnapshot<Map<String, dynamic>>>
      activeShifts(String companyId) {
    return _db
        .collection('active_shifts')
        .where('companyId', isEqualTo: companyId)
        .snapshots(includeMetadataChanges: true);
  }

  // ==========================================
  // REGISTER NEW EMPLOYEE
  // ==========================================

  Future<void> _validateAssignment(String companyId, String mode, List<String> ids) async {
    if (mode == 'flexible' && ids.isEmpty) return;
    if (mode != 'restricted' || ids.length != 1 || ids.first.isEmpty || ids.first.contains('/')) {
      throw Exception('Select one active workplace or use flexible attendance.');
    }
    final office = await _db.collection('workplaces').doc(ids.first)
        .get(const GetOptions(source: Source.server));
    if (office.data()?['companyId'] != companyId || office.data()?['active'] != true) {
      throw Exception('Assigned workplace is not active or available.');
    }
  }

  Future<void> createEmployee({
    required String companyId,
    required String fullName,
    required String email,
    required String employeeId,
    required String department,
    required String password,
    required bool active,
    String attendanceMode = 'flexible',
    List<String> workplaceIds = const [],
  }) async {
    final admin = _auth.currentUser;

    if (admin == null) {
      throw Exception('Administrator is not signed in.');
    }

    final name = fullName.trim();
    final employeeEmail = email.trim().toLowerCase();
    final id = employeeId.trim().toUpperCase();
    final dept = department.trim();

    if (name.isEmpty || name.length > 120) {
      throw Exception('Enter a valid employee name.');
    }

    if (employeeEmail.isEmpty ||
        employeeEmail.length > 254 ||
        !employeeEmail.contains('@')) {
      throw Exception('Enter a valid email address.');
    }

    if (id.isEmpty || id.length > 50) {
      throw Exception('Enter a valid employee ID.');
    }

    if (dept.isEmpty || dept.length > 100) {
      throw Exception('Enter a valid department.');
    }

    if (password.length < 8) {
      throw Exception(
        'Password must contain at least 8 characters.',
      );
    }

    // Verify administrator permissions.

    final adminDocument = await _db
        .collection('users')
        .doc(admin.uid)
        .get(const GetOptions(source: Source.server));

    final adminData = adminDocument.data();

    if (adminData == null ||
        adminData['role'] != 'admin' ||
        adminData['active'] != true ||
        adminData['companyId'] != companyId) {
      throw Exception(
        'You are not authorized to register employees.',
      );
    }

    await _validateAssignment(companyId, attendanceMode, workplaceIds);

    // Check for an existing employee ID.

    final existing = await _db
        .collection('users')
        .where('companyId', isEqualTo: companyId)
        .where('role', isEqualTo: 'employee')
        .where('employeeId', isEqualTo: id)
        .limit(1)
        .get(const GetOptions(source: Source.server));

    if (existing.docs.isNotEmpty) {
      throw Exception(
        'This employee ID is already in use.',
      );
    }

    FirebaseApp? secondaryApp;
    FirebaseAuth? secondaryAuth;
    User? createdUser;

    bool profileWriteStarted = false;

    try {
      // Create a separate Firebase instance.
      // The administrator remains signed in.

      secondaryApp = await Firebase.initializeApp(
        name: 'employee_registration_'
            '${DateTime.now().microsecondsSinceEpoch}',
        options: DefaultFirebaseOptions.currentPlatform,
      );

      secondaryAuth = FirebaseAuth.instanceFor(
        app: secondaryApp,
      );

      // Create employee authentication account.

      final credential =
          await secondaryAuth.createUserWithEmailAndPassword(
        email: employeeEmail,
        password: password,
      );

      createdUser = credential.user;

      if (createdUser == null) {
        throw Exception(
          'Unable to create employee account.',
        );
      }

      if (_auth.currentUser?.uid != admin.uid) {
        throw Exception(
          'Administrator session has changed.',
        );
      }

      // Create the Firestore employee profile using
      // the primary administrator Firebase instance.

      final profileRef = _db
          .collection('users')
          .doc(createdUser.uid);

      profileWriteStarted = true;

      await profileRef.set({
        'fullName': name,
        'email': employeeEmail,
        'employeeId': id,
        'department': dept,
        'companyId': companyId,
        'role': 'employee',
        'active': active,
        'attendanceMode': attendanceMode,
        'workplaceIds': workplaceIds,
      });

    } catch (error) {
      final originalError = error is FirebaseException
          ? '${error.plugin}/${error.code}: ${error.message ?? errorMessage(error)}'
          : errorMessage(error);

      if (createdUser != null) {
        bool safeToDelete = !profileWriteStarted;

        if (profileWriteStarted && secondaryApp != null) {
          try {
            // The new user can read its own profile, even
            // when the document does not yet exist.
            final profile = await FirebaseFirestore.instanceFor(
              app: secondaryApp,
            ).collection('users').doc(createdUser.uid).get(
              const GetOptions(source: Source.server),
            );

            final data = profile.data();
            if (data != null &&
                data['companyId'] == companyId &&
                data['role'] == 'employee' &&
                data['email'] == employeeEmail &&
                data['employeeId'] == id &&
                data['fullName'] == name &&
                data['department'] == dept &&
                data['active'] == active &&
                data['attendanceMode'] == attendanceMode &&
                data['workplaceIds'] is List &&
                (data['workplaceIds'] as List).length == workplaceIds.length &&
                (data['workplaceIds'] as List).toSet().containsAll(workplaceIds)) {
              return;
            }

            // Only clean up after an explicit rejected write
            // and a confirmed missing profile.
            safeToDelete = !profile.exists &&
                error is FirebaseException &&
                error.code == 'permission-denied';
          } catch (_) {
            safeToDelete = false;
          }
        }

        if (safeToDelete) {
          try {
            await createdUser.delete();
          } catch (_) {
            throw Exception(
              '$originalError. Account cleanup failed. '
              'Contact support before retrying.',
            );
          }
        } else {
          throw Exception(
            '$originalError. Registration could not be confirmed. '
            'Check the employee list and contact support before retrying.',
          );
        }
      }

      throw Exception(originalError);

    } finally {
      // Clean up the secondary instance without
      // affecting the administrator session.

      try {
        await secondaryAuth?.signOut();
      } catch (_) {}

      try {
        await secondaryApp?.delete();
      } catch (_) {}
    }
  }

  // ==========================================
  // UPDATE EMPLOYEE
  // ==========================================

  Future<void> updateEmployee({
    required String uid,
    required String companyId,
    required String fullName,
    required String department,
    required String attendanceMode,
    required List<String> workplaceIds,
  }) async {
    final name = fullName.trim();
    final dept = department.trim();

    if (name.isEmpty || name.length > 120) {
      throw Exception('Enter a valid employee name.');
    }

    if (dept.isEmpty || dept.length > 100) {
      throw Exception('Enter a valid department.');
    }

    await _validateAssignment(companyId, attendanceMode, workplaceIds);
    final ref = _db.collection('users').doc(uid);

    await _db.runTransaction((transaction) async {
      final document = await transaction.get(ref);
      final data = document.data();

      if (data == null ||
          data['companyId'] != companyId ||
          data['role'] != 'employee') {
        throw Exception('Employee not found.');
      }

      transaction.update(ref, {
        'fullName': name,
        'department': dept,
        'attendanceMode': attendanceMode,
        'workplaceIds': workplaceIds,
      });
    });
  }

  // ==========================================
  // ACTIVATE OR DEACTIVATE EMPLOYEE
  // ==========================================

  Future<void> setEmployeeActive({
    required String uid,
    required String companyId,
    required bool active,
  }) async {
    final ref = _db.collection('users').doc(uid);

    await _db.runTransaction((transaction) async {
      final document = await transaction.get(ref);
      final data = document.data();

      if (data == null ||
          data['companyId'] != companyId ||
          data['role'] != 'employee') {
        throw Exception('Employee not found.');
      }

      transaction.update(ref, {
        'active': active,
      });
    });
  }

  // ==========================================
  // ERROR HANDLING
  // ==========================================

  String errorMessage(Object error) {
    if (error is FirebaseAuthException) {
      switch (error.code) {
        case 'email-already-in-use':
          return 'This email address is already registered.';

        case 'invalid-email':
          return 'Enter a valid email address.';

        case 'weak-password':
          return 'Please choose a stronger password.';

        case 'operation-not-allowed':
          return 'Email and password registration '
              'is not enabled.';

        case 'network-request-failed':
          return 'Check your internet connection.';

        case 'too-many-requests':
          return 'Too many registration attempts. '
              'Please try again later.';

        default:
          return error.message ??
              'Unable to register employee.';
      }
    }

    if (error is FirebaseException) {
      switch (error.code) {
        case 'permission-denied':
          return 'Access denied. Check administrator '
              'permissions and Firestore rules.';

        case 'unavailable':
          return 'Unable to connect. '
              'Check your internet connection.';

        case 'failed-precondition':
          return error.message ??
              'A required Firestore index is missing.';

        case 'not-found':
          return 'Employee record not found.';

        default:
          return error.message ??
              'Unable to complete the operation.';
      }
    }

    return error.toString().replaceFirst(
      'Exception: ',
      '',
    );
  }
}
