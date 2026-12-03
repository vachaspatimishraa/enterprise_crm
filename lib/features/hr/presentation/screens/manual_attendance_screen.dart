import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/logging/crm_logger.dart';
import '../../../approvals/domain/entities/approval_priority.dart';
import '../../../approvals/domain/services/approval_bridge.dart';
import '../../../auth/domain/entities/crm_module.dart';
import '../../../auth/domain/entities/current_user.dart';
import '../../../auth/presentation/screens/access_restricted_screen.dart';
import '../../domain/entities/attendance_daily.dart';
import '../../domain/entities/employee.dart';
import '../../domain/entities/employment_status.dart';
import '../../domain/inputs/manual_attendance_input.dart';
import '../../domain/policies/hr_access_policy.dart';
import '../../domain/repositories/attendance_management_repository.dart';
import '../../domain/repositories/employee_repository.dart';

class ManualAttendanceScreen extends StatefulWidget {
  final CurrentUser user;
  final AttendanceManagementRepository repository;
  final EmployeeRepository employeeRepository;
  final DateTime? initialDate;

  const ManualAttendanceScreen({
    super.key,
    required this.user,
    required this.repository,
    required this.employeeRepository,
    this.initialDate,
  });

  @override
  State<ManualAttendanceScreen> createState() => _ManualAttendanceScreenState();
}

