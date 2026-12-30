
import 'package:cloud_firestore/cloud_firestore.dart';

class DashboardService {
  final FirebaseFirestore _db =
      FirebaseFirestore.instance;

  // ACTIVE EMPLOYEES

  Stream<QuerySnapshot<Map<String, dynamic>>>
      employees(String companyId) {
    return _db
        .collection('users')
        .where('companyId', isEqualTo: companyId)
        .where('role', isEqualTo: 'employee')
        .where('active', isEqualTo: true)
        .snapshots(includeMetadataChanges: true);
  }

  // EMPLOYEES CURRENTLY WORKING

  Stream<QuerySnapshot<Map<String, dynamic>>>
      activeShifts(String companyId) {
    return _db
        .collection('active_shifts')
        .where('companyId', isEqualTo: companyId)
        .snapshots(includeMetadataChanges: true);
  }

  // REPORTS AWAITING ADMIN REVIEW

  Stream<QuerySnapshot<Map<String, dynamic>>>
      pendingReports(String companyId) {
    return _db
        .collection('reports')
        .where('companyId', isEqualTo: companyId)
        .where('status', isEqualTo: 'submitted')
        .snapshots(includeMetadataChanges: true);
  }

  // RECENT ATTENDANCE

  Stream<QuerySnapshot<Map<String, dynamic>>>
      recentAttendance(String companyId) {
    return _db
        .collection('attendance')
        .where('companyId', isEqualTo: companyId)
        .orderBy('clockIn', descending: true)
        .limit(10)
        .snapshots(includeMetadataChanges: true);
  }
}
