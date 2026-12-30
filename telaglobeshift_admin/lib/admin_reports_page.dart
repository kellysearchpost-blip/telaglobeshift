import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:intl/intl.dart';
import 'admin_report_service.dart';

class AdminReportsPage extends StatefulWidget {
  final Map<String, dynamic> admin;
  const AdminReportsPage({super.key, required this.admin});
  @override
  State<AdminReportsPage> createState() => _AdminReportsPageState();
}

class _AdminReportsPageState extends State<AdminReportsPage> {
  final _service = AdminReportService();
  late Stream<QuerySnapshot<Map<String, dynamic>>> _stream;
  String _search = '', _status = 'All', _department = 'All', _period = 'All dates';
  DateTimeRange? _custom;
  String get _company => widget.admin['companyId'] as String;
  @override
  void initState() { super.initState(); _stream = _service.reports(_company); }
  @override
  void didUpdateWidget(covariant AdminReportsPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.admin['companyId'] != _company) {
      _stream = _service.reports(_company); _department = 'All';
    }
  }
  String _text(Map<String, dynamic> d, String key) => d[key]?.toString() ?? '';
  DateTime? _date(Map<String, dynamic> d, String key) {
    final v = d[key]; return v is Timestamp ? v.toDate().toLocal() : null;
  }
  String _format(DateTime? d) => d == null ? 'Pending timestamp' : DateFormat('dd MMM yyyy, HH:mm').format(d);
  bool _inPeriod(DateTime? d) {
    if (_period == 'All dates') return true;
    if (d == null) return false;
    final n = DateTime.now(); final today = DateTime(n.year,n.month,n.day);
    DateTime start = today, end = DateTime(n.year,n.month,n.day+1);
    if (_period == 'This week') { start = DateTime(n.year,n.month,n.day-n.weekday+1); end = DateTime(start.year,start.month,start.day+7); }
    if (_period == 'This month') { start = DateTime(n.year,n.month); end = DateTime(n.year,n.month+1); }
    if (_period == 'Custom' && _custom != null) { start = _custom!.start; final e = _custom!.end; end = DateTime(e.year,e.month,e.day+1); }
    return !d.isBefore(start) && d.isBefore(end);
  }
  Widget _filter(String value, List<String> options, ValueChanged<String?> change) => SizedBox(width: 190, child: DropdownButtonFormField<String>(value: value, isExpanded: true, decoration: const InputDecoration(border: OutlineInputBorder()), items: options.map((s)=>DropdownMenuItem(value:s,child:Text(s,overflow:TextOverflow.ellipsis))).toList(), onChanged:change));
  Future<void> _open(QueryDocumentSnapshot<Map<String,dynamic>> doc) async {
    await showDialog<void>(context:context, barrierDismissible:false, builder: (_) => _ReviewDialog(data:doc.data(), reportId:doc.id, companyId:_company, service:_service));
  }
  Widget _stat(String label,int count,IconData icon) => SizedBox(width:190,child:Card(child:Padding(padding:const EdgeInsets.all(16),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Icon(icon,color:const Color(0xFF087F5B)),Text('$count',style:const TextStyle(fontSize:26,fontWeight:FontWeight.bold)),Text(label)]))));
  @override
  Widget build(BuildContext context) => StreamBuilder<QuerySnapshot<Map<String,dynamic>>>(stream:_stream,builder:(context,snapshot){
    if(snapshot.hasError) return Center(child:Text('Unable to load reports: ${snapshot.error}'));
    if(!snapshot.hasData) return const Center(child:CircularProgressIndicator());
    final all = snapshot.data!.docs.toList();
    all.sort((a,b)=>(_date(b.data(),'submittedAt')?.millisecondsSinceEpoch??0).compareTo(_date(a.data(),'submittedAt')?.millisecondsSinceEpoch??0));
    final departments = all.map((d)=>_text(d.data(),'department')).where((s)=>s.isNotEmpty && s!='All').toSet().toList()..sort();
    final filtered = all.where((doc){ final d=doc.data(); final q=_search.trim().toLowerCase(); return ['fullName','employeeId','title'].any((k)=>_text(d,k).toLowerCase().contains(q)) && (_status=='All'||d['status']==_status) && (_department=='All'||d['department']==_department) && _inPeriod(_date(d,'submittedAt')); }).toList();
    return ListView(padding:const EdgeInsets.all(20),children:[
      Text('Work Reports',style:Theme.of(context).textTheme.headlineSmall),const Text('Manage and review employee work reports'),const SizedBox(height:16),
      if(snapshot.data!.metadata.isFromCache) const Text('Showing cached reports. Connect to the internet for current data.'),
      Wrap(spacing:12,runSpacing:12,children:[_stat('Total reports',all.length,Icons.assignment_outlined),_stat('Pending review',all.where((d)=>d.data()['status']=='submitted').length,Icons.schedule),_stat('Reviewed',all.where((d)=>d.data()['status']=='reviewed').length,Icons.check_circle_outline)]),
      const SizedBox(height:16),TextField(onChanged:(v)=>setState(()=>_search=v),decoration:const InputDecoration(prefixIcon:Icon(Icons.search),hintText:'Search employee, ID or title',border:OutlineInputBorder())),const SizedBox(height:12),
      Wrap(spacing:12,runSpacing:12,children:[_filter(_status,['All','submitted','reviewed'],(v)=>setState(()=>_status=v??'All')),_filter(departments.contains(_department)?_department:'All',['All',...departments],(v)=>setState(()=>_department=v??'All')),_filter(_period,['All dates','Today','This week','This month','Custom'],(v) async {if(v=='Custom'){final n=DateTime.now();final picked=await showDateRangePicker(context:context,firstDate:DateTime(2000),lastDate:DateTime(n.year+1),initialDateRange:_custom);if(!mounted||picked==null)return;setState((){_custom=picked;_period='Custom';});}else{setState(()=>_period=v??'All dates');}})]),
      if(_period=='Custom'&&_custom!=null) Text('${DateFormat.yMMMd().format(_custom!.start)} – ${DateFormat.yMMMd().format(_custom!.end)}'),
      const SizedBox(height:16),Text('${filtered.length} matching reports'),
      if(filtered.isEmpty) const Padding(padding:EdgeInsets.all(32),child:Center(child:Text('No reports found.'))),
      ...filtered.map((doc){final d=doc.data();return Card(child:ListTile(isThreeLine:true,leading:const Icon(Icons.description_outlined,color:Color(0xFF087F5B)),title:Text(_text(d,'title')),subtitle:Text('${_text(d,'fullName')} · ${_text(d,'employeeId')}\n${_format(_date(d,'submittedAt'))} · ${d['status']=='reviewed'?'Reviewed':'Pending review'}'),trailing:const Icon(Icons.chevron_right),onTap:()=>_open(doc)));})
    ]);
  });
}

