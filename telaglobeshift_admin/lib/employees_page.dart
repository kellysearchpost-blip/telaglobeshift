
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import 'app_theme.dart';
import 'employee_service.dart';
import 'add_employee_dialog.dart';
import 'attendance_settings.dart';

class EmployeesPage extends StatefulWidget {
  final Map<String, dynamic> admin;

  const EmployeesPage({
    super.key,
    required this.admin,
  });

  @override
  State<EmployeesPage> createState() =>
      _EmployeesPageState();
}

class _EmployeesPageState extends State<EmployeesPage> {
  final _service = EmployeeService();
  final _searchController = TextEditingController();

  late Stream<QuerySnapshot<Map<String, dynamic>>>
      _employeesStream;

  late Stream<QuerySnapshot<Map<String, dynamic>>>
      _shiftsStream;

  String _search = '';
  String _filter = 'all';

  bool _saving = false;

  String get companyId =>
      widget.admin['companyId'] as String;

  @override
  void initState() {
    super.initState();
    _initializeStreams();
  }

  void _initializeStreams() {
    _employeesStream = _service.employees(companyId);
    _shiftsStream = _service.activeShifts(companyId);
  }

  @override
  void didUpdateWidget(
    covariant EmployeesPage oldWidget,
  ) {
    super.didUpdateWidget(oldWidget);

    if (oldWidget.admin['companyId'] != companyId) {
      _initializeStreams();
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _message(String message) {
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  // ==========================================
  // MAIN PAGE
  // ==========================================

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<
        QuerySnapshot<Map<String, dynamic>>>(
      key: ValueKey('employees-$companyId'),
      stream: _employeesStream,
      builder: (context, snapshot) {
        return SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment:
                CrossAxisAlignment.stretch,
            children: [
              _header(),

              const SizedBox(height: 24),

              if (snapshot.hasError)
                _notice(
                  'Unable to load employees. '
                  'Check Firestore permissions.',
                )
              else if (!snapshot.hasData)
                const Padding(
                  padding: EdgeInsets.all(40),
                  child: Center(
                    child: CircularProgressIndicator(),
                  ),
                )
              else
                _employeeContent(snapshot.data!),
            ],
          ),
        );
      },
    );
  }

  // ==========================================
  // PAGE HEADER
  // ==========================================

