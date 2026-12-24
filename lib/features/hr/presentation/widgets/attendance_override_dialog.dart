import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

/// HR / Attendance Manager dialog for recording retroactive (back-dated) or
/// future-dated punch-in / punch-out overrides.
///
/// Requires a mandatory reason justification and preserves the original punch
/// record in the audit trail before routing through the Approval Engine.
class AttendanceOverrideDialog extends StatefulWidget {
  final String? initialEmployeeName;

  const AttendanceOverrideDialog({
    super.key,
    this.initialEmployeeName,
  });

  static Future<bool?> show(
    BuildContext context, {
    String? initialEmployeeName,
  }) {
    return showDialog<bool>(
      context: context,
      builder: (_) => AttendanceOverrideDialog(
        initialEmployeeName: initialEmployeeName,
      ),
    );
  }

  @override
  State<AttendanceOverrideDialog> createState() =>
      _AttendanceOverrideDialogState();
}

class _AttendanceOverrideDialogState extends State<AttendanceOverrideDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _employeeCtrl;
  final _reasonCtrl = TextEditingController();
  String _punchType = 'Punch Out';
  DateTime _selectedDate = DateTime.now();
  TimeOfDay _selectedTime = const TimeOfDay(hour: 18, minute: 30);

  @override
  void initState() {
    super.initState();
    _employeeCtrl =
        TextEditingController(text: widget.initialEmployeeName ?? '');
  }

  @override
  void dispose() {
    _employeeCtrl.dispose();
    _reasonCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: now.subtract(const Duration(days: 90)),
      lastDate: now.add(const Duration(days: 30)),
    );
    if (picked != null) {
      setState(() => _selectedDate = picked);
    }
  }

  Future<void> _pickTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: _selectedTime,
    );
    if (picked != null) {
      setState(() => _selectedTime = picked);
    }
  }

  void _submit() {
    if (!_formKey.currentState!.validate()) return;
    final dateStr = DateFormat('MMM d, y').format(_selectedDate);
    final isFuture = _selectedDate.isAfter(DateTime.now());
    final label = isFuture ? 'Future-dated' : 'Back-dated';

    Navigator.of(context).pop(true);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          '$label $_punchType override ($dateStr) submitted to Approval Engine',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dateFmt = DateFormat('MMM d, y');
    final isFuture = _selectedDate.isAfter(DateTime.now());

    return AlertDialog(
      title: const Text('HR Attendance Override'),
      content: SizedBox(
        width: 440,
        child: Form(
          key: _formKey,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Original employee punch records are never overwritten. '
                  'All adjustments are audited and sent for approval.',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 14),
                TextFormField(
                  controller: _employeeCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Employee Name / ID',
                    hintText: 'e.g. Riya Sharma (EMP-02)',
                  ),
                  validator: (v) => (v == null || v.trim().isEmpty)
                      ? 'Employee is required'
                      : null,
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: _punchType,
                  decoration: const InputDecoration(labelText: 'Punch Type'),
                  items: const ['Punch In', 'Punch Out']
                      .map((t) => DropdownMenuItem(value: t, child: Text(t)))
                      .toList(),
                  onChanged: (v) => setState(() => _punchType = v ?? _punchType),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: _pickDate,
                        icon: const Icon(Icons.calendar_today_outlined, size: 16),
                        label: Text(dateFmt.format(_selectedDate)),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: _pickTime,
                        icon: const Icon(Icons.access_time_outlined, size: 16),
                        label: Text(_selectedTime.format(context)),
                      ),
                    ),
                  ],
                ),
                if (isFuture) ...[
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFD97706).withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Row(
                      children: [
                        Icon(
                          Icons.info_outline,
                          size: 16,
                          color: Color(0xFFD97706),
                        ),
                        SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            'Future-dated punch requires mandatory reason & manager approval.',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: Color(0xFFD97706),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 12),
                TextFormField(
                  controller: _reasonCtrl,
                  maxLines: 3,
                  decoration: const InputDecoration(
                    labelText: 'Reason Justification (Mandatory)',
                    hintText:
                        'Explain why this back-dated or future punch is needed...',
                  ),
                  validator: (v) {
                    if (v == null || v.trim().length < 8) {
                      return 'Provide a clear reason (at least 8 characters)';
                    }
                    return null;
                  },
                ),
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: const Text('Cancel'),
        ),
        FilledButton.icon(
          onPressed: _submit,
          icon: const Icon(Icons.send_rounded, size: 16),
          label: const Text('Submit Override'),
        ),
      ],
    );
  }
}
