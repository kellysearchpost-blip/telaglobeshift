import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class AdminReportService {
  final _db = FirebaseFirestore.instance;
  Stream<QuerySnapshot<Map<String, dynamic>>> reports(String companyId) =>
      _db.collection('reports').where('companyId', isEqualTo: companyId)
          .snapshots(includeMetadataChanges: true);

  Future<void> review({required String companyId, required String reportId,
      required String feedback}) async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) throw Exception('Please sign in again.');
    if (feedback.trim().length > 3000) throw Exception('Feedback is too long.');
    final ref = _db.collection('reports').doc(reportId);
    await _db.runTransaction((tx) async {
      final doc = await tx.get(ref);
      final data = doc.data();
      if (data == null || data['companyId'] != companyId) {
        throw Exception('Report not found.');
      }
      if (data['status'] != 'submitted') throw Exception('Report already reviewed.');
      tx.update(ref, {
        'status': 'reviewed', 'adminFeedback': feedback.trim(),
        'reviewedAt': FieldValue.serverTimestamp(), 'reviewedBy': uid,
      });
    });
  }
}