  Widget _header() {
    return Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 16,
      runSpacing: 16,
      children: [
        const Column(
          crossAxisAlignment:
              CrossAxisAlignment.start,
          children: [
            Text(
              'Employees',
              style: TextStyle(
                fontSize: 28,
                fontWeight: FontWeight.w800,
                color: AppTheme.textDark,
              ),
            ),
            SizedBox(height: 6),
            Text(
              'Manage your company workforce.',
              style: TextStyle(
                color: AppTheme.textLight,
                fontSize: 14,
              ),
            ),
          ],
        ),

        ElevatedButton.icon(
          onPressed: _saving ? null : _addEmployee,
          icon: const Icon(Icons.person_add_outlined),
          label: const Text('Add employee'),
        ),
      ],
    );
  }

  // ==========================================
  // EMPLOYEE CONTENT
  // ==========================================

  Widget _employeeContent(
    QuerySnapshot<Map<String, dynamic>> snapshot,
  ) {
    final employees = snapshot.docs.toList();

    employees.sort((a, b) {
      final nameA =
          (a.data()['fullName'] ?? '')
              .toString()
              .toLowerCase();

      final nameB =
          (b.data()['fullName'] ?? '')
              .toString()
              .toLowerCase();

      return nameA.compareTo(nameB);
    });

    final total = employees.length;

    final active = employees.where((doc) {
      return doc.data()['active'] == true;
    }).length;

    final inactive = total - active;

    final filtered = employees.where((doc) {
      final data = doc.data();

      final isActive = data['active'] == true;

      if (_filter == 'active' && !isActive) {
        return false;
      }

      if (_filter == 'inactive' && isActive) {
        return false;
      }

      final searchText = [
        data['fullName'],
        data['email'],
        data['employeeId'],
        data['department'],
      ].join(' ').toLowerCase();

      return searchText.contains(_search);
    }).toList();

    return Column(
      crossAxisAlignment:
          CrossAxisAlignment.stretch,
      children: [
        if (snapshot.metadata.isFromCache) ...[
          const Text(
            'Showing cached employee records.',
            style: TextStyle(
              color: AppTheme.textLight,
              fontSize: 12,
            ),
          ),
          const SizedBox(height: 12),
        ],

        _statistics(total, active, inactive),

        const SizedBox(height: 24),

        _searchAndFilter(),

        const SizedBox(height: 20),

        Text(
          '${filtered.length} employees found',
          style: const TextStyle(
            fontSize: 13,
            color: AppTheme.textLight,
          ),
        ),

        const SizedBox(height: 12),

        StreamBuilder<
            QuerySnapshot<Map<String, dynamic>>>(
          key: ValueKey('employee-shifts-$companyId'),
          stream: _shiftsStream,
          builder: (context, shiftsSnapshot) {
            final shiftsReady =
                shiftsSnapshot.hasData &&
                !shiftsSnapshot.hasError &&
                !shiftsSnapshot
                    .data!.metadata.isFromCache;

            final workingIds = shiftsReady
                ? shiftsSnapshot.data!.docs
                    .map((doc) => doc.id)
                    .toSet()
                : <String>{};

            return Column(
              crossAxisAlignment:
                  CrossAxisAlignment.stretch,
              children: [
                if (!shiftsReady) ...[
                  _notice(
                    'Live duty status is unavailable. '
                    'Deactivation is temporarily disabled.',
                  ),
                  const SizedBox(height: 12),
                ],

                if (filtered.isEmpty)
                  _emptyState()
                else
                  LayoutBuilder(
                    builder: (context, constraints) {
                      if (constraints.maxWidth >= 850) {
                        return _employeeTable(
                          filtered,
                          workingIds,
                          shiftsReady,
                        );
                      }

                      return Column(
                        children: filtered.map((doc) {
                          return _employeeCard(
                            doc,
                            workingIds.contains(doc.id),
                            shiftsReady,
                          );
                        }).toList(),
                      );
                    },
                  ),
              ],
            );
          },
        ),
      ],
    );
  }

  // ==========================================
  // EMPLOYEE STATISTICS
  // ==========================================

  Widget _statistics(
    int total,
    int active,
    int inactive,
  ) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns =
            constraints.maxWidth >= 650
                ? 3
                : constraints.maxWidth >= 340
                    ? 2
                    : 1;

        return GridView.count(
          crossAxisCount: columns,
          crossAxisSpacing: 14,
          mainAxisSpacing: 14,
          mainAxisExtent: 130,
          shrinkWrap: true,
          physics:
              const NeverScrollableScrollPhysics(),
          children: [
            _statCard(
              'Total employees',
              total,
              Icons.people_outline,
              AppTheme.primary,
            ),
            _statCard(
              'Active employees',
              active,
              Icons.check_circle_outline,
              AppTheme.primary,
            ),
            _statCard(
              'Inactive employees',
              inactive,
              Icons.person_off_outlined,
              Colors.orange.shade700,
            ),
          ],
        );
      },
    );
  }

  Widget _statCard(
    String label,
    int value,
    IconData icon,
    Color color,
  ) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppTheme.border),
      ),
      child: Column(
        crossAxisAlignment:
            CrossAxisAlignment.start,
        mainAxisAlignment:
            MainAxisAlignment.spaceBetween,
        children: [
          Icon(icon, color: color, size: 25),
          Text(
            '$value',
            style: const TextStyle(
              fontSize: 28,
              fontWeight: FontWeight.w800,
            ),
          ),
          Text(
            label,
            style: const TextStyle(
              fontSize: 12,
              color: AppTheme.textLight,
            ),
          ),
        ],
      ),
    );
  }

  // ==========================================
  // SEARCH AND FILTER
  // ==========================================

  Widget _searchAndFilter() {
    return LayoutBuilder(
      builder: (context, constraints) {
        final search = TextField(
          controller: _searchController,
          onChanged: (value) {
            setState(() {
              _search = value.trim().toLowerCase();
            });
          },
          decoration: InputDecoration(
            hintText: 'Search employees...',
            prefixIcon: const Icon(Icons.search),
            suffixIcon: _search.isNotEmpty
                ? IconButton(
                    onPressed: () {
                      _searchController.clear();
                      setState(() => _search = '');
                    },
                    icon: const Icon(Icons.close),
                  )
                : null,
          ),
        );

        final filter = DropdownButtonFormField<String>(
          initialValue: _filter,
          decoration: const InputDecoration(
            prefixIcon: Icon(Icons.filter_list),
          ),
          items: const [
            DropdownMenuItem(
              value: 'all',
              child: Text('All employees'),
            ),
            DropdownMenuItem(
              value: 'active',
              child: Text('Active'),
            ),
            DropdownMenuItem(
              value: 'inactive',
              child: Text('Inactive'),
            ),
          ],
          onChanged: (value) {
            setState(() => _filter = value ?? 'all');
          },
        );

        if (constraints.maxWidth >= 600) {
          return Row(
            children: [
              Expanded(child: search),
              const SizedBox(width: 16),
              SizedBox(width: 210, child: filter),
            ],
          );
        }

        return Column(
          children: [
            search,
            const SizedBox(height: 12),
            filter,
          ],
        );
      },
    );
  }

  // ==========================================
  // DESKTOP EMPLOYEE TABLE
  // ==========================================

  Widget _employeeTable(
    List<QueryDocumentSnapshot<Map<String, dynamic>>>
        employees,
    Set<String> workingIds,
    bool shiftsReady,
  ) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppTheme.border),
      ),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: DataTable(
          columnSpacing: 26,
          dataRowMinHeight: 70,
          dataRowMaxHeight: 80,
          headingRowColor: const WidgetStatePropertyAll(
            AppTheme.background,
          ),
          columns: const [
            DataColumn(label: Text('Employee')),
            DataColumn(label: Text('Employee ID')),
            DataColumn(label: Text('Department')),
            DataColumn(label: Text('Account')),
            DataColumn(label: Text('Duty status')),
            DataColumn(label: Text('Actions')),
          ],
          rows: employees.map((doc) {
            final data = doc.data();
            final active = data['active'] == true;
            final working = workingIds.contains(doc.id);

            return DataRow(
              cells: [
                DataCell(
                  Row(
                    children: [
                      _avatar(data),
                      const SizedBox(width: 12),
                      Column(
                        mainAxisAlignment:
                            MainAxisAlignment.center,
                        crossAxisAlignment:
                            CrossAxisAlignment.start,
                        children: [
                          Text(
                            _value(data['fullName']),
                            style: const TextStyle(
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          Text(
                            _value(data['email']),
                            style: const TextStyle(
                              fontSize: 11,
                              color: AppTheme.textLight,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                DataCell(
                  Text(_value(data['employeeId'])),
                ),
                DataCell(
                  Text(_value(data['department'])),
                ),
                DataCell(
                  _badge(
                    active ? 'Active' : 'Inactive',
                    active
                        ? AppTheme.primary
                        : Colors.orange.shade700,
                  ),
                ),
                DataCell(
                  _dutyBadge(working, shiftsReady),
                ),
                DataCell(
                  _actions(doc, working, shiftsReady),
                ),
              ],
            );
          }).toList(),
        ),
      ),
    );
  }

  // ==========================================
  // MOBILE EMPLOYEE CARD
  // ==========================================

  Widget _employeeCard(
    QueryDocumentSnapshot<Map<String, dynamic>> doc,
    bool working,
    bool shiftsReady,
  ) {
    final data = doc.data();
    final active = data['active'] == true;

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppTheme.border),
      ),
      child: Column(
        crossAxisAlignment:
            CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              _avatar(data),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment:
                      CrossAxisAlignment.start,
                  children: [
                    Text(
                      _value(data['fullName']),
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 15,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      _value(data['email']),
                      style: const TextStyle(
                        color: AppTheme.textLight,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
              _actions(doc, working, shiftsReady),
            ],
          ),

          const SizedBox(height: 14),
          const Divider(),

          _detail(
            'Employee ID',
            _value(data['employeeId']),
          ),

          _detail(
            'Department',
            _value(data['department']),
          ),

          const SizedBox(height: 10),

          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _badge(
                active ? 'Active' : 'Inactive',
                active
                    ? AppTheme.primary
                    : Colors.orange.shade700,
              ),
              _dutyBadge(working, shiftsReady),
            ],
          ),
        ],
      ),
    );
  }

  // ==========================================
  // EMPLOYEE ACTIONS
  // ==========================================

  Widget _actions(
    QueryDocumentSnapshot<Map<String, dynamic>> doc,
    bool working,
    bool shiftsReady,
  ) {
    final active = doc.data()['active'] == true;

    return PopupMenuButton<String>(
      enabled: !_saving,
      tooltip: 'Employee actions',
      onSelected: (action) async {
        switch (action) {
          case 'view':
            await _viewEmployee(doc);
            break;

          case 'edit':
            await _editEmployee(doc);
            break;

          case 'status':
            await _changeStatus(doc, !active);
            break;
        }
      },
      itemBuilder: (context) => [
        const PopupMenuItem(
          value: 'view',
          child: ListTile(
            leading: Icon(Icons.visibility_outlined),
            title: Text('View profile'),
            contentPadding: EdgeInsets.zero,
          ),
        ),
        const PopupMenuItem(
          value: 'edit',
          child: ListTile(
            leading: Icon(Icons.edit_outlined),
            title: Text('Edit employee'),
            contentPadding: EdgeInsets.zero,
          ),
        ),
        PopupMenuItem(
          value: 'status',
          enabled: !active ||
              (shiftsReady && !working),
          child: ListTile(
            leading: Icon(
              active
                  ? Icons.person_off_outlined
                  : Icons.person_add_alt,
            ),
            title: Text(
              active
                  ? 'Deactivate'
                  : 'Activate',
            ),
            contentPadding: EdgeInsets.zero,
          ),
        ),
      ],
    );
  }

  // ==========================================
  // VIEW EMPLOYEE PROFILE
  // ==========================================

  Future<void> _viewEmployee(
    QueryDocumentSnapshot<Map<String, dynamic>> doc,
  ) async {
    final data = doc.data();

    await showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Employee profile'),
          content: SizedBox(
            width: 430,
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment:
                    CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Center(child: _avatar(data)),
                  const SizedBox(height: 20),

                  _detail(
                    'Full name',
                    _value(data['fullName']),
                  ),
                  _detail(
                    'Employee ID',
                    _value(data['employeeId']),
                  ),
                  _detail(
                    'Email',
                    _value(data['email']),
                  ),
                  _detail(
                    'Department',
                    _value(data['department']),
                  ),
                  _detail(
                    'Company',
                    _value(data['companyId']),
                  ),
                  _detail(
                    'Account status',
                    data['active'] == true
                        ? 'Active'
                        : 'Inactive',
                  ),

                  _detail('Attendance mode', data['attendanceMode'] == 'restricted' ? 'Restricted (not enforced)' : 'Flexible'),
                  const SizedBox(height: 12),

                  const Text(
                    'Firebase UID',
                    style: TextStyle(
                      fontSize: 12,
                      color: AppTheme.textLight,
                    ),
                  ),

                  Row(
                    children: [
                      Expanded(
                        child: SelectableText(
                          doc.id,
                          style: const TextStyle(
                            fontSize: 12,
                          ),
                        ),
                      ),
                      IconButton(
                        tooltip: 'Copy UID',
                        onPressed: () async {
                          await Clipboard.setData(
                            ClipboardData(text: doc.id),
                          );
                          _message('UID copied.');
                        },
                        icon: const Icon(Icons.copy),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () =>
                  Navigator.pop(dialogContext),
              child: const Text('Close'),
            ),
          ],
        );
      },
    );
  }

  // ==========================================
  // EDIT EMPLOYEE
  // ==========================================

  Future<void> _editEmployee(
    QueryDocumentSnapshot<Map<String, dynamic>> doc,
  ) async {
    final data = doc.data();
    final targetCompany = companyId;

    final result =
        await showDialog<Map<String, String>>(
      context: context,
      builder: (context) {
        return _EditEmployeeDialog(
          fullName: _value(data['fullName']),
          department: _value(data['department']),
          companyId: targetCompany,
          mode: data['attendanceMode'] == 'restricted' ? 'restricted' : 'flexible',
          workplaceId: data['workplaceIds'] is List && (data['workplaceIds'] as List).isNotEmpty ? (data['workplaceIds'] as List).first.toString() : null,
        );
      },
    );

    if (!mounted || result == null) return;

    setState(() => _saving = true);

    try {
      await _service.updateEmployee(
        uid: doc.id,
        companyId: targetCompany,
        fullName: result['fullName']!,
        department: result['department']!,
        attendanceMode: result['mode']!,
        workplaceIds: result['mode'] == 'restricted' ? [result['workplaceId']!] : [],
      );

      _message('Employee updated successfully.');
    } catch (e) {
      _message(_service.errorMessage(e));
    } finally {
      if (mounted) {
        setState(() => _saving = false);
      }
    }
  }

  // ==========================================
  // ACTIVATE OR DEACTIVATE
  // ==========================================

  Future<void> _changeStatus(
    QueryDocumentSnapshot<Map<String, dynamic>> doc,
    bool active,
  ) async {
    final name = _value(doc.data()['fullName']);
    final targetCompany = companyId;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: Text(
            active
                ? 'Activate employee'
                : 'Deactivate employee',
          ),
          content: Text(
            active
                ? 'Restore application access for $name?'
                : 'Deactivate $name? The employee will '
                    'lose access to employee functions. '
                    'Existing attendance and reports '
                    'will be preserved.',
          ),
          actions: [
            TextButton(
              onPressed: () =>
                  Navigator.pop(dialogContext, false),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () =>
                  Navigator.pop(dialogContext, true),
              child: Text(
                active ? 'Activate' : 'Deactivate',
              ),
            ),
          ],
        );
      },
    );

    if (!mounted || confirmed != true) return;

    setState(() => _saving = true);

    try {
      await _service.setEmployeeActive(
        uid: doc.id,
        companyId: targetCompany,
        active: active,
      );

      _message(
        active
            ? 'Employee activated successfully.'
            : 'Employee deactivated successfully.',
      );
    } catch (e) {
      _message(_service.errorMessage(e));
    } finally {
      if (mounted) {
        setState(() => _saving = false);
      }
    }
  }

  // ==========================================
  // REGISTER NEW EMPLOYEE
  // ==========================================

  Future<void> _addEmployee() async {
    final created = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (context) => AddEmployeeDialog(
        companyId: companyId,
      ),
    );

    if (!mounted) return;

    if (created == true) {
      _message('Employee registered successfully.');
    }
  }

  // ==========================================
  // UI HELPERS
  // ==========================================

  String _value(dynamic value) {
    final text = value?.toString().trim() ?? '';
    return text.isEmpty ? '—' : text;
  }

  Widget _avatar(Map<String, dynamic> data) {
    final name =
        data['fullName']?.toString().trim() ?? '';

    final initial = name.isNotEmpty
        ? name.substring(0, 1).toUpperCase()
        : '?';

    return CircleAvatar(
      radius: 21,
      backgroundColor: const Color(0xFFE5F3ED),
      child: Text(
        initial,
        style: const TextStyle(
          color: AppTheme.primary,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }

  Widget _badge(String label, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: 10,
        vertical: 6,
      ),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: color,
          fontSize: 11,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }

  Widget _dutyBadge(
    bool working,
    bool shiftsReady,
  ) {
    if (!shiftsReady) {
      return _badge(
        'Unknown',
        AppTheme.textLight,
      );
    }

    return _badge(
      working ? 'On duty' : 'Off duty',
      working
          ? AppTheme.primary
          : AppTheme.textLight,
    );
  }

  Widget _detail(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment:
            CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(
              color: AppTheme.textLight,
              fontSize: 12,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            value,
            style: const TextStyle(
              fontWeight: FontWeight.w600,
              fontSize: 14,
            ),
          ),
        ],
      ),
    );
  }

  Widget _notice(String message) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.orange.shade50,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Text(
        message,
        style: TextStyle(
          color: Colors.orange.shade900,
          fontSize: 13,
        ),
      ),
    );
  }

  Widget _emptyState() {
    return Container(
      padding: const EdgeInsets.all(40),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppTheme.border),
      ),
      child: const Column(
        children: [
          Icon(
            Icons.people_outline,
            size: 52,
            color: AppTheme.textLight,
          ),
          SizedBox(height: 16),
          Text(
            'No employees found',
            style: TextStyle(
              fontWeight: FontWeight.w700,
              fontSize: 17,
            ),
          ),
          SizedBox(height: 8),
          Text(
            'Register an employee or change '
            'your search filters.',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: AppTheme.textLight,
              fontSize: 13,
            ),
          ),
        ],
      ),
    );
  }
}

