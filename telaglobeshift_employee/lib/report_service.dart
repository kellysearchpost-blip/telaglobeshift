
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class ReportService {
  final FirebaseFirestore _db =
      FirebaseFirestore.instance;

  String get uid =>
      FirebaseAuth.instance.currentUser!.uid;

  Future<void> submitReport({
    required String title,
    required String completedTasks,
    required String challenges,
    required String pendingTasks,
  }) async {
    final userId = uid;

    final profile = await _db
        .collection('users')
        .doc(userId)
        .get();

    final employee = profile.data();

    if (employee == null ||
        employee['active'] != true ||
        employee['role'] != 'employee') {
      throw Exception('Invalid employee account.');
    }

    if (title.trim().isEmpty ||
        completedTasks.trim().isEmpty) {
      throw Exception(
        'Title and completed tasks are required.',
      );
    }

    await _db.collection('reports').add({
      'userId': userId,
      'employeeId': employee['employeeId'],
      'fullName': employee['fullName'],
      'companyId': employee['companyId'],
      'department': employee['department'],
      'title': title.trim(),
      'completedTasks': completedTasks.trim(),
      'challenges': challenges.trim(),
      'pendingTasks': pendingTasks.trim(),
      'submittedAt': FieldValue.serverTimestamp(),
      'status': 'submitted',
      'adminFeedback': null,
      'reviewedAt': null,
      'reviewedBy': null,
    });
  }

  Stream<QuerySnapshot<Map<String, dynamic>>>
      reportHistory() async* {
    final userId = uid;

    final profile = await _db
        .collection('users')
        .doc(userId)
        .get();

    final companyId = profile.data()?['companyId'];

    yield* _db
        .collection('reports')
        .where('userId', isEqualTo: userId)
        .where('companyId', isEqualTo: companyId)
        .snapshots();
  }
}
