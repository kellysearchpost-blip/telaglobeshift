
import 'package:flutter/material.dart';

import 'app_theme.dart';
import 'employee_service.dart';
import 'attendance_settings.dart';

class AddEmployeeDialog extends StatefulWidget {
  final String companyId;

  const AddEmployeeDialog({
    super.key,
    required this.companyId,
  });

  @override
  State<AddEmployeeDialog> createState() =>
      _AddEmployeeDialogState();
}

class _AddEmployeeDialogState
    extends State<AddEmployeeDialog> {
  final _formKey = GlobalKey<FormState>();

  final _service = EmployeeService();

  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _employeeIdController = TextEditingController();
  final _departmentController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController =
      TextEditingController();

  String _mode = 'flexible';
  String? _workplaceId;
  bool _active = true;
  bool _saving = false;
  bool _hidePassword = true;
  bool _hideConfirmPassword = true;

  String? _error;

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _employeeIdController.dispose();
    _departmentController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();

    super.dispose();
  }

  // ==========================================
  // REGISTER EMPLOYEE
  // ==========================================

  Future<void> _submit() async {
    if (_saving) return;

    if (!_formKey.currentState!.validate()) {
      return;
    }

    setState(() {
      _saving = true;
      _error = null;
    });

    try {
      await _service.createEmployee(
        companyId: widget.companyId,
        fullName: _nameController.text,
        email: _emailController.text,
        employeeId: _employeeIdController.text,
        department: _departmentController.text,
        password: _passwordController.text,
        active: _active,
        attendanceMode: _mode,
        workplaceIds: _mode == 'restricted' && _workplaceId != null ? [_workplaceId!] : [],
      );

      if (!mounted) return;

      setState(() => _saving = false);

      Navigator.of(context).pop(true);

    } catch (error) {
      if (!mounted) return;

      setState(() {
        _error = _service.errorMessage(error);
        _saving = false;
      });
    }
  }

  // ==========================================
  // MAIN INTERFACE
  // ==========================================

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !_saving,
      child: AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
        ),

        title: Row(
          children: [
            Container(
              width: 46,
              height: 46,
              decoration: BoxDecoration(
                color: const Color(0xFFE5F3ED),
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Icon(
                Icons.person_add_alt_1_outlined,
                color: AppTheme.primary,
              ),
            ),

            const SizedBox(width: 12),

            const Expanded(
              child: Column(
                crossAxisAlignment:
                    CrossAxisAlignment.start,
                children: [
                  Text(
                    'Add new employee',
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  SizedBox(height: 4),
                  Text(
                    'Register a company employee',
                    style: TextStyle(
                      fontSize: 12,
                      color: AppTheme.textLight,
                      fontWeight: FontWeight.normal,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),

        content: SizedBox(
          width: 520,
          child: SingleChildScrollView(
            child: Form(
              key: _formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment:
                    CrossAxisAlignment.stretch,
                children: [

                  // ERROR MESSAGE

                  if (_error != null) ...[
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Colors.red.shade50,
                        borderRadius:
                            BorderRadius.circular(10),
                        border: Border.all(
                          color: Colors.red.shade100,
                        ),
                      ),
                      child: Text(
                        _error!,
                        style: TextStyle(
                          color: Colors.red.shade800,
                          fontSize: 13,
                        ),
                      ),
                    ),

                    const SizedBox(height: 16),
                  ],

                  // PERSONAL INFORMATION

                  _sectionTitle('Personal information'),

                  const SizedBox(height: 12),

                  TextFormField(
                    controller: _nameController,
                    enabled: !_saving,
                    textCapitalization:
                        TextCapitalization.words,
                    maxLength: 120,
                    decoration: const InputDecoration(
                      labelText: 'Full name',
                      hintText: 'Enter employee full name',
                      prefixIcon:
                          Icon(Icons.person_outline),
                      counterText: '',
                    ),
                    validator: (value) {
                      if (value == null ||
                          value.trim().isEmpty) {
                        return 'Enter employee full name.';
                      }
                      return null;
                    },
                  ),

                  const SizedBox(height: 16),

                  TextFormField(
                    controller: _emailController,
                    enabled: !_saving,
                    keyboardType:
                        TextInputType.emailAddress,
                    autocorrect: false,
                    maxLength: 254,
                    decoration: const InputDecoration(
                      labelText: 'Email address',
                      hintText: 'employee@example.com',
                      prefixIcon:
                          Icon(Icons.email_outlined),
                      counterText: '',
                    ),
                    validator: (value) {
                      final email = value?.trim() ?? '';

                      if (!RegExp(
                        r'^[^@\s]+@[^@\s]+\.[^@\s]+$',
                      ).hasMatch(email)) {
                        return 'Enter a valid email address.';
                      }

                      return null;
                    },
                  ),

                  const SizedBox(height: 24),

                  // EMPLOYMENT INFORMATION

                  _sectionTitle('Employment information'),

                  const SizedBox(height: 12),

                  TextFormField(
                    controller: _employeeIdController,
                    enabled: !_saving,
                    textCapitalization:
                        TextCapitalization.characters,
                    maxLength: 50,
                    decoration: const InputDecoration(
                      labelText: 'Employee ID',
                      hintText: 'EMP002',
                      prefixIcon:
                          Icon(Icons.badge_outlined),
                      counterText: '',
                    ),
                    validator: (value) {
                      if (value == null ||
                          value.trim().isEmpty) {
                        return 'Enter employee ID.';
                      }
                      return null;
                    },
                  ),

                  const SizedBox(height: 16),

                  TextFormField(
                    controller: _departmentController,
                    enabled: !_saving,
                    textCapitalization:
                        TextCapitalization.words,
                    maxLength: 100,
                    decoration: const InputDecoration(
                      labelText: 'Department',
                      hintText: 'Operations, Sales, IT...',
                      prefixIcon:
                          Icon(Icons.business_outlined),
                      counterText: '',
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

                  // COMPANY INFORMATION

                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: AppTheme.background,
                      borderRadius:
                          BorderRadius.circular(12),
                      border: Border.all(
                        color: AppTheme.border,
                      ),
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.business,
                          color: AppTheme.primary,
                        ),

                        const SizedBox(width: 12),

                        Expanded(
                          child: Column(
                            crossAxisAlignment:
                                CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Company',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: AppTheme.textLight,
                                ),
                              ),

                              const SizedBox(height: 4),

                              Text(
                                widget.companyId,
                                style: const TextStyle(
                                  fontWeight:
                                      FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ),

                        const Icon(
                          Icons.lock_outline,
                          size: 18,
                          color: AppTheme.textLight,
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 24),

                  AttendanceSettings(companyId: widget.companyId, mode: _mode,
                    workplaceId: _workplaceId, enabled: !_saving,
                    onChanged: (mode, id) => setState(() { _mode = mode; _workplaceId = id; })),
                  const SizedBox(height: 24),
                  // LOGIN CREDENTIALS

                  _sectionTitle('Login credentials'),

                  const SizedBox(height: 12),

                  TextFormField(
                    controller: _passwordController,
                    enabled: !_saving,
                    obscureText: _hidePassword,
                    autocorrect: false,
                    enableSuggestions: false,
                    decoration: InputDecoration(
                      labelText: 'Initial password',
                      hintText: 'At least 8 characters',
                      prefixIcon:
                          const Icon(Icons.lock_outline),
                      suffixIcon: IconButton(
                        onPressed: () {
                          setState(() {
                            _hidePassword = !_hidePassword;
                          });
                        },
                        icon: Icon(
                          _hidePassword
                              ? Icons.visibility_off_outlined
                              : Icons.visibility_outlined,
                        ),
                      ),
                    ),
                    validator: (value) {
                      if (value == null ||
                          value.length < 8) {
                        return 'Use at least 8 characters.';
                      }

                      return null;
                    },
                  ),

                  const SizedBox(height: 16),

                  TextFormField(
                    controller: _confirmPasswordController,
                    enabled: !_saving,
                    obscureText: _hideConfirmPassword,
                    autocorrect: false,
                    enableSuggestions: false,
                    decoration: InputDecoration(
                      labelText: 'Confirm password',
                      prefixIcon:
                          const Icon(Icons.lock_outline),
                      suffixIcon: IconButton(
                        onPressed: () {
                          setState(() {
                            _hideConfirmPassword =
                                !_hideConfirmPassword;
                          });
                        },
                        icon: Icon(
                          _hideConfirmPassword
                              ? Icons.visibility_off_outlined
                              : Icons.visibility_outlined,
                        ),
                      ),
                    ),
                    validator: (value) {
                      if (value != _passwordController.text) {
                        return 'Passwords do not match.';
                      }

                      return null;
                    },
                  ),

                  const SizedBox(height: 16),

                  // ACCOUNT STATUS

                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    value: _active,
                    activeThumbColor: AppTheme.primary,
                    onChanged: _saving
                        ? null
                        : (value) {
                            setState(() => _active = value);
                          },
                    title: const Text(
                      'Activate employee immediately',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    subtitle: const Text(
                      'Allow employee application access.',
                      style: TextStyle(fontSize: 12),
                    ),
                  ),

                  const SizedBox(height: 12),

                  // INFORMATION NOTICE

                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: const Color(0xFFE5F3ED),
                      borderRadius:
                          BorderRadius.circular(10),
                    ),
                    child: const Row(
                      crossAxisAlignment:
                          CrossAxisAlignment.start,
                      children: [
                        Icon(
                          Icons.info_outline,
                          color: AppTheme.primary,
                          size: 20,
                        ),

                        SizedBox(width: 10),

                        Expanded(
                          child: Text(
                            'The employee can sign in using '
                            'the registered email and password. '
                            'Share the initial password securely. '
                            'Passwords are not stored in Firestore.',
                            style: TextStyle(
                              fontSize: 12,
                              height: 1.5,
                              color: AppTheme.darkGreen,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),

        actionsPadding: const EdgeInsets.fromLTRB(
          24, 0, 24, 24,
        ),

        actions: [
          TextButton(
            onPressed: _saving
                ? null
                : () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),

          ElevatedButton.icon(
            onPressed: _saving ? null : _submit,

            icon: _saving
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                : const Icon(Icons.person_add_outlined),

            label: Text(
              _saving
                  ? 'Creating employee...'
                  : 'Create employee',
            ),
          ),
        ],
      ),
    );
  }

  // ==========================================
  // SECTION TITLE
  // ==========================================

  Widget _sectionTitle(String title) {
    return Text(
      title,
      style: const TextStyle(
        fontSize: 15,
        fontWeight: FontWeight.w700,
        color: AppTheme.textDark,
      ),
    );
  }
}