// ==========================================
// EDIT EMPLOYEE DIALOG
// ==========================================

class _EditEmployeeDialog extends StatefulWidget {
  final String fullName;
  final String department;
  final String companyId;
  final String mode;
  final String? workplaceId;

  const _EditEmployeeDialog({
    required this.fullName,
    required this.department,
    required this.companyId,
    required this.mode,
    required this.workplaceId,
  });

  @override
  State<_EditEmployeeDialog> createState() =>
      _EditEmployeeDialogState();
}

class _EditEmployeeDialogState
    extends State<_EditEmployeeDialog> {
  final _formKey = GlobalKey<FormState>();

  late String _mode;
  String? _workplaceId;
  late final TextEditingController _nameController;
  late final TextEditingController _departmentController;

  @override
  void initState() {
    super.initState();

    _mode = widget.mode;
    _workplaceId = widget.workplaceId;
    _nameController = TextEditingController(
      text: widget.fullName,
    );

    _departmentController = TextEditingController(
      text: widget.department,
    );
  }

  @override
  void dispose() {
    _nameController.dispose();
    _departmentController.dispose();
    super.dispose();
  }

  void _submit() {
    if (!_formKey.currentState!.validate()) return;

    Navigator.pop(context, {
      'fullName': _nameController.text.trim(),
      'department': _departmentController.text.trim(),
      'mode': _mode,
      'workplaceId': _workplaceId ?? '',
    });
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Edit employee'),
      content: SizedBox(
        width: 420,
        child: SingleChildScrollView(
          child: Form(
            key: _formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  controller: _nameController,
                  maxLength: 120,
                  decoration: const InputDecoration(
                    labelText: 'Full name',
                    prefixIcon:
                        Icon(Icons.person_outline),
                  ),
                  validator: (value) {
                    if (value == null ||
                        value.trim().isEmpty) {
                      return 'Enter employee name.';
                    }
                    return null;
                  },
                ),

                const SizedBox(height: 16),

                TextFormField(
                  controller: _departmentController,
                  maxLength: 100,
                  decoration: const InputDecoration(
                    labelText: 'Department',
                    prefixIcon:
                        Icon(Icons.business_outlined),
                  ),
                  validator: (value) {
                    if (value == null ||
                        value.trim().isEmpty) {
                      return 'Enter department.';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 16),
                AttendanceSettings(companyId: widget.companyId, mode: _mode,
                  workplaceId: _workplaceId,
                  onChanged: (mode, id) => setState(() { _mode = mode; _workplaceId = id; })),
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        ElevatedButton(
          onPressed: _submit,
          child: const Text('Save changes'),
        ),
      ],
    );
  }
}