class _ManualAttendanceScreenState extends State<ManualAttendanceScreen> {
  final _formKey = GlobalKey<FormState>();
  final _reasonController = TextEditingController();
  late final Future<List<Employee>> _employees;
  late DateTime _date;
  DateTime? _endDate;
  String? _employeeId;
  TimeOfDay? _checkIn;
  TimeOfDay? _checkOut;
  AttendanceDailyStatus _status = AttendanceDailyStatus.present;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final initial = widget.initialDate ?? DateTime.now();
    _date = DateTime(initial.year, initial.month, initial.day);
    _employees = widget.employeeRepository.getEmployees();
  }

  @override
  void dispose() {
    _reasonController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!HrAccessPolicy.canManageAttendance(widget.user)) {
      return const AccessRestrictedScreen();
    }
    return Scaffold(
      key: const Key('manual_attendance_scaffold'),
      appBar: AppBar(title: const Text('Add Manual Attendance')),
      body: FutureBuilder<List<Employee>>(
        future: _employees,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return Center(
              child: Text('Unable to load employees: ${snapshot.error}'),
            );
          }
          final employees = snapshot.data!
              .where(
                (employee) =>
                    employee.employmentStatus != EmploymentStatus.inactive,
              )
              .toList();
          final requiresCheckIn = {
            AttendanceDailyStatus.present,
            AttendanceDailyStatus.halfDay,
            AttendanceDailyStatus.onDuty,
          }.contains(_status);
          return SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 720),
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Card(
                        color: Theme.of(context).colorScheme.secondaryContainer,
                        child: const Padding(
                          padding: EdgeInsets.all(16),
                          child: Text(
                            'Record past corrections or future attendance (such as planned leave). Manual changes require a reason; check-in/out times are optional for Leave, Absent, Holiday, and Week off.',
                          ),
                        ),
                      ),
                      if (_error != null) ...[
                        const SizedBox(height: 12),
                        Text(
                          _error!,
                          key: const Key('manual_attendance_error'),
                          style: TextStyle(
                            color: Theme.of(context).colorScheme.error,
                          ),
                        ),
                      ],
                      const SizedBox(height: 16),
                      DropdownButtonFormField<String>(
                        key: const Key('manual_attendance_employee'),
                        initialValue: _employeeId,
                        decoration: const InputDecoration(
                          labelText: 'Employee *',
                          border: OutlineInputBorder(),
                        ),
                        items: [
                          for (final employee in employees)
                            DropdownMenuItem(
                              value: employee.id,
                              child: Text(
                                '${employee.fullName} · ${employee.department ?? 'No department'}',
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                        ],
                        onChanged: (value) =>
                            setState(() => _employeeId = value),
                        validator: (value) =>
                            value == null ? 'Please select an employee' : null,
                      ),
                      const SizedBox(height: 16),
                      LayoutBuilder(
                        builder: (context, constraints) {
                          final startField = _DateField(
                            fieldKey: const Key('manual_attendance_date'),
                            prefix: _endDate == null ? 'Date' : 'From',
                            date: _date,
                            firstDate: DateTime(2020),
                            lastDate: DateTime(2035),
                            onChanged: (value) => setState(() {
                              _date = value;
                              if (_endDate != null && _endDate!.isBefore(value)) {
                                _endDate = value;
                              }
                            }),
                          );
                          final endField = _OptionalEndDateField(
                            endDate: _endDate,
                            firstDate: _date,
                            lastDate: DateTime(2035),
                            onChanged: (value) =>
                                setState(() => _endDate = value),
                          );
                          if (constraints.maxWidth < 520) {
                            return Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                startField,
                                const SizedBox(height: 12),
                                endField,
                              ],
                            );
                          }
                          return Row(
                            children: [
                              Expanded(child: startField),
                              const SizedBox(width: 12),
                              Expanded(child: endField),
                            ],
                          );
                        },
                      ),
                      const SizedBox(height: 16),
                      DropdownButtonFormField<AttendanceDailyStatus>(
                        key: const Key('manual_attendance_status'),
                        initialValue: _status,
                        decoration: const InputDecoration(
                          labelText: 'Daily status *',
                          border: OutlineInputBorder(),
                        ),
                        items: [
                          for (final status in AttendanceDailyStatus.values)
                            DropdownMenuItem(
                              value: status,
                              child: Text(_statusLabel(status)),
                            ),
                        ],
                        onChanged: (value) {
                          if (value != null) setState(() => _status = value);
                        },
                      ),
                      const SizedBox(height: 16),
                      LayoutBuilder(
                        builder: (context, constraints) {
                          final inField = _TimeField(
                            fieldKey: const Key('manual_attendance_in'),
                            label: requiresCheckIn
                                ? 'Check-in *'
                                : 'Check-in (optional)',
                            value: _checkIn,
                            onChanged: (value) =>
                                setState(() => _checkIn = value),
                          );
                          final outField = _TimeField(
                            fieldKey: const Key('manual_attendance_out'),
                            label: 'Check-out (optional)',
                            value: _checkOut,
                            onChanged: (value) =>
                                setState(() => _checkOut = value),
                          );
                          if (constraints.maxWidth < 520) {
                            return Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                inField,
                                const SizedBox(height: 12),
                                outField,
                              ],
                            );
                          }
                          return Row(
                            children: [
                              Expanded(child: inField),
                              const SizedBox(width: 12),
                              Expanded(child: outField),
                            ],
                          );
                        },
                      ),
                      const SizedBox(height: 16),
                      TextFormField(
                        key: const Key('manual_attendance_reason'),
                        controller: _reasonController,
                        minLines: 3,
                        maxLines: 5,
                        decoration: const InputDecoration(
                          labelText: 'Reason *',
                          hintText: 'Explain why this manual entry is required',
                          border: OutlineInputBorder(),
                        ),
                        validator: (value) =>
                            value == null || value.trim().isEmpty
                            ? 'A reason is required for audit history'
                            : null,
                      ),
                      const SizedBox(height: 24),
                      FilledButton.icon(
                        key: const Key('manual_attendance_submit'),
                        onPressed: _saving ? null : _submit,
                        icon: _saving
                            ? const SizedBox.square(
                                dimension: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : const Icon(Icons.save_outlined),
                        label: const Text('Save manual attendance'),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    final sampleIn = _combineForDay(_date, _checkIn);
    final sampleOut = _combineForDay(_date, _checkOut);
    if ({
          AttendanceDailyStatus.present,
          AttendanceDailyStatus.halfDay,
          AttendanceDailyStatus.onDuty,
        }.contains(_status) &&
        sampleIn == null) {
      setState(() => _error = 'Check-in is required for this status.');
      return;
    }
    if (sampleIn != null &&
        sampleOut != null &&
        !sampleOut.isAfter(sampleIn)) {
      setState(() => _error = 'Check-out must be later than check-in.');
      return;
    }

    final startDay = DateTime(_date.year, _date.month, _date.day);
    final endDay = _endDate == null
        ? startDay
        : DateTime(_endDate!.year, _endDate!.month, _endDate!.day);
    if (endDay.isBefore(startDay)) {
      setState(() => _error = 'End date must not be before start date.');
      return;
    }
    final totalDays = endDay.difference(startDay).inDays + 1;
    if (totalDays > 60) {
      setState(
        () => _error = 'Please limit a single attendance entry to 60 days.',
      );
      return;
    }

    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      for (var offset = 0; offset < totalDays; offset++) {
        final day = startDay.add(Duration(days: offset));
        await widget.repository.recordManualAttendance(
          ManualAttendanceInput(
            employeeId: _employeeId!,
            date: day,
            checkIn: _combineForDay(day, _checkIn),
            checkOut: _combineForDay(day, _checkOut),
            status: _status,
            reason: _reasonController.text.trim(),
            recordedBy: widget.user.id,
          ),
        );
      }
      if (mounted) {
        ApprovalBridge? approvalBridge;
        try {
          approvalBridge = context.read<ApprovalBridge?>();
        } catch (_) {
          approvalBridge = null;
        }
        if (approvalBridge != null) {
          try {
            final employeeList = await _employees;
            final matched = employeeList.cast<Employee?>().firstWhere(
              (e) => e?.id == _employeeId,
              orElse: () => null,
            );
            final formattedStart = _formatDay(startDay);
            final formattedRange = totalDays == 1
                ? formattedStart
                : '$formattedStart to ${_formatDay(endDay)}';
            await approvalBridge.submitForApproval(
              module: CrmModule.hrPayroll,
              entityType: 'attendance_correction',
              entityId: 'att-${_employeeId!}-$formattedStart',
              entityTitle:
                  'Attendance (${_statusLabel(_status)}): ${matched?.fullName ?? _employeeId!} ($formattedRange)',
              requester: widget.user,
              priority: ApprovalPriority.normal,
              metadata: {
                'employee_id': _employeeId!,
                'employee_name': matched?.fullName ?? _employeeId!,
                'target_date': formattedStart,
                if (totalDays > 1) 'end_date': _formatDay(endDay),
                'status': _statusLabel(_status),
                'reason': _reasonController.text.trim(),
              },
            );
          } catch (e, st) {
            CrmLogger.warning(
              'ManualAttendanceScreen',
              'Non-blocking approval submission failed: $e',
              e,
              st,
            );
          }
        }
      }
      if (mounted) Navigator.of(context).pop(true);
    } catch (error) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = error.toString().replaceFirst('AttendanceException: ', '');
        });
      }
    }
  }

  DateTime? _combineForDay(DateTime day, TimeOfDay? value) => value == null
      ? null
      : DateTime(day.year, day.month, day.day, value.hour, value.minute);

  static String _formatDay(DateTime day) =>
      '${day.year}-${day.month.toString().padLeft(2, '0')}-${day.day.toString().padLeft(2, '0')}';

  static String _statusLabel(AttendanceDailyStatus value) => switch (value) {
    AttendanceDailyStatus.present => 'Present',
    AttendanceDailyStatus.absent => 'Absent',
    AttendanceDailyStatus.halfDay => 'Half-day',
    AttendanceDailyStatus.leave => 'Leave',
    AttendanceDailyStatus.holiday => 'Holiday',
    AttendanceDailyStatus.weekOff => 'Week off',
    AttendanceDailyStatus.onDuty => 'On duty',
  };
}

