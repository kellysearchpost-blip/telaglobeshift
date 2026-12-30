
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'location_service.dart';
import 'package:geolocator/geolocator.dart';

class AttendanceService {
  final FirebaseFirestore _db =
      FirebaseFirestore.instance;

  String get uid =>
      FirebaseAuth.instance.currentUser!.uid;

  Stream<DocumentSnapshot<Map<String, dynamic>>>
      activeShift() {
    return _db
        .collection('active_shifts')
        .doc(uid)
        .snapshots(includeMetadataChanges: true);
  }

  Stream<QuerySnapshot<Map<String, dynamic>>>
    attendanceHistory() async* {
  final userId = uid;

  final profile =
      await _db.collection('users').doc(userId).get();

  final companyId = profile.data()?['companyId'];

  yield* _db
      .collection('attendance')
      .where('userId', isEqualTo: userId)
      .where('companyId', isEqualTo: companyId)
      .snapshots();
}

  Future<void> clockIn(
    Map<String, dynamic> employee,
  ) async {
    final userId = uid;

    final position =
        await LocationService.getCurrentLocation();

    final activeRef =
        _db.collection('active_shifts').doc(userId);

    final attendanceRef =
        _db.collection('attendance').doc();

    await _db.runTransaction((transaction) async {
      final active = await transaction.get(activeRef);

      if (active.exists) {
        throw Exception(
          'You already have an active shift.',
        );
      }

      final profile = await transaction.get(_db.collection('users').doc(userId));
      final current = profile.data();
      if (current == null || current['role'] != 'employee' || current['active'] != true) {
        throw Exception('Your employee account is not active.');
      }
      final mode = current['attendanceMode'] ?? 'flexible';
      String? workplaceId;
      if (mode == 'restricted') {
        final ids = current['workplaceIds'];
        if (ids is! List || ids.length != 1 || ids.first is! String) {
          throw Exception('Ask your administrator to assign a workplace.');
        }
        workplaceId = ids.first as String;
        final workplace = await transaction.get(_db.collection('workplaces').doc(workplaceId));
        final w = workplace.data();
        if (w == null || w['active'] != true || w['companyId'] != current['companyId']) {
          throw Exception('Your assigned workplace is unavailable. Contact your administrator.');
        }
        final center = w['location'];
        final radius = w['radiusMeters'];
        if (center is! GeoPoint || radius is! num || radius < 25 || radius > 5000) {
          throw Exception('Invalid workplace configuration.');
        }
        if (position.accuracy <= 0 || position.accuracy > 30) {
          throw Exception('Location accuracy is too low. Move outdoors and try again.');
        }
        final distance = Geolocator.distanceBetween(position.latitude, position.longitude, center.latitude, center.longitude);
        if (distance + position.accuracy > radius) {
          throw Exception('Workplace not verified. You are approximately ${distance.round()} metres from the workplace. Move closer and try again.');
        }
      } else if (mode != 'flexible') {
        throw Exception('Invalid attendance mode. Contact your administrator.');
      }
      final data = <String, dynamic>{
        'userId': userId,
        'employeeId': current['employeeId'],
        'fullName': current['fullName'],
        'companyId': current['companyId'],
        'workplaceId': workplaceId,
        'clockIn': FieldValue.serverTimestamp(),
        'clockOut': null,
        'clockInLocation': GeoPoint(
          position.latitude,
          position.longitude,
        ),
        'clockInAccuracy': position.accuracy,
        'clockOutLocation': null,
        'clockOutAccuracy': null,
        'status': 'working',
      };

      transaction.set(attendanceRef, data);

      transaction.set(activeRef, {
        'attendanceId': attendanceRef.id,
        'userId': userId,
        'companyId': current['companyId'],
        'clockIn': FieldValue.serverTimestamp(),
      });
    });
  }

  Future<void> clockOut() async {
    final userId = uid;

    final position =
        await LocationService.getCurrentLocation();

    final activeRef =
        _db.collection('active_shifts').doc(userId);

    await _db.runTransaction((transaction) async {
      final active = await transaction.get(activeRef);

      if (!active.exists) {
        throw Exception(
          'You do not have an active shift.',
        );
      }

      final attendanceId =
          active.data()!['attendanceId'] as String;

      final attendanceRef =
          _db.collection('attendance').doc(attendanceId);

      final attendance =
          await transaction.get(attendanceRef);

      if (!attendance.exists ||
          attendance.data()?['status'] != 'working') {
        throw Exception(
          'Unable to find your active attendance record.',
        );
      }

      transaction.update(attendanceRef, {
        'clockOut': FieldValue.serverTimestamp(),
        'clockOutLocation': GeoPoint(
          position.latitude,
          position.longitude,
        ),
        'clockOutAccuracy': position.accuracy,
        'status': 'completed',
      });

      transaction.delete(activeRef);
    });
  }
}
