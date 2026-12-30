import 'package:cloud_firestore/cloud_firestore.dart';

class AnalyticsService {
  final _db = FirebaseFirestore.instance;
  Future<AnalyticsData> load(String companyId, DateTime start, DateTime end) async {
    if (companyId.isEmpty) throw Exception('Missing company ID.');
    final results = await Future.wait([
      _db.collection('attendance').where('companyId', isEqualTo: companyId).where('clockIn', isGreaterThanOrEqualTo: Timestamp.fromDate(start)).where('clockIn', isLessThan: Timestamp.fromDate(end)).get(const GetOptions(source: Source.server)),
      _db.collection('reports').where('companyId', isEqualTo: companyId).where('submittedAt', isGreaterThanOrEqualTo: Timestamp.fromDate(start)).where('submittedAt', isLessThan: Timestamp.fromDate(end)).get(const GetOptions(source: Source.server)),
      _db.collection('users').where('companyId', isEqualTo: companyId).where('role', isEqualTo: 'employee').get(const GetOptions(source: Source.server)),
    ]);
    return AnalyticsData(results[0].docs.map((d) => d.data()).toList(), results[1].docs.map((d) => d.data()).toList(), {for(final d in results[2].docs) d.id: d.data()});
  }
}

class EmployeeStats {
  EmployeeStats(this.id, this.name, this.department);
  final String id, name, department;
  int shifts = 0, completed = 0, reports = 0, reviewed = 0, minutes = 0;
}
class AnalyticsData {
  AnalyticsData(this.attendance, this.reports, this.profiles);
  final List<Map<String,dynamic>> attendance, reports;
  final Map<String,Map<String,dynamic>> profiles;
  static DateTime? date(dynamic v) => v is Timestamp ? v.toDate().toLocal() : null;
  static int? duration(Map<String,dynamic> d) {
    final a = date(d['clockIn']), b = date(d['clockOut']);
    if(d['status'] != 'completed' || a == null || b == null || b.isBefore(a)) return null;
    return b.difference(a).inMinutes;
  }
  int get minutes => attendance.fold(0, (int n, d) => n + (duration(d) ?? 0));
  int get completed => attendance.where((d) => duration(d) != null).length;
  int get ongoing => attendance.where((d) => d['status'] == 'working').length;
  int get reviewed => reports.where((d) => d['status'] == 'reviewed').length;
  int get pending => reports.where((d) => d['status'] == 'submitted').length;
  List<EmployeeStats> get employees {
    final map = <String,EmployeeStats>{};
    EmployeeStats row(String uid, Map<String,dynamic> d) {
      final p = profiles[uid] ?? d;
      return map.putIfAbsent(uid, () => EmployeeStats('${p['employeeId'] ?? uid}', '${p['fullName'] ?? 'Unknown'}', '${p['department'] ?? 'Unassigned'}'));
    }
    profiles.forEach((uid,p) => row(uid,p));
    for(final d in attendance) {
      final r = row('${d['userId']}',d); r.shifts++;
      final m = duration(d); if(m != null) {r.completed++; r.minutes += m;}
    }
    for(final d in reports) {final r = row('${d['userId']}',d); r.reports++; if(d['status']=='reviewed') r.reviewed++;}
    return map.values.toList()..sort((a,b)=>b.minutes.compareTo(a.minutes));
  }
}