class _DateField extends StatelessWidget {
  final Key fieldKey;
  final String prefix;
  final DateTime date;
  final DateTime firstDate;
  final DateTime lastDate;
  final ValueChanged<DateTime> onChanged;
  const _DateField({
    required this.fieldKey,
    required this.prefix,
    required this.date,
    required this.firstDate,
    required this.lastDate,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) => OutlinedButton.icon(
    key: fieldKey,
    onPressed: () async {
      final picked = await showDatePicker(
        context: context,
        initialDate: date,
        firstDate: firstDate,
        lastDate: lastDate,
      );
      if (picked != null) onChanged(picked);
    },
    icon: const Icon(Icons.event_outlined),
    label: Text(
      '$prefix: ${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}',
    ),
  );
}

class _OptionalEndDateField extends StatelessWidget {
  final DateTime? endDate;
  final DateTime firstDate;
  final DateTime lastDate;
  final ValueChanged<DateTime?> onChanged;
  const _OptionalEndDateField({
    required this.endDate,
    required this.firstDate,
    required this.lastDate,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Expanded(
        child: OutlinedButton.icon(
          key: const Key('manual_attendance_end_date'),
          onPressed: () async {
            final initial = endDate != null && !endDate!.isBefore(firstDate)
                ? endDate!
                : firstDate;
            final picked = await showDatePicker(
              context: context,
              initialDate: initial,
              firstDate: firstDate,
              lastDate: lastDate,
            );
            if (picked != null) onChanged(picked);
          },
          icon: const Icon(Icons.date_range_outlined),
          label: Text(
            endDate == null
                ? 'End date (optional)'
                : 'To: ${endDate!.year}-${endDate!.month.toString().padLeft(2, '0')}-${endDate!.day.toString().padLeft(2, '0')}',
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ),
      if (endDate != null)
        IconButton(
          key: const Key('manual_attendance_end_date_clear'),
          tooltip: 'Clear end date',
          onPressed: () => onChanged(null),
          icon: const Icon(Icons.close),
        ),
    ],
  );
}

class _TimeField extends StatelessWidget {
  final Key fieldKey;
  final String label;
  final TimeOfDay? value;
  final ValueChanged<TimeOfDay?> onChanged;
  const _TimeField({
    required this.fieldKey,
    required this.label,
    required this.value,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) => OutlinedButton.icon(
    key: fieldKey,
    onPressed: () async {
      final picked = await showTimePicker(
        context: context,
        initialTime: value ?? const TimeOfDay(hour: 9, minute: 0),
      );
      if (picked != null) onChanged(picked);
    },
    icon: const Icon(Icons.schedule_outlined),
    label: Text(value == null ? label : '$label: ${value!.format(context)}'),
  );
}
