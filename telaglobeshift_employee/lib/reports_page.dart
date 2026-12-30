
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:intl/intl.dart';

import 'app_theme.dart';
import 'report_service.dart';

class ReportsPage extends StatefulWidget {
  const ReportsPage({super.key});

  @override
  State<ReportsPage> createState() =>
      _ReportsPageState();
}

class _ReportsPageState extends State<ReportsPage> {
  final _formKey = GlobalKey<FormState>();

  final _titleController = TextEditingController();
  final _tasksController = TextEditingController();
  final _challengesController = TextEditingController();
  final _pendingController = TextEditingController();

  final _reportService = ReportService();

  late final Stream<
      QuerySnapshot<Map<String, dynamic>>> _reportsStream;

  bool _loading = false;

  @override
  void initState() {
    super.initState();
    _reportsStream = _reportService.reportHistory();
  }

  @override
  void dispose() {
    _titleController.dispose();
    _tasksController.dispose();
    _challengesController.dispose();
    _pendingController.dispose();
    super.dispose();
  }

  Future<void> _submitReport() async {
    if (_loading) return;

    if (!_formKey.currentState!.validate()) {
      return;
    }

    FocusScope.of(context).unfocus();

    setState(() => _loading = true);

    try {
      await _reportService.submitReport(
        title: _titleController.text,
        completedTasks: _tasksController.text,
        challenges: _challengesController.text,
        pendingTasks: _pendingController.text,
      );

      if (!mounted) return;

      _titleController.clear();
      _tasksController.clear();
      _challengesController.clear();
      _pendingController.clear();

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          backgroundColor: AppTheme.primary,
          content: Text(
            'Report submitted successfully.',
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: Colors.red.shade700,
          content: Text(
            e.toString().replaceFirst(
              'Exception: ',
              '',
            ),
          ),
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _loading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment:
            CrossAxisAlignment.stretch,
        children: [
          _buildHeader(),
          const SizedBox(height: 20),
          _buildReportForm(),
          const SizedBox(height: 28),
          const Text(
            'Previous reports',
            style: TextStyle(
              fontSize: 21,
              fontWeight: FontWeight.w700,
              color: AppTheme.textDark,
            ),
          ),
          const SizedBox(height: 14),
          _buildReportHistory(),
          const SizedBox(height: 20),
        ],
      ),
    );
  }

