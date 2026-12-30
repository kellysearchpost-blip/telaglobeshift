
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';

import 'app_theme.dart';
import 'admin_attendance_service.dart';

class AdminAttendancePage extends StatefulWidget {
  final Map<String, dynamic> admin;

  const AdminAttendancePage({
    super.key,
    required this.admin,
  });

  @override
  State<AdminAttendancePage> createState() =>
      _AdminAttendancePageState();
}

class _AdminAttendancePageState
    extends State<AdminAttendancePage> {
  final _service = AdminAttendanceService();

  final _searchController = TextEditingController();

  late Stream<QuerySnapshot<Map<String, dynamic>>>
      _attendanceStream;

  late Stream<QuerySnapshot<Map<String, dynamic>>>
      _employeesStream;

  late Stream<QuerySnapshot<Map<String, dynamic>>>
      _activeShiftsStream;

  late DateTime _startDate;
  late DateTime _endDate;

  DateTime _now = DateTime.now();

  Timer? _timer;

  String _period = 'today';
  String _status = 'all';
  String _search = '';

  String get companyId =>
      widget.admin['companyId'] as String;

  @override
  void initState() {
    super.initState();

    _initializeCompanyStreams();
    _setPeriodDates('today');
    _loadAttendance();

    _timer = Timer.periodic(
      const Duration(seconds: 30),
      (_) {
        if (!mounted) return;

        setState(() {
          final previous = _now;
          _now = DateTime.now();

          // Refresh relative date filters
          // when the calendar day changes.

          if (!DateUtils.isSameDay(previous, _now) &&
              _period != 'custom') {
            _setPeriodDates(_period);
            _loadAttendance();
          }
        });
      },
    );
  }

  @override
  void didUpdateWidget(
    covariant AdminAttendancePage oldWidget,
  ) {
    super.didUpdateWidget(oldWidget);

    if (oldWidget.admin['companyId'] != companyId) {
      _initializeCompanyStreams();
      _loadAttendance();
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  // ==========================================
  // INITIALIZE FIRESTORE STREAMS
  // ==========================================

  void _initializeCompanyStreams() {
    _employeesStream =
        _service.employees(companyId);

    _activeShiftsStream =
        _service.activeShifts(companyId);
  }

  void _loadAttendance() {
    _attendanceStream =
        _service.attendanceRecords(
      companyId: companyId,
      startDate: _startDate,
      endDate: _endDate,
    );
  }

  // ==========================================
  // DATE FILTERS
  // ==========================================

  DateTime _dayStart(DateTime date) {
    return DateTime(
      date.year,
      date.month,
      date.day,
    );
  }

  void _setPeriodDates(String period) {
    final today = _dayStart(DateTime.now());

    switch (period) {
      case 'yesterday':
        _startDate = DateTime(
          today.year,
          today.month,
          today.day - 1,
        );

        _endDate = today;
        break;

      case 'week':
        _startDate = DateTime(
          today.year,
          today.month,
          today.day - today.weekday + 1,
        );

        _endDate = DateTime(
          _startDate.year,
          _startDate.month,
          _startDate.day + 7,
        );
        break;

      case 'month':
        _startDate = DateTime(
          today.year,
          today.month,
          1,
        );

        _endDate = DateTime(
          today.year,
          today.month + 1,
          1,
        );
        break;

      default:
        _startDate = today;

        _endDate = DateTime(
          today.year,
          today.month,
          today.day + 1,
        );
    }
  }

  Future<void> _changePeriod(String? period) async {
    if (period == null) return;

    if (period == 'custom') {
      await _selectCustomDates();
      return;
    }

    setState(() {
      _period = period;
      _setPeriodDates(period);
      _loadAttendance();
    });
  }

  Future<void> _selectCustomDates() async {
    final result = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2020),
      lastDate: DateTime.now(),
    );

    if (!mounted || result == null) return;

    setState(() {
      _period = 'custom';

      _startDate = _dayStart(result.start);

      _endDate = DateTime(
        result.end.year,
        result.end.month,
        result.end.day + 1,
      );

      _loadAttendance();
    });
  }

  // ==========================================
  // MAIN PAGE
  // ==========================================

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment:
            CrossAxisAlignment.stretch,
        children: [
          _header(),

          const SizedBox(height: 24),

          _liveStatistics(),

          const SizedBox(height: 24),

          _filters(),

          const SizedBox(height: 12),

          Text(
            'Shifts started between '
            '${DateFormat('dd MMM yyyy').format(_startDate)}'
            ' and '
            '${DateFormat('dd MMM yyyy').format(
              DateTime(
                _endDate.year,
                _endDate.month,
                _endDate.day - 1,
              ),
            )}',
            style: const TextStyle(
              fontSize: 12,
              color: AppTheme.textLight,
            ),
          ),

          const SizedBox(height: 20),

          StreamBuilder<
              QuerySnapshot<Map<String, dynamic>>>(
            key: ValueKey(
              '$companyId-$_startDate-$_endDate',
            ),
            stream: _attendanceStream,
            builder: (context, snapshot) {
              if (snapshot.hasError) {
                return _notice(
                  _service.errorMessage(
                    snapshot.error!,
                  ),
                );
              }

              if (!snapshot.hasData) {
                return const Padding(
                  padding: EdgeInsets.all(40),
                  child: Center(
                    child: CircularProgressIndicator(),
                  ),
                );
              }

              return _attendanceContent(
                snapshot.data!,
              );
            },
          ),
        ],
      ),
    );
  }

  // ==========================================
  // PAGE HEADER
  // ==========================================

  Widget _header() {
    return Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment:
          WrapCrossAlignment.center,
      spacing: 12,
      runSpacing: 12,
      children: [
        const Column(
          crossAxisAlignment:
              CrossAxisAlignment.start,
          children: [
            Text(
              'Attendance',
              style: TextStyle(
                fontSize: 28,
                fontWeight: FontWeight.w800,
                color: AppTheme.textDark,
              ),
            ),

            SizedBox(height: 6),

            Text(
              'Monitor employee attendance '
              'and working hours.',
              style: TextStyle(
                fontSize: 14,
                color: AppTheme.textLight,
              ),
            ),
          ],
        ),

        OutlinedButton.icon(
          onPressed: () {
            setState(() {
              _initializeCompanyStreams();
              _loadAttendance();
            });
          },
          icon: const Icon(Icons.refresh),
          label: const Text('Refresh'),
        ),
      ],
    );
  }

  // ==========================================
  // LIVE DUTY STATISTICS
  // ==========================================

  Widget _liveStatistics() {
    return StreamBuilder<
        QuerySnapshot<Map<String, dynamic>>>(
      key: ValueKey('employees-$companyId'),
      stream: _employeesStream,
      builder: (context, employeesSnapshot) {
        return StreamBuilder<
            QuerySnapshot<Map<String, dynamic>>>(
          key: ValueKey('shifts-$companyId'),
          stream: _activeShiftsStream,
          builder: (context, shiftsSnapshot) {
            if (employeesSnapshot.hasError ||
                shiftsSnapshot.hasError) {
              return _notice(
                'Unable to load live duty statistics.',
              );
            }

            final ready =
                employeesSnapshot.hasData &&
                shiftsSnapshot.hasData;

            final employeeIds = ready
                ? employeesSnapshot.data!.docs
                    .map((doc) => doc.id)
                    .toSet()
                : <String>{};

            final workingIds = ready
                ? shiftsSnapshot.data!.docs
                    .map((doc) => doc.id)
                    .toSet()
                : <String>{};

            final onDuty = employeeIds
                .intersection(workingIds)
                .length;

            final offDuty =
                employeeIds.length - onDuty;

            final cached = ready &&
                (employeesSnapshot
                        .data!.metadata.isFromCache ||
                    shiftsSnapshot
                        .data!.metadata.isFromCache ||
                    employeesSnapshot
                        .data!.metadata.hasPendingWrites ||
                    shiftsSnapshot
                        .data!.metadata.hasPendingWrites);

            return Column(
              crossAxisAlignment:
                  CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'Current workforce status',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),

                    _badge(
                      !ready
                          ? 'Loading'
                          : cached
                              ? 'Cached'
                              : 'Live',
                      ready && !cached
                          ? AppTheme.primary
                          : AppTheme.textLight,
                    ),
                  ],
                ),

                const SizedBox(height: 12),

                _statGrid([
                  _statCard(
                    'Active employees',
                    ready
                        ? '${employeeIds.length}'
                        : '—',
                    Icons.people_outline,
                    AppTheme.primary,
                  ),

                  _statCard(
                    'Currently on duty',
                    ready ? '$onDuty' : '—',
                    Icons.person_pin_circle_outlined,
                    AppTheme.primary,
                  ),

                  _statCard(
                    'Currently off duty',
                    ready ? '$offDuty' : '—',
                    Icons.person_outline,
                    Colors.orange.shade700,
                  ),
                ]),
              ],
            );
          },
        );
      },
    );
  }

  // ==========================================
  // FILTERS
  // ==========================================

  Widget _filters() {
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
            hintText: 'Search name or employee ID...',
            prefixIcon: const Icon(Icons.search),
            suffixIcon: _search.isNotEmpty
                ? IconButton(
                    onPressed: () {
                      _searchController.clear();

                      setState(() {
                        _search = '';
                      });
                    },
                    icon: const Icon(Icons.close),
                  )
                : null,
          ),
        );

        final dateFilter =
            DropdownButtonFormField<String>(
          initialValue: _period,
          decoration: const InputDecoration(
            labelText: 'Date range',
            prefixIcon:
                Icon(Icons.calendar_today_outlined),
          ),
          items: const [
            DropdownMenuItem(
              value: 'today',
              child: Text('Today'),
            ),
            DropdownMenuItem(
              value: 'yesterday',
              child: Text('Yesterday'),
            ),
            DropdownMenuItem(
              value: 'week',
              child: Text('This week'),
            ),
            DropdownMenuItem(
              value: 'month',
              child: Text('This month'),
            ),
            DropdownMenuItem(
              value: 'custom',
              child: Text('Custom dates'),
            ),
          ],
          onChanged: _changePeriod,
        );

        final statusFilter =
            DropdownButtonFormField<String>(
          initialValue: _status,
          decoration: const InputDecoration(
            labelText: 'Status',
            prefixIcon: Icon(Icons.filter_list),
          ),
          items: const [
            DropdownMenuItem(
              value: 'all',
              child: Text('All shifts'),
            ),
            DropdownMenuItem(
              value: 'working',
              child: Text('On duty'),
            ),
            DropdownMenuItem(
              value: 'completed',
              child: Text('Completed'),
            ),
          ],
          onChanged: (value) {
            setState(() {
              _status = value ?? 'all';
            });
          },
        );

        if (constraints.maxWidth >= 850) {
          return Row(
            children: [
              Expanded(child: search),

              const SizedBox(width: 12),

              SizedBox(
                width: 220,
                child: dateFilter,
              ),

              const SizedBox(width: 12),

              SizedBox(
                width: 200,
                child: statusFilter,
              ),
            ],
          );
        }

        return Column(
          children: [
            search,

            const SizedBox(height: 12),

            dateFilter,

            const SizedBox(height: 12),

            statusFilter,
          ],
        );
      },
    );
  }

  // ==========================================
  // ATTENDANCE CONTENT
  // ==========================================

  Widget _attendanceContent(
    QuerySnapshot<Map<String, dynamic>> snapshot,
  ) {
    final records = snapshot.docs;

    final completed = records.where((doc) {
      final data = doc.data();

      return data['status'] == 'completed' &&
          data['clockOut'] is Timestamp;
    }).toList();

    final totalDuration = completed.fold<Duration>(
      Duration.zero,
      (total, doc) {
        return total +
            _service.workingDuration(doc.data());
      },
    );

    final filtered = records.where((doc) {
      final data = doc.data();

      if (_status != 'all' &&
          data['status'] != _status) {
        return false;
      }

      final searchText = [
        data['fullName'],
        data['employeeId'],
      ].join(' ').toLowerCase();

      return searchText.contains(_search);
    }).toList();

    return Column(
      crossAxisAlignment:
          CrossAxisAlignment.stretch,
      children: [
        if (snapshot.metadata.isFromCache ||
            snapshot.metadata.hasPendingWrites) ...[
          _notice(
            'Attendance records may not be '
            'fully synchronized.',
          ),

          const SizedBox(height: 12),
        ],

        const Text(
          'Selected period summary',
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w700,
          ),
        ),

        const SizedBox(height: 12),

        _statGrid([
          _statCard(
            'Attendance records',
            '${records.length}',
            Icons.fact_check_outlined,
            AppTheme.primary,
          ),

          _statCard(
            'Completed shifts',
            '${completed.length}',
            Icons.check_circle_outline,
            AppTheme.primary,
          ),

          _statCard(
            'Completed shift hours',
            _service.formatDuration(totalDuration),
            Icons.timer_outlined,
            AppTheme.primary,
          ),
        ]),

        const SizedBox(height: 10),

        const Text(
          'Summary includes all shifts started in '
          'the selected period, before search and '
          'status filters. Hours are full completed '
          'shift durations.',
          style: TextStyle(
            fontSize: 12,
            color: AppTheme.textLight,
          ),
        ),

        const SizedBox(height: 24),

        Text(
          '${filtered.length} attendance records found',
          style: const TextStyle(
            color: AppTheme.textLight,
            fontSize: 13,
          ),
        ),

        const SizedBox(height: 12),

        if (filtered.isEmpty)
          _emptyState()
        else
          LayoutBuilder(
            builder: (context, constraints) {
              if (constraints.maxWidth >= 850) {
                return _attendanceTable(filtered);
              }

              return Column(
                children: filtered.map((doc) {
                  return _attendanceCard(doc);
                }).toList(),
              );
            },
          ),
      ],
    );
  }

  // ==========================================
  // STATISTICS GRID
  // ==========================================

  Widget _statGrid(List<Widget> children) {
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
          mainAxisExtent: 135,
          crossAxisSpacing: 14,
          mainAxisSpacing: 14,
          shrinkWrap: true,
          physics:
              const NeverScrollableScrollPhysics(),
          children: children,
        );
      },
    );
  }

  Widget _statCard(
    String label,
    String value,
    IconData icon,
    Color color,
  ) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: _cardDecoration(),
      child: Column(
        crossAxisAlignment:
            CrossAxisAlignment.start,
        mainAxisAlignment:
            MainAxisAlignment.spaceBetween,
        children: [
          Icon(
            icon,
            color: color,
            size: 25,
          ),

          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              value,
              style: const TextStyle(
                fontSize: 27,
                fontWeight: FontWeight.w800,
                color: AppTheme.textDark,
              ),
            ),
          ),

          Text(
            label,
            style: const TextStyle(
              color: AppTheme.textLight,
              fontSize: 12,
            ),
          ),
        ],
      ),
    );
  }

  // ==========================================
  // DESKTOP ATTENDANCE TABLE
  // ==========================================

  Widget _attendanceTable(
    List<QueryDocumentSnapshot<Map<String, dynamic>>>
        records,
  ) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: _cardDecoration(),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: DataTable(
          columnSpacing: 24,
          dataRowMinHeight: 72,
          dataRowMaxHeight: 85,
          headingRowColor:
              const WidgetStatePropertyAll(
            AppTheme.background,
          ),
          columns: const [
            DataColumn(label: Text('Employee')),
            DataColumn(label: Text('Date')),
            DataColumn(label: Text('Clock in')),
            DataColumn(label: Text('Clock out')),
            DataColumn(label: Text('Duration')),
            DataColumn(label: Text('Status')),
            DataColumn(label: Text('Details')),
          ],
          rows: records.map((doc) {
            final data = doc.data();

            return DataRow(
              cells: [
                DataCell(
                  Row(
                    children: [
                      _avatar(data),

                      const SizedBox(width: 10),

                      Column(
                        mainAxisAlignment:
                            MainAxisAlignment.center,
                        crossAxisAlignment:
                            CrossAxisAlignment.start,
                        children: [
                          Text(
                            _value(data['fullName']),
                            style: const TextStyle(
                              fontWeight:
                                  FontWeight.w600,
                            ),
                          ),

                          Text(
                            _value(data['employeeId']),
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
                  Text(_formatDate(data['clockIn'])),
                ),

                DataCell(
                  Text(_formatTime(data['clockIn'])),
                ),

                DataCell(
                  Text(_formatTime(data['clockOut'])),
                ),

                DataCell(
                  Text(
                    _service.formatDuration(
                      _service.workingDuration(
                        data,
                        now: _now,
                      ),
                    ),
                    style: const TextStyle(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),

                DataCell(_statusBadge(data)),

                DataCell(
                  IconButton(
                    tooltip: 'View attendance details',
                    onPressed: () =>
                        _showAttendanceDetails(doc),
                    icon: const Icon(
                      Icons.visibility_outlined,
                      color: AppTheme.primary,
                    ),
                  ),
                ),
              ],
            );
          }).toList(),
        ),
      ),
    );
  }

  // ==========================================
  // MOBILE ATTENDANCE CARD
  // ==========================================

  Widget _attendanceCard(
    QueryDocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final data = doc.data();

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: _cardDecoration(),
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
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                      ),
                    ),

                    const SizedBox(height: 4),

                    Text(
                      _value(data['employeeId']),
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppTheme.textLight,
                      ),
                    ),
                  ],
                ),
              ),

              _statusBadge(data),
            ],
          ),

          const SizedBox(height: 14),

          const Divider(),

          _detail(
            'Date',
            _formatDate(data['clockIn']),
          ),

          Row(
            children: [
              Expanded(
                child: _detail(
                  'Clock in',
                  _formatTime(data['clockIn']),
                ),
              ),

              Expanded(
                child: _detail(
                  'Clock out',
                  _formatTime(data['clockOut']),
                ),
              ),
            ],
          ),

          _detail(
            'Working duration',
            _service.formatDuration(
              _service.workingDuration(
                data,
                now: _now,
              ),
            ),
          ),

          const SizedBox(height: 8),

          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: () =>
                  _showAttendanceDetails(doc),
              icon: const Icon(
                Icons.visibility_outlined,
              ),
              label: const Text('View details'),
            ),
          ),
        ],
      ),
    );
  }

  // ==========================================
  // ATTENDANCE DETAILS
  // ==========================================

  Future<void> _showAttendanceDetails(
    QueryDocumentSnapshot<Map<String, dynamic>> doc,
  ) async {
    final data = doc.data();

    await showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Attendance details'),
          content: SizedBox(
            width: 520,
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment:
                    CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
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
                                fontSize: 17,
                                fontWeight:
                                    FontWeight.w700,
                              ),
                            ),

                            Text(
                              _value(data['employeeId']),
                              style: const TextStyle(
                                color: AppTheme.textLight,
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 16),

                  _statusBadge(data),

                  const SizedBox(height: 16),

                  const Divider(),

                  _detail(
                    'Clock-in date and time',
                    _formatDateTime(data['clockIn']),
                  ),

                  _detail(
                    'Clock-out date and time',
                    _formatDateTime(data['clockOut']),
                  ),

                  _detail(
                    'Duration at time of viewing',
                    _service.formatDuration(
                      _service.workingDuration(
                        data,
                        now: DateTime.now(),
                      ),
                    ),
                  ),

                  _detail(
                    'Workplace',
                    data['workplaceId'] == null
                        ? 'Not assigned'
                        : _value(data['workplaceId']),
                  ),

                  const SizedBox(height: 12),

                  _locationCard(
                    title: 'Clock-in location',
                    location: data['clockInLocation'],
                    accuracy: data['clockInAccuracy'],
                  ),

                  const SizedBox(height: 12),

                  _locationCard(
                    title: 'Clock-out location',
                    location: data['clockOutLocation'],
                    accuracy: data['clockOutAccuracy'],
                  ),

                  const SizedBox(height: 16),

                  const Text(
                    'GPS locations are recorded at '
                    'clock-in and clock-out only. '
                    'They are not continuous tracking '
                    'or proof of physical presence.',
                    style: TextStyle(
                      color: AppTheme.textLight,
                      fontSize: 12,
                      height: 1.5,
                    ),
                  ),

                  const SizedBox(height: 12),

                  const Text(
                    'Attendance record ID',
                    style: TextStyle(
                      fontSize: 12,
                      color: AppTheme.textLight,
                    ),
                  ),

                  SelectableText(
                    doc.id,
                    style: const TextStyle(
                      fontSize: 12,
                    ),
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
  // GPS LOCATION CARD
  // ==========================================

  Widget _locationCard({
    required String title,
    required dynamic location,
    required dynamic accuracy,
  }) {
    final point =
        location is GeoPoint ? location : null;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppTheme.background,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: AppTheme.border,
        ),
      ),
      child: Column(
        crossAxisAlignment:
            CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.location_on_outlined,
                color: AppTheme.primary,
              ),

              const SizedBox(width: 8),

              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(height: 12),

          if (point == null)
            const Text(
              'Location not recorded.',
              style: TextStyle(
                color: AppTheme.textLight,
                fontSize: 13,
              ),
            )
          else ...[
            _detail(
              'Latitude',
              point.latitude.toStringAsFixed(6),
            ),

            _detail(
              'Longitude',
              point.longitude.toStringAsFixed(6),
            ),

            _detail(
              'Estimated GPS accuracy',
              accuracy is num
                  ? '±${accuracy.toStringAsFixed(1)} metres'
                  : 'Unavailable',
            ),

            const SizedBox(height: 8),

            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: () => _openMap(point),
                icon: const Icon(Icons.map_outlined),
                label: const Text('Open in Google Maps'),
              ),
            ),
          ],
        ],
      ),
    );
  }

  // ==========================================
  // GOOGLE MAPS
  // ==========================================

  Future<void> _openMap(GeoPoint point) async {
    final url = Uri.https(
      'www.google.com',
      '/maps/search/',
      {
        'api': '1',
        'query':
            '${point.latitude},${point.longitude}',
      },
    );

    try {
      final opened = await launchUrl(
        url,
        mode: LaunchMode.externalApplication,
        webOnlyWindowName: '_blank',
      );

      if (!opened) {
        _message('Unable to open Google Maps.');
      }
    } catch (_) {
      _message('Unable to open Google Maps.');
    }
  }

  void _message(String message) {
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  // ==========================================
  // UI HELPERS
  // ==========================================

  String _value(dynamic value) {
    final text = value?.toString().trim() ?? '';

    return text.isEmpty ? '—' : text;
  }

  String _formatDate(dynamic value) {
    final date = _service.toDateTime(value);

    return date == null
        ? '—'
        : DateFormat('dd MMM yyyy').format(date);
  }

  String _formatTime(dynamic value) {
    final date = _service.toDateTime(value);

    return date == null
        ? '—'
        : DateFormat('HH:mm').format(date);
  }

  String _formatDateTime(dynamic value) {
    final date = _service.toDateTime(value);

    return date == null
        ? 'Not recorded'
        : DateFormat(
            'dd MMM yyyy, HH:mm:ss',
          ).format(date);
  }

  BoxDecoration _cardDecoration() {
    return BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(16),
      border: Border.all(
        color: AppTheme.border,
      ),
    );
  }

  Widget _avatar(Map<String, dynamic> data) {
    final name =
        data['fullName']?.toString().trim() ?? '';

    return CircleAvatar(
      radius: 21,
      backgroundColor: const Color(0xFFE5F3ED),
      child: Text(
        name.isEmpty
            ? '?'
            : name.substring(0, 1).toUpperCase(),
        style: const TextStyle(
          color: AppTheme.primary,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }

  Widget _statusBadge(Map<String, dynamic> data) {
    switch (data['status']) {
      case 'working':
        return _badge(
          'On duty',
          AppTheme.primary,
        );

      case 'completed':
        return _badge(
          'Completed',
          Colors.blue.shade700,
        );

      default:
        return _badge(
          'Unknown',
          AppTheme.textLight,
        );
    }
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
          fontSize: 11,
          color: color,
          fontWeight: FontWeight.w600,
        ),
      ),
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
              fontSize: 12,
              color: AppTheme.textLight,
            ),
          ),

          const SizedBox(height: 4),

          Text(
            value,
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: AppTheme.textDark,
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
      child: SelectableText(
        message,
        style: TextStyle(
          fontSize: 13,
          color: Colors.orange.shade900,
        ),
      ),
    );
  }

  Widget _emptyState() {
    return Container(
      padding: const EdgeInsets.all(40),
      decoration: _cardDecoration(),
      child: const Column(
        children: [
          Icon(
            Icons.event_busy_outlined,
            size: 52,
            color: AppTheme.textLight,
          ),

          SizedBox(height: 16),

          Text(
            'No attendance records found',
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w700,
            ),
          ),

          SizedBox(height: 8),

          Text(
            'Change your filters or select '
            'another date range.',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 13,
              color: AppTheme.textLight,
            ),
          ),
        ],
      ),
    );
  }
}
