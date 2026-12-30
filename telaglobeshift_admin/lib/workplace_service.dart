
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class WorkplaceService {
  final FirebaseFirestore _db =
      FirebaseFirestore.instance;

  final FirebaseAuth _auth =
      FirebaseAuth.instance;

  // ==========================================
  // GET COMPANY WORKPLACES
  // ==========================================

  Stream<QuerySnapshot<Map<String, dynamic>>>
      workplaces(String companyId) {
    return _db
        .collection('workplaces')
        .where('companyId', isEqualTo: companyId)
        .snapshots(includeMetadataChanges: true);
  }

  // ==========================================
  // VERIFY ADMINISTRATOR
  // ==========================================

  Future<String> _verifyAdmin(
    String companyId,
  ) async {
    final user = _auth.currentUser;

    if (user == null) {
      throw Exception(
        'Administrator is not signed in.',
      );
    }

    final document = await _db
        .collection('users')
        .doc(user.uid)
        .get(const GetOptions(source: Source.server));

    final data = document.data();

    if (data == null ||
        data['role'] != 'admin' ||
        data['active'] != true ||
        data['companyId'] != companyId) {
      throw Exception(
        'You are not authorized to manage workplaces.',
      );
    }

    return user.uid;
  }

  // ==========================================
  // VALIDATE WORKPLACE
  // ==========================================

  void _validate({
    required String name,
    required String address,
    required double latitude,
    required double longitude,
    required int radiusMeters,
  }) {
    if (name.trim().isEmpty ||
        name.trim().length > 120) {
      throw Exception(
        'Enter a valid workplace name.',
      );
    }

    if (address.trim().isEmpty ||
        address.trim().length > 300) {
      throw Exception(
        'Enter a valid workplace address.',
      );
    }

    if (!latitude.isFinite ||
        latitude < -90 ||
        latitude > 90) {
      throw Exception('Invalid latitude.');
    }

    if (!longitude.isFinite ||
        longitude < -180 ||
        longitude > 180) {
      throw Exception('Invalid longitude.');
    }

    if (radiusMeters < 25 ||
        radiusMeters > 5000) {
      throw Exception(
        'Radius must be between 25 and 5000 metres.',
      );
    }
  }

  // ==========================================
  // CREATE WORKPLACE
  // ==========================================

  Future<void> createWorkplace({
    required String companyId,
    required String name,
    required String address,
    required double latitude,
    required double longitude,
    required int radiusMeters,
    required bool active,
  }) async {
    _validate(
      name: name,
      address: address,
      latitude: latitude,
      longitude: longitude,
      radiusMeters: radiusMeters,
    );

    final adminUid =
        await _verifyAdmin(companyId);

    await _db.collection('workplaces').add({
      'companyId': companyId,
      'name': name.trim(),
      'address': address.trim(),
      'location': GeoPoint(latitude, longitude),
      'radiusMeters': radiusMeters,
      'active': active,
      'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
      'createdBy': adminUid,
    });
  }

  // ==========================================
  // UPDATE WORKPLACE
  // ==========================================

  Future<void> updateWorkplace({
    required String workplaceId,
    required String companyId,
    required String name,
    required String address,
    required double latitude,
    required double longitude,
    required int radiusMeters,
  }) async {
    _validate(
      name: name,
      address: address,
      latitude: latitude,
      longitude: longitude,
      radiusMeters: radiusMeters,
    );

    await _verifyAdmin(companyId);

    final ref = _db
        .collection('workplaces')
        .doc(workplaceId);

    await _db.runTransaction((transaction) async {
      final document = await transaction.get(ref);
      final data = document.data();

      if (data == null ||
          data['companyId'] != companyId) {
        throw Exception('Workplace not found.');
      }

      transaction.update(ref, {
        'name': name.trim(),
        'address': address.trim(),
        'location': GeoPoint(latitude, longitude),
        'radiusMeters': radiusMeters,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    });
  }

  // ==========================================
  // ACTIVATE OR DEACTIVATE WORKPLACE
  // ==========================================

  Future<void> setWorkplaceActive({
    required String workplaceId,
    required String companyId,
    required bool active,
  }) async {
    await _verifyAdmin(companyId);

    final ref = _db
        .collection('workplaces')
        .doc(workplaceId);

    await _db.runTransaction((transaction) async {
      final document = await transaction.get(ref);
      final data = document.data();

      if (data == null ||
          data['companyId'] != companyId) {
        throw Exception('Workplace not found.');
      }

      transaction.update(ref, {
        'active': active,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    });
  }

  // ==========================================
  // ERROR HANDLING
  // ==========================================

  String errorMessage(Object error) {
    if (error is FirebaseException) {
      switch (error.code) {
        case 'permission-denied':
          return 'Access denied. Check Firestore rules.';

        case 'unavailable':
          return 'Check your internet connection.';

        case 'not-found':
          return 'Workplace not found.';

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
