
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:intl/intl.dart';

import 'app_theme.dart';
import 'dashboard_service.dart';

class DashboardPage extends StatefulWidget {
  final Map<String, dynamic> admin;

  const DashboardPage({
    super.key,
    required this.admin,
  });

  @override
  State<DashboardPage> createState() =>
      _DashboardPageState();
}

class _DashboardPageState
    extends State<DashboardPage> {
  final _service = DashboardService();

  late Stream<QuerySnapshot<Map<String, dynamic>>>
      _employeesStream;

  late Stream<QuerySnapshot<Map<String, dynamic>>>
      _activeShiftsStream;

  late Stream<QuerySnapshot<Map<String, dynamic>>>
      _reportsStream;

  late Stream<QuerySnapshot<Map<String, dynamic>>>
      _attendanceStream;

  String get companyId =>
      widget.admin['companyId'] as String;

  @override
  void initState() {
    super.initState();
    _initializeStreams();
  }

  @override
  void didUpdateWidget(
    covariant DashboardPage oldWidget,
  ) {
    super.didUpdateWidget(oldWidget);

    if (oldWidget.admin['companyId'] != companyId) {
      _initializeStreams();
    }
  }

  void _initializeStreams() {
    _employeesStream =
        _service.employees(companyId);

    _activeShiftsStream =
        _service.activeShifts(companyId);

    _reportsStream =
        _service.pendingReports(companyId);

    _attendanceStream =
        _service.recentAttendance(companyId);
  }

  @override
  Widget build(BuildContext context) {
    final name =
        widget.admin['fullName']?.toString() ??
            'Administrator';

    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment:
            CrossAxisAlignment.stretch,
        children: [
          Text(
            'Welcome back, $name',
            style: const TextStyle(
              fontSize: 26,
              fontWeight: FontWeight.w800,
              color: AppTheme.textDark,
            ),
          ),

          const SizedBox(height: 8),

          Text(
            DateFormat('EEEE, d MMMM yyyy')
                .format(DateTime.now()),
            style: const TextStyle(
              color: AppTheme.textLight,
              fontSize: 14,
            ),
          ),

          const SizedBox(height: 24),

          _overviewBanner(),

          const SizedBox(height: 24),

          _statistics(),

          const SizedBox(height: 26),

          _recentAttendance(),
        ],
      ),
    );
  }

  // ==========================================
  // WORKFORCE OVERVIEW BANNER
  // ==========================================

  Widget _overviewBanner() {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [
            AppTheme.darkGreen,
            AppTheme.primary,
          ],
        ),
        borderRadius: BorderRadius.circular(20),
      ),
      child: const Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment:
                  CrossAxisAlignment.start,
              children: [
                Text(
                  'Workforce overview',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 23,
                    fontWeight: FontWeight.bold,
                  ),
                ),

                SizedBox(height: 10),

                Text(
                  'Monitor your employees, attendance '
                  'and daily work reports in real time.',
                  style: TextStyle(
                    color: Colors.white70,
                    height: 1.5,
                  ),
                ),
              ],
            ),
          ),

          SizedBox(width: 12),

          Icon(
            Icons.groups_outlined,
            color: Colors.white,
            size: 46,
          ),
        ],
      ),
    );
  }

  // ==========================================
  // REAL-TIME DASHBOARD STATISTICS
  // ==========================================

  Widget _statistics() {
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
            return StreamBuilder<
                QuerySnapshot<Map<String, dynamic>>>(
              key: ValueKey('reports-$companyId'),
              stream: _reportsStream,
              builder: (context, reportsSnapshot) {
                final employeesReady =
                    employeesSnapshot.hasData &&
                    !employeesSnapshot.hasError;

                final shiftsReady =
                    shiftsSnapshot.hasData &&
                    !shiftsSnapshot.hasError;

                final reportsReady =
                    reportsSnapshot.hasData &&
                    !reportsSnapshot.hasError;

                final employeeIds = employeesReady
                    ? employeesSnapshot.data!.docs
                        .map((doc) => doc.id)
                        .toSet()
                    : <String>{};

                final workingIds = shiftsReady
                    ? shiftsSnapshot.data!.docs
                        .map((doc) => doc.id)
                        .toSet()
                    : <String>{};

                final totalEmployees =
                    employeeIds.length;

                final onDuty = employeeIds
                    .intersection(workingIds)
                    .length;

                final notOnDuty =
                    totalEmployees - onDuty;

                final pendingReports = reportsReady
                    ? reportsSnapshot.data!.docs.length
                    : 0;

                final attendanceReady =
                    employeesReady && shiftsReady;

                final hasError =
                    employeesSnapshot.hasError ||
                    shiftsSnapshot.hasError ||
                    reportsSnapshot.hasError;

                final fromCache =
                    (employeesSnapshot.data
                            ?.metadata.isFromCache ??
                        false) ||
                    (shiftsSnapshot.data
                            ?.metadata.isFromCache ??
                        false) ||
                    (reportsSnapshot.data
                            ?.metadata.isFromCache ??
                        false);

                return Column(
                  crossAxisAlignment:
                      CrossAxisAlignment.stretch,
                  children: [
                    if (hasError) ...[
                      _errorBanner(
                        'Some dashboard statistics '
                        'could not be loaded.',
                      ),
                      const SizedBox(height: 12),
                    ],

                    if (fromCache) ...[
                      const Text(
                        'Showing cached data. '
                        'Waiting for server updates.',
                        style: TextStyle(
                          color: AppTheme.textLight,
                          fontSize: 12,
                        ),
                      ),
                      const SizedBox(height: 12),
                    ],

                    LayoutBuilder(
                      builder: (context, constraints) {
                        final columns =
                            constraints.maxWidth >= 1000
                                ? 4
                                : constraints.maxWidth >= 340
                                    ? 2
                                    : 1;

                        return GridView.count(
                          crossAxisCount: columns,
                          crossAxisSpacing: 14,
                          mainAxisSpacing: 14,
                          mainAxisExtent: 150,
                          shrinkWrap: true,
                          physics:
                              const NeverScrollableScrollPhysics(),
                          children: [
                            _statCard(
                              label: 'Total employees',
                              value: employeesReady
                                  ? '$totalEmployees'
                                  : '—',
                              icon: Icons.people_outline,
                              color: AppTheme.primary,
                            ),

                            _statCard(
                              label: 'On duty',
                              value: attendanceReady
                                  ? '$onDuty'
                                  : '—',
                              icon: Icons.access_time,
                              color: AppTheme.primary,
                            ),

                            _statCard(
                              label: 'Not on duty',
                              value: attendanceReady
                                  ? '$notOnDuty'
                                  : '—',
                              icon:
                                  Icons.person_off_outlined,
                              color: Colors.orange.shade700,
                            ),

                            _statCard(
                              label: 'Pending reports',
                              value: reportsReady
                                  ? '$pendingReports'
                                  : '—',
                              icon:
                                  Icons.assignment_outlined,
                              color: Colors.blue.shade700,
                            ),
                          ],
                        );
                      },
                    ),
                  ],
                );
              },
            );
          },
        );
      },
    );
  }

  // ==========================================
  // STATISTIC CARD
  // ==========================================

  Widget _statCard({
    required String label,
    required String value,
    required IconData icon,
    required Color color,
  }) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: AppTheme.border,
        ),
      ),
      child: Column(
        crossAxisAlignment:
            CrossAxisAlignment.start,
        mainAxisAlignment:
            MainAxisAlignment.spaceBetween,
        children: [
          Container(
            padding: const EdgeInsets.all(9),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.10),
              borderRadius:
                  BorderRadius.circular(10),
            ),
            child: Icon(
              icon,
              color: color,
              size: 23,
            ),
          ),

          Text(
            value,
            style: const TextStyle(
              fontSize: 28,
              fontWeight: FontWeight.w800,
              color: AppTheme.textDark,
            ),
          ),

          Text(
            label,
            maxLines: 2,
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
  // RECENT ATTENDANCE
  // ==========================================

  Widget _recentAttendance() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: AppTheme.border,
        ),
      ),
      child: StreamBuilder<
          QuerySnapshot<Map<String, dynamic>>>(
        key: ValueKey('attendance-$companyId'),
        stream: _attendanceStream,
        builder: (context, snapshot) {
          final live = snapshot.hasData &&
              !snapshot.hasError &&
              !snapshot.data!.metadata.isFromCache;

          return Column(
            crossAxisAlignment:
                CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Recent attendance',
                      style: TextStyle(
                        fontSize: 19,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),

                  if (live)
                    Container(
                      padding:
                          const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFE5F3ED),
                        borderRadius:
                            BorderRadius.circular(20),
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.circle,
                            size: 8,
                            color: AppTheme.primary,
                          ),
                          SizedBox(width: 6),
                          Text(
                            'Live',
                            style: TextStyle(
                              color: AppTheme.primary,
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),

              const SizedBox(height: 8),

              const Text(
                'Latest employee clock-in and '
                'clock-out records.',
                style: TextStyle(
                  color: AppTheme.textLight,
                  fontSize: 13,
                ),
              ),

              const SizedBox(height: 22),

              if (snapshot.hasError)
                _errorBanner(
                  'Unable to load attendance records. '
                  'Check Firestore permissions and indexes.',
                )
              else if (!snapshot.hasData)
                const Padding(
                  padding: EdgeInsets.all(35),
                  child: Center(
                    child: CircularProgressIndicator(),
                  ),
                )
              else if (snapshot.data!.docs.isEmpty)
                _emptyAttendance()
              else ...[
                if (snapshot.data!.metadata.isFromCache)
                  const Padding(
                    padding: EdgeInsets.only(bottom: 12),
                    child: Text(
                      'Showing cached attendance records.',
                      style: TextStyle(
                        fontSize: 12,
                        color: AppTheme.textLight,
                      ),
                    ),
                  ),

                LayoutBuilder(
                  builder: (context, constraints) {
                    final records = snapshot.data!.docs;

                    if (constraints.maxWidth >= 750) {
                      return _attendanceTable(records);
                    }

                    return Column(
                      children: records.map((record) {
                        return _attendanceCard(
                          record.data(),
                        );
                      }).toList(),
                    );
                  },
                ),
              ],
            ],
          );
        },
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
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: DataTable(
        columnSpacing: 28,
        horizontalMargin: 10,
        headingRowColor: WidgetStatePropertyAll(
          AppTheme.background,
        ),
        columns: const [
          DataColumn(label: Text('Employee')),
          DataColumn(label: Text('Date')),
          DataColumn(label: Text('Clock in')),
          DataColumn(label: Text('Clock out')),
          DataColumn(label: Text('Duration')),
          DataColumn(label: Text('Status')),
        ],
        rows: records.map((record) {
          final data = record.data();

          return DataRow(
            cells: [
              DataCell(
                Row(
                  children: [
                    const CircleAvatar(
                      radius: 17,
                      backgroundColor: Color(0xFFE5F3ED),
                      child: Icon(
                        Icons.person_outline,
                        size: 18,
                        color: AppTheme.primary,
                      ),
                    ),

                    const SizedBox(width: 10),

                    Column(
                      mainAxisAlignment:
                          MainAxisAlignment.center,
                      crossAxisAlignment:
                          CrossAxisAlignment.start,
                      children: [
                        Text(
                          data['fullName']?.toString() ??
                              'Employee',
                          style: const TextStyle(
                            fontWeight: FontWeight.w600,
                            fontSize: 13,
                          ),
                        ),

                        Text(
                          data['employeeId']?.toString() ??
                              '—',
                          style: const TextStyle(
                            color: AppTheme.textLight,
                            fontSize: 11,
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
                Text(_duration(data)),
              ),

              DataCell(
                _statusBadge(data['status']),
              ),
            ],
          );
        }).toList(),
      ),
    );
  }

  // ==========================================
  // MOBILE ATTENDANCE CARD
  // ==========================================

  Widget _attendanceCard(
    Map<String, dynamic> data,
  ) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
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
              const CircleAvatar(
                backgroundColor: Color(0xFFE5F3ED),
                child: Icon(
                  Icons.person_outline,
                  color: AppTheme.primary,
                ),
              ),

              const SizedBox(width: 10),

              Expanded(
                child: Column(
                  crossAxisAlignment:
                      CrossAxisAlignment.start,
                  children: [
                    Text(
                      data['fullName']?.toString() ??
                          'Employee',
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                      ),
                    ),

                    Text(
                      data['employeeId']?.toString() ??
                          '—',
                      style: const TextStyle(
                        color: AppTheme.textLight,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),

              _statusBadge(data['status']),
            ],
          ),

          const SizedBox(height: 14),

          Text(
            _formatDate(data['clockIn']),
            style: const TextStyle(
              fontSize: 12,
              color: AppTheme.textLight,
            ),
          ),

          const SizedBox(height: 12),

          const Divider(),

          Row(
            children: [
              Expanded(
                child: _attendanceInfo(
                  'Clock in',
                  _formatTime(data['clockIn']),
                ),
              ),

              Expanded(
                child: _attendanceInfo(
                  'Clock out',
                  _formatTime(data['clockOut']),
                ),
              ),
            ],
          ),

          const SizedBox(height: 12),

          _attendanceInfo(
            'Duration',
            _duration(data),
          ),
        ],
      ),
    );
  }

  Widget _attendanceInfo(
    String label,
    String value,
  ) {
    return Column(
      crossAxisAlignment:
          CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            fontSize: 11,
            color: AppTheme.textLight,
          ),
        ),

        const SizedBox(height: 4),

        Text(
          value,
          style: const TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }

  // ==========================================
  // ATTENDANCE STATUS
  // ==========================================

  Widget _statusBadge(dynamic status) {
    final working = status == 'working';
    final completed = status == 'completed';

    final color = working
        ? AppTheme.primary
        : AppTheme.textLight;

    final label = working
        ? 'On duty'
        : completed
            ? 'Completed'
            : 'Unknown';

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

  // ==========================================
  // DATE AND TIME HELPERS
  // ==========================================

  String _formatDate(dynamic value) {
    if (value is! Timestamp) return '—';

    return DateFormat('dd MMM yyyy')
        .format(value.toDate().toLocal());
  }

  String _formatTime(dynamic value) {
    if (value is! Timestamp) return '—';

    return DateFormat('hh:mm a')
        .format(value.toDate().toLocal());
  }

  String _duration(Map<String, dynamic> data) {
    final clockIn = data['clockIn'];
    final clockOut = data['clockOut'];

    if (clockIn is! Timestamp) return '—';

    if (data['status'] == 'working') {
      return 'In progress';
    }

    if (clockOut is! Timestamp) return '—';

    final duration = clockOut.toDate()
        .difference(clockIn.toDate());

    if (duration.isNegative) return '—';

    final hours = duration.inHours;
    final minutes = duration.inMinutes.remainder(60);

    return '${hours}h ${minutes}m';
  }

  // ==========================================
  // EMPTY AND ERROR STATES
  // ==========================================

  Widget _emptyAttendance() {
    return const Padding(
      padding: EdgeInsets.symmetric(vertical: 30),
      child: Column(
        children: [
          Icon(
            Icons.calendar_month_outlined,
            size: 48,
            color: AppTheme.textLight,
          ),

          SizedBox(height: 14),

          Text(
            'No attendance records yet',
            style: TextStyle(
              fontWeight: FontWeight.w600,
            ),
          ),

          SizedBox(height: 8),

          Text(
            'Employee attendance will appear here '
            'when employees clock in.',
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

  Widget _errorBanner(String message) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.red.shade50,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        children: [
          Icon(
            Icons.error_outline,
            color: Colors.red.shade700,
            size: 21,
          ),

          const SizedBox(width: 10),

          Expanded(
            child: Text(
              message,
              style: TextStyle(
                color: Colors.red.shade800,
                fontSize: 13,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
