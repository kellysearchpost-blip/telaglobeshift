import 'dart:convert';
import 'dart:typed_data';
import 'package:file_saver/file_saver.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:pdf/pdf.dart';
import 'package:printing/printing.dart';
import 'analytics_service.dart';

class ExportService {
  static String cell(Object? value) {
    var s = '${value ?? ''}';
    if(RegExp(r'^\s*[=+\-@]|^[\t\r\n]').hasMatch(s)) s = "'$s";
    return '"${s.replaceAll('"', '""')}"';
  }
  static String stamp(dynamic v) => AnalyticsData.date(v)?.toIso8601String() ?? '';
  static Future<void> csv(String name, List<List<Object?>> rows) async {
    final bytes = Uint8List.fromList(utf8.encode('\uFEFF${rows.map((r)=>r.map(cell).join(',')).join('\r\n')}'));
    await FileSaver.instance.saveFile(name: name, bytes: bytes, fileExtension: 'csv', mimeType: MimeType.csv);
  }
  static Future<void> attendance(AnalyticsData d) => csv('telaglobeshift_attendance', [
    ['Employee ID','Name','Clock in (local)','Clock out (local)','Completed minutes','Status','Workplace ID'],
    for(final r in d.attendance) [r['employeeId'],r['fullName'],stamp(r['clockIn']),stamp(r['clockOut']),AnalyticsData.duration(r),r['status'],r['workplaceId']],
  ]);
  static Future<void> reports(AnalyticsData d) => csv('telaglobeshift_work_reports', [
    ['Employee ID','Name','Department','Title','Completed tasks','Challenges','Pending tasks','Submitted (local)','Status','Feedback','Reviewed (local)','Reviewer UID'],
    for(final r in d.reports) [r['employeeId'],r['fullName'],r['department'],r['title'],r['completedTasks'],r['challenges'],r['pendingTasks'],stamp(r['submittedAt']),r['status'],r['adminFeedback'],stamp(r['reviewedAt']),r['reviewedBy']],
  ]);
  static Future<void> summary(AnalyticsData d) => csv('telaglobeshift_summary', [
    ['Employee ID','Name','Department','Shifts','Completed shifts','Completed hours','Reports','Reviewed'],
    for(final r in d.employees) [r.id,r.name,r.department,r.shifts,r.completed,(r.minutes/60).toStringAsFixed(2),r.reports,r.reviewed],
  ]);
  static Future<void> pdf(AnalyticsData d, String period) async {
    final doc = pw.Document();
    final font = await PdfGoogleFonts.notoSansRegular();
    final bold = await PdfGoogleFonts.notoSansBold();
    doc.addPage(pw.MultiPage(pageFormat: PdfPageFormat.a4.landscape, theme: pw.ThemeData.withFont(base: font,bold:bold), build: (context)=>[
      pw.Text('TelaglobeShift | Workforce summary',style: pw.TextStyle(fontSize:22,fontWeight:pw.FontWeight.bold,color:PdfColor.fromHex('#087F5B'))),
      pw.Text(period),pw.SizedBox(height:12),
      pw.Text('Completed hours: ${(d.minutes/60).toStringAsFixed(2)} | Completed shifts: ${d.completed} | Reports: ${d.reports.length} | Reviewed: ${d.reviewed}'),
      pw.Text('Shifts counted by clock-in date; no break deductions.'),pw.SizedBox(height:12),
      pw.TableHelper.fromTextArray(headers:['ID','Employee','Department','Shifts','Hours','Reports','Reviewed'],data:[for(final r in d.employees) [r.id,r.name,r.department,'${r.shifts}',(r.minutes/60).toStringAsFixed(2),'${r.reports}','${r.reviewed}']],headerDecoration: const pw.BoxDecoration(color:PdfColors.grey200),cellStyle:const pw.TextStyle(fontSize:9)),
    ],footer:(context)=>pw.Text('Page ${context.pageNumber} of ${context.pagesCount}')));
    final bytes = await doc.save();
    await Printing.layoutPdf(onLayout: (_) async => bytes, name:'TelaglobeShift_summary.pdf');
  }
}