class _ReviewDialog extends StatefulWidget {
  final Map<String,dynamic> data;
  final String reportId,companyId;
  final AdminReportService service;
  const _ReviewDialog({required this.data,required this.reportId,required this.companyId,required this.service});
  @override State<_ReviewDialog> createState()=>_ReviewDialogState();
}
class _ReviewDialogState extends State<_ReviewDialog> {
  final _feedback=TextEditingController(); bool _saving=false; String? _error;
  @override void dispose(){_feedback.dispose();super.dispose();}
  Widget _section(String title,String key)=>Padding(padding:const EdgeInsets.only(bottom:16),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text(title,style:const TextStyle(fontWeight:FontWeight.bold)),const SizedBox(height:5),SelectableText((widget.data[key]?.toString().trim().isNotEmpty??false)?widget.data[key].toString():'Not provided')]));
  Future<void> _save() async {setState((){_saving=true;_error=null;});try{await widget.service.review(companyId:widget.companyId,reportId:widget.reportId,feedback:_feedback.text);if(mounted)Navigator.of(context).pop();}catch(e){if(mounted)setState((){_saving=false;_error=e.toString();});}}
  @override Widget build(BuildContext context){final reviewed=widget.data['status']=='reviewed';final timestamp=widget.data['reviewedAt'];return PopScope(canPop:!_saving,child:AlertDialog(title:Text(widget.data['title']?.toString()??'Work report'),content:SizedBox(width:560,child:SingleChildScrollView(child:Column(crossAxisAlignment:CrossAxisAlignment.start,mainAxisSize:MainAxisSize.min,children:[_section('Employee','fullName'),_section('Employee ID','employeeId'),_section('Department','department'),_section('Completed tasks','completedTasks'),_section('Challenges','challenges'),_section('Pending tasks','pendingTasks'),if(reviewed)...[_section('Administrator feedback','adminFeedback'),_section('Reviewed by (UID)','reviewedBy'),if(timestamp is Timestamp)Text('Reviewed: ${DateFormat.yMMMd().add_Hm().format(timestamp.toDate().toLocal())}') ]else TextField(controller:_feedback,enabled:!_saving,maxLength:3000,minLines:3,maxLines:6,decoration:const InputDecoration(labelText:'Administrator feedback (optional)',border:OutlineInputBorder())),if(_error!=null)Text(_error!,style:TextStyle(color:Theme.of(context).colorScheme.error))]))),actions:[TextButton(onPressed:_saving?null:()=>Navigator.of(context).pop(),child:Text(reviewed?'Close':'Cancel')),if(!reviewed)FilledButton(onPressed:_saving?null:_save,child:Text(_saving?'Saving...':'Mark as reviewed'))]));}
}