  Widget _buildHeader() {
    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [
            AppTheme.primary,
            AppTheme.darkGreen,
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
                  'Daily Work Reports',
                  style: TextStyle(
                    fontSize: 23,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                ),
                SizedBox(height: 8),
                Text(
                  'Keep your administrator updated.',
                  style: TextStyle(
                    color: Colors.white70,
                    fontSize: 13,
                  ),
                ),
              ],
            ),
          ),
          SizedBox(width: 12),
          Icon(
            Icons.assignment_outlined,
            size: 42,
            color: Colors.white,
          ),
        ],
      ),
    );
  }

  Widget _buildReportForm() {
    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: AppTheme.border,
        ),
      ),
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment:
              CrossAxisAlignment.stretch,
          children: [
            const Text(
              'Create new report',
              style: TextStyle(
                fontSize: 19,
                fontWeight: FontWeight.bold,
                color: AppTheme.textDark,
              ),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                const Icon(
                  Icons.calendar_today_outlined,
                  size: 17,
                  color: AppTheme.primary,
                ),
                const SizedBox(width: 9),
                Text(
                  DateFormat('EEEE, d MMMM yyyy')
                      .format(DateTime.now()),
                  style: const TextStyle(
                    color: AppTheme.textLight,
                    fontSize: 13,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 18),
            const Divider(),
            const SizedBox(height: 16),

            _field(
              label: 'Report title',
              hint: 'e.g. Daily operations report',
              controller: _titleController,
              required: true,
              maxLength: 120,
            ),

            const SizedBox(height: 16),

            _field(
              label: 'Completed tasks',
              hint: 'Describe what you accomplished today...',
              controller: _tasksController,
              required: true,
              maxLines: 5,
              maxLength: 5000,
            ),

            const SizedBox(height: 16),

            _field(
              label: 'Challenges encountered',
              hint: 'Describe any difficulties experienced...',
              controller: _challengesController,
              maxLines: 3,
              maxLength: 3000,
            ),

            const SizedBox(height: 16),

            _field(
              label: 'Pending tasks',
              hint: 'What still needs to be completed?',
              controller: _pendingController,
              maxLines: 3,
              maxLength: 3000,
            ),

            const SizedBox(height: 24),

            ElevatedButton.icon(
              onPressed:
                  _loading ? null : _submitReport,
              icon: _loading
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(Icons.send_outlined),
              label: Text(
                _loading
                    ? 'Submitting...'
                    : 'Submit Report',
              ),
            ),

            const SizedBox(height: 12),

            const Text(
              'Your report will be available to '
              'your authorized administrator.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 11,
                color: AppTheme.textLight,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _field({
    required String label,
    required String hint,
    required TextEditingController controller,
    bool required = false,
    int maxLines = 1,
    int maxLength = 3000,
  }) {
    return Column(
      crossAxisAlignment:
          CrossAxisAlignment.start,
      children: [
        Text(
          required ? '$label *' : '$label (optional)',
          style: const TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: AppTheme.textDark,
          ),
        ),
        const SizedBox(height: 9),
        TextFormField(
          controller: controller,
          enabled: !_loading,
          maxLines: maxLines,
          maxLength: maxLength,
          decoration: InputDecoration(
            hintText: hint,
            alignLabelWithHint: true,
          ),
          validator: (value) {
            if (required &&
                (value == null ||
                    value.trim().isEmpty)) {
              return 'This field is required.';
            }
            return null;
          },
        ),
      ],
    );
  }

  Widget _buildReportHistory() {
    return StreamBuilder<
        QuerySnapshot<Map<String, dynamic>>>(
      stream: _reportsStream,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return const Padding(
            padding: EdgeInsets.all(20),
            child: Text(
              'Unable to load previous reports.',
            ),
          );
        }

        if (!snapshot.hasData) {
          return const Center(
            child: CircularProgressIndicator(
              color: AppTheme.primary,
            ),
          );
        }

        final reports = snapshot.data!.docs.toList();

        reports.sort((a, b) {
          final first = a.data()['submittedAt'];
          final second = b.data()['submittedAt'];

          final firstTime = first is Timestamp
              ? first.millisecondsSinceEpoch
              : 0;

          final secondTime = second is Timestamp
              ? second.millisecondsSinceEpoch
              : 0;

          return secondTime.compareTo(firstTime);
        });

        if (reports.isEmpty) {
          return Container(
            padding: const EdgeInsets.all(30),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius:
                  BorderRadius.circular(16),
              border: Border.all(
                color: AppTheme.border,
              ),
            ),
            child: const Column(
              children: [
                Icon(
                  Icons.description_outlined,
                  size: 45,
                  color: AppTheme.textLight,
                ),
                SizedBox(height: 12),
                Text(
                  'No reports submitted yet.',
                  style: TextStyle(
                    color: AppTheme.textLight,
                  ),
                ),
              ],
            ),
          );
        }

        return Column(
          children: reports.map((document) {
            return _reportCard(document.data());
          }).toList(),
        );
      },
    );
  }

  Widget _reportCard(Map<String, dynamic> report) {
    final reviewed =
        report['status'] == 'reviewed';

    final submittedAt = report['submittedAt'];

    final date = submittedAt is Timestamp
        ? DateFormat('d MMM yyyy, hh:mm a')
            .format(
              submittedAt.toDate().toLocal(),
            )
        : 'Submitting...';

    final statusColor = reviewed
        ? AppTheme.primary
        : Colors.orange.shade800;

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(15),
        border: Border.all(
          color: AppTheme.border,
        ),
      ),
      child: ListTile(
        contentPadding: const EdgeInsets.all(14),
        leading: Container(
          width: 46,
          height: 46,
          decoration: BoxDecoration(
            color: const Color(0xFFEAF5EF),
            borderRadius: BorderRadius.circular(12),
          ),
          child: const Icon(
            Icons.description_outlined,
            color: AppTheme.primary,
          ),
        ),
        title: Text(
          report['title']?.toString() ?? 'Report',
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            fontWeight: FontWeight.w700,
            fontSize: 14,
          ),
        ),
        subtitle: Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Text(
            date,
            style: const TextStyle(
              fontSize: 11,
              color: AppTheme.textLight,
            ),
          ),
        ),
        trailing: Container(
          padding: const EdgeInsets.symmetric(
            horizontal: 10,
            vertical: 7,
          ),
          decoration: BoxDecoration(
            color: statusColor.withValues(
              alpha: 0.10,
            ),
            borderRadius: BorderRadius.circular(20),
          ),
          child: Text(
            reviewed ? 'Reviewed' : 'Submitted',
            style: TextStyle(
              color: statusColor,
              fontSize: 10,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        onTap: () => _showReportDetails(report),
      ),
    );
  }

  void _showReportDetails(
    Map<String, dynamic> report,
  ) {
    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          backgroundColor: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          title: Text(
            report['title']?.toString() ?? 'Report',
            style: const TextStyle(
              fontWeight: FontWeight.bold,
            ),
          ),
          content: SizedBox(
            width: 450,
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment:
                    CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  _detail(
                    'Completed tasks',
                    report['completedTasks'],
                  ),
                  _detail(
                    'Challenges encountered',
                    report['challenges'],
                  ),
                  _detail(
                    'Pending tasks',
                    report['pendingTasks'],
                  ),
                  _detail(
                    'Status',
                    report['status'] == 'reviewed'
                        ? 'Reviewed'
                        : 'Submitted',
                  ),
                  if (report['adminFeedback'] != null)
                    _detail(
                      'Administrator feedback',
                      report['adminFeedback'],
                    ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () =>
                  Navigator.pop(context),
              child: const Text('Close'),
            ),
          ],
        );
      },
    );
  }

  Widget _detail(String label, dynamic value) {
    final text = value?.toString().trim() ?? '';

    return Padding(
      padding: const EdgeInsets.only(bottom: 18),
      child: Column(
        crossAxisAlignment:
            CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(
              fontWeight: FontWeight.w700,
              color: AppTheme.primary,
              fontSize: 13,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            text.isEmpty ? 'Not provided' : text,
            style: const TextStyle(
              fontSize: 14,
              height: 1.5,
              color: AppTheme.textDark,
            ),
          ),
        ],
      ),
    );
  }
}
