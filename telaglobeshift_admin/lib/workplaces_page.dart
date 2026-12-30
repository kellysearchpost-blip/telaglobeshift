import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:url_launcher/url_launcher.dart';
import 'app_theme.dart';
import 'workplace_service.dart';

class WorkplacesPage extends StatefulWidget {
  final Map<String, dynamic> admin;
  const WorkplacesPage({super.key, required this.admin});
  @override
  State<WorkplacesPage> createState() => _WorkplacesPageState();
}

class _WorkplacesPageState extends State<WorkplacesPage> {
  final _service = WorkplaceService();
  late Stream<QuerySnapshot<Map<String, dynamic>>> _stream;
  String _search = '';
  bool _busy = false;
  String get companyId => widget.admin['companyId'] as String;
  @override
  void initState() {
    super.initState();
    _stream = _service.workplaces(companyId);
  }
  @override
  void didUpdateWidget(covariant WorkplacesPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.admin['companyId'] != companyId) {
      _stream = _service.workplaces(companyId);
      _search = '';
    }
  }
  void _message(String text) {
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }
  Future<void> _edit([QueryDocumentSnapshot<Map<String, dynamic>>? doc]) async {
    final saved = await showDialog<bool>(context: context, barrierDismissible: false,
      builder: (_) => _WorkplaceDialog(service: _service, companyId: companyId, doc: doc));
    if (saved == true) _message(doc == null ? 'Workplace created.' : 'Workplace updated.');
  }
  Future<void> _toggle(QueryDocumentSnapshot<Map<String, dynamic>> doc) async {
    final active = doc.data()['active'] == true;
    final confirmed = await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(
      title: Text(active ? 'Deactivate workplace?' : 'Activate workplace?'),
      content: Text(active ? 'The workplace record will be preserved. Attendance restrictions are not yet enabled.' : 'Make this workplace active again?'),
      actions: [TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
        FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Confirm'))],));
    if (!mounted || confirmed != true) return;
    setState(() => _busy = true);
    try {
      await _service.setWorkplaceActive(workplaceId: doc.id, companyId: companyId, active: !active);
      _message('Workplace status updated.');
    } catch (e) { _message(_service.errorMessage(e)); }
    finally { if (mounted) setState(() => _busy = false); }
  }
  Future<void> _map(GeoPoint point) async {
    try {
      final ok = await launchUrl(Uri.https('www.google.com', '/maps/search/', {'api':'1','query':'${point.latitude},${point.longitude}'}), mode: LaunchMode.externalApplication, webOnlyWindowName: '_blank');
      if (!ok) _message('Unable to open Google Maps.');
    } catch (_) { _message('Unable to open Google Maps.'); }
  }
  Widget _stat(String label, int count, IconData icon) => Card(child: Padding(padding: const EdgeInsets.all(16), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Icon(icon, color: AppTheme.primary), const SizedBox(height: 8), Text('$count', style: const TextStyle(fontSize: 26, fontWeight: FontWeight.bold)), Text(label)])));
  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(padding: const EdgeInsets.all(20), child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Wrap(alignment: WrapAlignment.spaceBetween, crossAxisAlignment: WrapCrossAlignment.center, runSpacing: 12, children: [
        const Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text('Workplaces', style: TextStyle(fontSize: 28, fontWeight: FontWeight.bold)), Text('Manage company locations and permitted GPS radius.')]),
        FilledButton.icon(onPressed: _busy ? null : () => _edit(), icon: const Icon(Icons.add), label: const Text('Add workplace'))]),
      const SizedBox(height: 20),
      const Text('Workplace restrictions are not yet enforced. GPS attendance recording continues normally.'),
      const SizedBox(height: 16),
      TextField(onChanged: (value) => setState(() => _search = value.trim().toLowerCase()), decoration: const InputDecoration(prefixIcon: Icon(Icons.search), hintText: 'Search workplaces...')),
      const SizedBox(height: 16),
      StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(key: ValueKey(companyId), stream: _stream, builder: (context, snapshot) {
        if (snapshot.hasError) return SelectableText(_service.errorMessage(snapshot.error!));
        if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
        final docs = snapshot.data!.docs.toList()..sort((a,b) => (a.data()['name'] as String).toLowerCase().compareTo((b.data()['name'] as String).toLowerCase()));
        final active = docs.where((d) => d.data()['active'] == true).length;
        final filtered = docs.where((d) => '${d.data()['name']} ${d.data()['address']}'.toLowerCase().contains(_search)).toList();
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          if (snapshot.data!.metadata.isFromCache || snapshot.data!.metadata.hasPendingWrites) const Text('Showing data that may not yet be synchronized.'),
          LayoutBuilder(builder: (_, c) { final stats = [_stat('Total workplaces', docs.length, Icons.business), _stat('Active', active, Icons.check_circle_outline), _stat('Inactive', docs.length-active, Icons.block)]; return c.maxWidth >= 600 ? Row(children: stats.map((w) => Expanded(child:w)).toList()) : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children:stats); }),
          const SizedBox(height: 16),
          if (filtered.isEmpty) const Card(child: Padding(padding: EdgeInsets.all(24), child: Center(child: Text('No workplaces found.')))),
          ...filtered.map((doc) {
            final d = doc.data(); final point = d['location']; final enabled = d['active'] == true;
            return Card(child: Padding(padding: const EdgeInsets.all(16), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [const CircleAvatar(child: Icon(Icons.business)), const SizedBox(width: 12), Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text('${d['name']}', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)), Text('${d['address']}')])), Chip(label: Text(enabled ? 'Active' : 'Inactive'))]),
              const Divider(), Text('Permitted radius: ${d['radiusMeters']} metres'),
              if (point is GeoPoint) SelectableText('${point.latitude.toStringAsFixed(6)}, ${point.longitude.toStringAsFixed(6)}'),
              const SizedBox(height: 8), Wrap(spacing: 8, runSpacing: 8, children: [
                OutlinedButton.icon(onPressed: point is GeoPoint ? () => _map(point) : null, icon: const Icon(Icons.map_outlined), label: const Text('View map')),
                OutlinedButton.icon(onPressed: _busy ? null : () => _edit(doc), icon: const Icon(Icons.edit_outlined), label: const Text('Edit')),
                TextButton(onPressed: _busy ? null : () => _toggle(doc), child: Text(enabled ? 'Deactivate' : 'Activate'))])])));
          })]);
      })]));
  }
}

