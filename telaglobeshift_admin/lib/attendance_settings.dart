import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class AttendanceSettings extends StatefulWidget {
  final String companyId;
  final String mode;
  final String? workplaceId;
  final bool enabled;
  final void Function(String, String?) onChanged;
  const AttendanceSettings({super.key, required this.companyId,
    required this.mode, required this.workplaceId, required this.onChanged,
    this.enabled = true});
  @override
  State<AttendanceSettings> createState() => _AttendanceSettingsState();
}
class _AttendanceSettingsState extends State<AttendanceSettings> {
  late final Future<QuerySnapshot<Map<String, dynamic>>> _offices;
  @override
  void initState() {
    super.initState();
    _offices = FirebaseFirestore.instance.collection('workplaces')
      .where('companyId', isEqualTo: widget.companyId)
      .get(const GetOptions(source: Source.server));
  }
  @override
  Widget build(BuildContext context) {
    return FutureBuilder<QuerySnapshot<Map<String, dynamic>>>(
      future: _offices,
      builder: (context, snapshot) {
        final offices = snapshot.data?.docs.where((d) => d.data()['active'] == true).toList() ?? [];
        final selected = offices.any((d) => d.id == widget.workplaceId) ? widget.workplaceId : null;
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const Text('Attendance settings', style: TextStyle(fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          const Text('Configuration only: GPS restrictions are not enforced yet.'),
          const SizedBox(height: 8),
          DropdownButtonFormField<String>(
            initialValue: widget.mode,
            decoration: const InputDecoration(labelText: 'Attendance mode'),
            items: const [DropdownMenuItem(value: 'flexible', child: Text('Flexible')),
              DropdownMenuItem(value: 'restricted', child: Text('Restricted (planned)'))],
            onChanged: !widget.enabled ? null : (v) {
              if (v != null) widget.onChanged(v, v == 'flexible' ? null : selected);
            },
          ),
          if (widget.mode == 'restricted') ...[
            const SizedBox(height: 12),
            if (snapshot.connectionState == ConnectionState.waiting) const LinearProgressIndicator(),
            if (snapshot.hasError) const Text('Unable to load workplaces. Reopen this dialog to retry.'),
            if (snapshot.hasData && offices.isEmpty) const Text('Register an active workplace first.'),
            DropdownButtonFormField<String>(
              key: ValueKey(selected), initialValue: selected, isExpanded: true,
              decoration: const InputDecoration(labelText: 'Assigned workplace'),
              items: offices.map((d) => DropdownMenuItem(value: d.id,
                child: Text((d.data()['name'] ?? d.id).toString(), overflow: TextOverflow.ellipsis))).toList(),
              onChanged: widget.enabled && offices.isNotEmpty ? (v) => widget.onChanged('restricted', v) : null,
              validator: (_) => selected == null ? 'Select an active workplace or use flexible mode.' : null,
            ),
          ],
        ]);
      },
    );
  }
}
