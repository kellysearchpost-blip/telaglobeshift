
import 'package:cloud_firestore/cloud_firestore.dart';

class AdminAttendanceService {
  final FirebaseFirestore _db =
      FirebaseFirestore.instance;

  // ==========================================
  // ATTENDANCE RECORDS BY DATE
  // ==========================================

  Stream<QuerySnapshot<Map<String, dynamic>>>
      attendanceRecords({
    required String companyId,
    required DateTime startDate,
    required DateTime endDate,
  }) {
    return _db
        .collection('attendance')
        .where('companyId', isEqualTo: companyId)
        .where(
          'clockIn',
          isGreaterThanOrEqualTo:
              Timestamp.fromDate(startDate),
        )
        .where(
          'clockIn',
          isLessThan: Timestamp.fromDate(endDate),
        )
        .orderBy('clockIn', descending: true)
        .snapshots(includeMetadataChanges: true);
  }

  // ==========================================
  // COMPANY EMPLOYEES
  // ==========================================

  Stream<QuerySnapshot<Map<String, dynamic>>>
      employees(String companyId) {
    return _db
        .collection('users')
        .where('companyId', isEqualTo: companyId)
        .where('role', isEqualTo: 'employee')
        .where('active', isEqualTo: true)
        .snapshots(includeMetadataChanges: true);
  }

  // ==========================================
  // CURRENT ACTIVE SHIFTS
  // ==========================================

  Stream<QuerySnapshot<Map<String, dynamic>>>
      activeShifts(String companyId) {
    return _db
        .collection('active_shifts')
        .where('companyId', isEqualTo: companyId)
        .snapshots(includeMetadataChanges: true);
  }

  // ==========================================
  // TIMESTAMP CONVERSION
  // ==========================================

  DateTime? toDateTime(dynamic value) {
    if (value is Timestamp) {
      return value.toDate().toLocal();
    }

    return null;
  }

  // ==========================================
  // WORKING HOURS CALCULATION
  // ==========================================

  Duration workingDuration(
    Map<String, dynamic> data, {
    DateTime? now,
  }) {
    final clockIn = toDateTime(data['clockIn']);
    final clockOut = toDateTime(data['clockOut']);

    if (clockIn == null) {
      return Duration.zero;
    }

    if (clockOut == null &&
        data['status'] != 'working') {
      return Duration.zero;
    }

    final end = clockOut ?? now ?? DateTime.now();

    final duration = end.difference(clockIn);

    return duration.isNegative
        ? Duration.zero
        : duration;
  }

  // ==========================================
  // FORMAT WORKING HOURS
  // ==========================================

  String formatDuration(Duration duration) {
    final hours = duration.inHours;

    final minutes =
        duration.inMinutes.remainder(60);

    return '${hours}h ${minutes.toString().padLeft(2, '0')}m';
  }

  // ==========================================
  // ERROR HANDLING
  // ==========================================

  String errorMessage(Object error) {
    if (error is FirebaseException) {
      switch (error.code) {
        case 'permission-denied':
          return 'You do not have permission to '
              'access these attendance records.';

        case 'failed-precondition':
          return error.message ??
              'A required Firestore index is missing.';

        case 'unavailable':
          return 'Unable to connect to Firebase. '
              'Check your internet connection.';

        default:
          return error.message ??
              'Unable to load attendance records.';
      }
    }

    return error.toString();
  }
}