class _WorkplaceDialog extends StatefulWidget {
  final WorkplaceService service;
  final String companyId;
  final QueryDocumentSnapshot<Map<String, dynamic>>? doc;
  const _WorkplaceDialog({required this.service, required this.companyId, this.doc});
  @override
  State<_WorkplaceDialog> createState() => _WorkplaceDialogState();
}
class _WorkplaceDialogState extends State<_WorkplaceDialog> {
  final _form = GlobalKey<FormState>();
  late final TextEditingController _name, _address, _lat, _lng, _radius;
  bool _saving = false;
  bool _locating = false;
  double? _accuracy;
  String? _locationError;
  bool get _locked => _saving || _locating;

  Future<void> _captureLocation() async {
    if (_locked) return;
    setState(() {
      _locating = true;
      _locationError = null;
      _accuracy = null;
    });
    try {
      if (!kIsWeb) {
        if (!await Geolocator.isLocationServiceEnabled()) {
          throw Exception('Enable location services and try again.');
        }
        var permission = await Geolocator.checkPermission();
        if (permission == LocationPermission.denied) {
          permission = await Geolocator.requestPermission();
        }
        if (permission == LocationPermission.deniedForever) {
          throw Exception('Allow location access in your device settings.');
        }
        if (permission == LocationPermission.denied) {
          throw Exception('Location permission was denied.');
        }
      }
      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 30),
        ),
      );
      if (!mounted) return;
      setState(() {
        _lat.text = position.latitude.toStringAsFixed(7);
        _lng.text = position.longitude.toStringAsFixed(7);
        _accuracy = position.accuracy;
      });
    } catch (e) {
      if (mounted) setState(() {
        _locationError = 'Unable to capture location. Check location permissions, enable GPS and try again. You can also enter coordinates manually. (${e.toString()})';
      });
    } finally {
      if (mounted) setState(() => _locating = false);
    }
  }

  Future<void> _previewLocation() async {
    if (_coordinate(_lat.text, 90) != null ||
        _coordinate(_lng.text, 180) != null) {
      setState(() => _locationError = 'Enter valid latitude and longitude first.');
      return;
    }
    final uri = Uri.https('www.google.com', '/maps/search/', {
      'api': '1',
      'query': '${double.parse(_lat.text.trim())},${double.parse(_lng.text.trim())}',
    });
    try {
      final opened = await launchUrl(uri, mode: LaunchMode.externalApplication,
          webOnlyWindowName: '_blank');
      if (!opened) throw Exception('Map could not be opened.');
    } catch (_) {
      if (mounted) setState(() => _locationError = 'Unable to open Google Maps.');
    }
  }

  bool _active = true;
  String? _error;
  @override
  void initState() {
    super.initState(); final d = widget.doc?.data(); final p = d?['location'];
    _name = TextEditingController(text: d?['name']?.toString() ?? '');
    _address = TextEditingController(text: d?['address']?.toString() ?? '');
    _lat = TextEditingController(text: p is GeoPoint ? '${p.latitude}' : '');
    _lng = TextEditingController(text: p is GeoPoint ? '${p.longitude}' : '');
    _radius = TextEditingController(text: d?['radiusMeters']?.toString() ?? '100');
    _active = d?['active'] != false;
  }
  @override
  void dispose() { for (final c in [_name,_address,_lat,_lng,_radius]) { c.dispose(); } super.dispose(); }
  String? _coordinate(String? value, double limit) { final n = double.tryParse(value?.trim() ?? ''); return n == null || !n.isFinite || n.abs() > limit ? 'Enter a valid coordinate' : null; }
  Future<void> _save() async {
    if (_locked || !_form.currentState!.validate()) return;
    setState(() { _saving = true; _error = null; });
    try {
      final lat = double.parse(_lat.text.trim()), lng = double.parse(_lng.text.trim()); final radius = int.parse(_radius.text.trim());
      if (widget.doc == null) {
        await widget.service.createWorkplace(companyId: widget.companyId, name: _name.text, address: _address.text, latitude: lat, longitude: lng, radiusMeters: radius, active: _active);
      } else {
        await widget.service.updateWorkplace(workplaceId: widget.doc!.id, companyId: widget.companyId, name: _name.text, address: _address.text, latitude: lat, longitude: lng, radiusMeters: radius);
      }
      if (mounted) Navigator.pop(context, true);
    } catch (e) { if (mounted) setState(() => _error = widget.service.errorMessage(e)); }
    finally { if (mounted) setState(() => _saving = false); }
  }
  Widget _field(TextEditingController controller, String label, String? Function(String?) validator, {bool number = false}) => Padding(padding: const EdgeInsets.only(bottom: 12), child: TextFormField(controller: controller, enabled: !_locked, onChanged: (value) {
    if (controller == _lat || controller == _lng) {
      setState(() { _accuracy = null; _locationError = null; });
    }
  }, decoration: InputDecoration(labelText: label), keyboardType: number ? const TextInputType.numberWithOptions(decimal: true, signed: true) : TextInputType.text, validator: validator));
  String? _required(String? value, int max) => (value ?? '').trim().isEmpty || (value ?? '').trim().length > max ? 'Enter 1–$max characters' : null;
  @override
  Widget build(BuildContext context) => PopScope(canPop: !_locked, child: AlertDialog(
    title: Text(widget.doc == null ? 'Add workplace' : 'Edit workplace'),
    content: SizedBox(width: 480, child: SingleChildScrollView(child: Form(key: _form, child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      _field(_name, 'Workplace name', (v) => _required(v,120)),
      _field(_address, 'Address', (v) => _required(v,300)),
      const Text('Stand at the workplace to capture its current location, or enter coordinates manually.'),
      const SizedBox(height: 12),
      OutlinedButton.icon(
        onPressed: _locked ? null : _captureLocation,
        icon: _locating
            ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
            : const Icon(Icons.my_location),
        label: Text(_locating ? 'Capturing location...' : _accuracy == null ? 'Use current location' : 'Recapture location'),
      ),
      const SizedBox(height: 12),
      if (_accuracy != null) ...[
        Text('Estimated location accuracy: ±${_accuracy!.toStringAsFixed(1)} metres',
          style: TextStyle(color: _accuracy! > 30 ? Colors.orange.shade900 : AppTheme.primary, fontWeight: FontWeight.w600)),
        if (_accuracy! > 30)
          const Text('Location may be inaccurate. Try again outdoors or use a smartphone before saving.'),
        const SizedBox(height: 12),
      ],
      if (_locationError != null) ...[
        SelectableText(_locationError!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
        const SizedBox(height: 12),
      ],
      _field(_lat, 'Latitude', (v) => _coordinate(v,90), number:true),
      _field(_lng, 'Longitude', (v) => _coordinate(v,180), number:true),
      OutlinedButton.icon(onPressed: _locked ? null : _previewLocation, icon: const Icon(Icons.map_outlined), label: const Text('Preview location in Google Maps')),
      const SizedBox(height: 12),
      _field(_radius, 'Permitted radius (metres)', (v) { final n = int.tryParse(v?.trim() ?? ''); return n == null || n < 25 || n > 5000 ? 'Enter 25–5000 metres' : null; }, number:true),
      if (widget.doc == null) SwitchListTile(contentPadding: EdgeInsets.zero, title: const Text('Active workplace'), value: _active, onChanged: _locked ? null : (v) => setState(() => _active = v)),
      if (_error != null) SelectableText(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
    ])))), actions: [TextButton(onPressed: _locked ? null : () => Navigator.pop(context), child: const Text('Cancel')), FilledButton(onPressed: _locked ? null : _save, child: Text(_saving ? 'Saving...' : 'Save workplace'))]));
}
