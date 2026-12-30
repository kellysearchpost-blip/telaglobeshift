import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:fl_chart/fl_chart.dart';
import 'analytics_service.dart';
import 'export_service.dart';

class AnalyticsPage extends StatefulWidget {
  const AnalyticsPage({super.key,required this.admin});
  final Map<String,dynamic> admin;
  @override State<AnalyticsPage> createState()=>_AnalyticsPageState();
}
class _AnalyticsPageState extends State<AnalyticsPage> {
  final service=AnalyticsService();
  static const green=Color(0xFF087F5B);
  late DateTime start,end;
  late Future<AnalyticsData> future;
  String period='This month';
  bool exporting=false;
  DateTime day(DateTime d)=>DateTime(d.year,d.month,d.day);
  DateTime plus(DateTime d,int n)=>DateTime(d.year,d.month,d.day+n);
  @override void initState(){super.initState(); setRange('This month');}
  void setRange(String value){
    final now=DateTime.now(), today=day(DateTime.now());
    period=value;
    if(value=='Today'){start=today;end=plus(today,1);}
    else if(value=='This week'){start=plus(today,1-today.weekday);end=plus(start,7);}
    else {start=DateTime(now.year,now.month);end=DateTime(now.year,now.month+1);}
    reload();
  }
  void reload(){future=service.load(widget.admin['companyId'] as String,start,end);}
  String get range=>'${DateFormat.yMMMd().format(start)} – ${DateFormat.yMMMd().format(plus(end,-1))}';
  Future<void> custom() async {
    final picked=await showDateRangePicker(context:context,firstDate:DateTime(2020),lastDate:DateTime.now(),initialDateRange:DateTimeRange(start:day(DateTime.now()),end:day(DateTime.now())));
    if(!mounted||picked==null)return;
    setState((){period='Custom';start=day(picked.start);end=plus(picked.end,1);reload();});
  }
  Future<void> export(AnalyticsData d,String kind) async {
    setState(()=>exporting=true);
    try {
      switch(kind){case 'Attendance CSV':await ExportService.attendance(d);break;case 'Work reports CSV':await ExportService.reports(d);break;case 'Employee summary CSV':await ExportService.summary(d);break;case 'Printable PDF':await ExportService.pdf(d,range);break;}
    } catch(e){if(mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('Export failed: $e')));}
    finally{if(mounted)setState(()=>exporting=false);}
  }
  Widget metric(String label,String value,IconData icon)=>SizedBox(width:175,child:Card(child:Padding(padding:const EdgeInsets.all(16),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Icon(icon,color:green),const SizedBox(height:10),Text(label),Text(value,style:const TextStyle(fontSize:23,fontWeight:FontWeight.bold))]))));
  Widget panel(String title,Widget child)=>Card(child:Padding(padding:const EdgeInsets.all(16),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text(title,style:const TextStyle(fontSize:17,fontWeight:FontWeight.bold)),const SizedBox(height:16),child])));
  @override Widget build(BuildContext context)=>Padding(padding:const EdgeInsets.all(16),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
    const Text('Analytics & Reports',style:TextStyle(fontSize:25,fontWeight:FontWeight.bold)),const Text('Company workforce activity'),const SizedBox(height:12),
    Wrap(spacing:12,runSpacing:8,crossAxisAlignment:WrapCrossAlignment.center,children:[DropdownButton<String>(value:period,items:[for(final v in ['Today','This week','This month','Custom']) DropdownMenuItem(value:v,child:Text(v))],onChanged:exporting?null:(v){if(v=='Custom'){custom();}else if(v!=null){setState(()=>setRange(v));}}),Text(range),IconButton(tooltip:'Refresh',onPressed:exporting?null:()=>setState(reload),icon:const Icon(Icons.refresh))]),
    Expanded(child:FutureBuilder<AnalyticsData>(future:future,builder:(context,s){
      if(s.connectionState!=ConnectionState.done)return const Center(child:CircularProgressIndicator());
      if(s.hasError)return Center(child:SelectableText('Unable to load analytics.\n${s.error}'));
      final d=s.data!;return ListView(children:[
        Align(alignment:Alignment.centerRight,child:PopupMenuButton<String>(enabled:!exporting,onSelected:(v)=>export(d,v),itemBuilder:(_)=>[for(final v in ['Attendance CSV','Work reports CSV','Employee summary CSV','Printable PDF']) PopupMenuItem(value:v,child:Text(v))],child:Padding(padding:const EdgeInsets.all(12),child:Text(exporting?'Exporting…':'Export reports ↓',style:const TextStyle(color:green,fontWeight:FontWeight.bold))))),
        Wrap(spacing:8,runSpacing:8,children:[metric('Completed hours',(d.minutes/60).toStringAsFixed(1),Icons.timer_outlined),metric('Attendance records','${d.attendance.length}',Icons.calendar_today),metric('Average completed shift',d.completed==0?'0 h':'${(d.minutes/60/d.completed).toStringAsFixed(1)} h',Icons.schedule),metric('Work reports','${d.reports.length}',Icons.description_outlined),metric('Ongoing shifts','${d.ongoing}',Icons.timelapse),metric('Reviewed reports','${d.reviewed}',Icons.check_circle_outline)]),
        const SizedBox(height:12),const Text('Full completed shift duration is attributed to clock-in date. Breaks are not deducted.'),
        panel('Completed hours by employee (top 10)',hoursChart(d)),
        panel('Report review status',d.reports.isEmpty?const Text('No reports in this period.'):Column(children:[SizedBox(height:180,child:PieChart(PieChartData(sections:[if(d.reviewed>0) PieChartSectionData(value:d.reviewed.toDouble(),color:green,title:'${d.reviewed}',radius:55),if(d.pending>0) PieChartSectionData(value:d.pending.toDouble(),color:Colors.orange,title:'${d.pending}',radius:55),if(d.reports.length>d.reviewed+d.pending) PieChartSectionData(value:(d.reports.length-d.reviewed-d.pending).toDouble(),color:Colors.grey,title:'Other',radius:55)]))),Text('Reviewed: ${d.reviewed}   •   Pending: ${d.pending}')])),
        panel('Employee summary',SingleChildScrollView(scrollDirection:Axis.horizontal,child:DataTable(columns:[for(final v in ['Employee','Department','Shifts','Hours','Reports','Reviewed']) DataColumn(label:Text(v))],rows:[for(final r in d.employees) DataRow(cells:[DataCell(Text('${r.name}\n${r.id}')),DataCell(Text(r.department)),DataCell(Text('${r.shifts}')),DataCell(Text((r.minutes/60).toStringAsFixed(2))),DataCell(Text('${r.reports}')),DataCell(Text('${r.reviewed}'))])]))),
        panel('Department summary',departmentTable(d)),
      ]);
    }))]));
  Widget hoursChart(AnalyticsData d){final rows=d.employees.where((r)=>r.minutes>0).take(10).toList();if(rows.isEmpty)return const Text('No completed working hours.');return Column(children:[SizedBox(height:220,child:BarChart(BarChartData(minY:0,barGroups:[for(int i=0;i<rows.length;i++) BarChartGroupData(x:i,barRods:[BarChartRodData(toY:rows[i].minutes/60,color:green,width:16)])],titlesData:FlTitlesData(topTitles:const AxisTitles(sideTitles:SideTitles(showTitles:false)),rightTitles:const AxisTitles(sideTitles:SideTitles(showTitles:false)),bottomTitles:AxisTitles(sideTitles:SideTitles(showTitles:true,getTitlesWidget:(v,m)=>Text('${v.toInt()+1}'))))))),for(int i=0;i<rows.length;i++) Text('${i+1}. ${rows[i].name} — ${(rows[i].minutes/60).toStringAsFixed(1)} h')]);}
  Widget departmentTable(AnalyticsData d){final totals=<String,int>{};for(final r in d.employees){totals.update(r.department,(v)=>v+r.minutes,ifAbsent:()=>r.minutes);}return Column(children:[for(final e in totals.entries) ListTile(title:Text(e.key),trailing:Text('${(e.value/60).toStringAsFixed(2)} h'))]);}
}
