import 'package:geolocator/geolocator.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/widgets/crm_empty_state.dart';
import '../../../../core/widgets/crm_skeleton_loader.dart';
import '../../../auth/domain/entities/current_user.dart';
import '../../data/services/attendance_api_service.dart';

/// Universal employee self-service Attendance & Leave screen.
///
/// Shown to every user/employee EXCEPT `SUPER_ADMIN`. Enforces real GPS
/// geofencing and Admin-adjustable server-side punch-in/out time windows
/// (default: 9:20–9:40 AM punch-in, 6:20–6:40 PM punch-out IST).
class MyAttendanceScreen extends StatefulWidget {
  final CurrentUser user;

  const MyAttendanceScreen({super.key, required this.user});

  @override
  State<MyAttendanceScreen> createState() => _MyAttendanceScreenState();
}

class _MyAttendanceScreenState extends State<MyAttendanceScreen> {
  final _dateFmt = DateFormat('yyyy-MM-dd');
  final _displayFmt = DateFormat('dd MMM yyyy');

  late DateTime _fromDate;
  late DateTime _toDate;
  bool _loading = false;
  bool _punching = false;
  String? _error;

  Map<String, dynamic>? _policy;
  Map<String, dynamic>? _todayLog;
  Map<String, dynamic> _summary = const {};
  List<Map<String, dynamic>> _records = const [];
  List<Map<String, dynamic>> _myLeaves = const [];
  List<Map<String, dynamic>> _pendingLeaves = const [];

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _fromDate = DateTime(now.year, now.month, 1);
    _toDate = now;
    _loadAll();
  }

  Future<void> _loadAll() async {
    final api = AttendanceApiService.active;
    if (api == null) {
      setState(() {
        _error = 'Connect to live backend API to use geofenced attendance.';
        _loading = false;
      });
      return;
    }

    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final results = await Future.wait([
        api.getMyAttendance(
          from: _dateFmt.format(_fromDate),
          to: _dateFmt.format(_toDate),
        ),
        api.getMyLeaves(),
        if (widget.user.isAdmin) api.getPendingLeaves(),
      ]);
      final att = results[0] as Map<String, dynamic>;
      if (!mounted) return;
      setState(() {
        _policy = att['policy'] as Map<String, dynamic>?;
        _todayLog = att['todayLog'] as Map<String, dynamic>?;
        _summary = att['summary'] as Map<String, dynamic>? ?? const {};
        _records = (att['records'] as List<dynamic>? ?? const [])
            .whereType<Map<String, dynamic>>()
            .toList(growable: false);
        _myLeaves = results[1] as List<Map<String, dynamic>>;
        _pendingLeaves = widget.user.isAdmin && results.length > 2
            ? results[2] as List<Map<String, dynamic>>
            : const [];
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = api.extractError(e, 'Unable to load attendance.');
        _loading = false;
      });
    }
  }

  Future<void> _doPunch(String type) async {
    final api = AttendanceApiService.active;
    if (api == null) return;

    setState(() => _punching = true);
    try {
      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        throw Exception('Please turn on GPS / Location services to punch.');
      }

      var perm = await Geolocator.checkPermission();
      if (perm == LocationPermission.denied) {
        perm = await Geolocator.requestPermission();
      }
      if (perm == LocationPermission.denied ||
          perm == LocationPermission.deniedForever) {
        throw Exception('Location permission is required for geofenced punch.');
      }

      final pos = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
        ),
      );

      await api.punch(
        type: type,
        latitude: pos.latitude,
        longitude: pos.longitude,
        isMockLocation: pos.isMocked,
      );

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              type == 'IN'
                  ? 'Punched IN successfully (geofence verified)!'
                  : 'Punched OUT successfully (geofence verified)!',
            ),
          ),
        );
      }
      await _loadAll();
    } catch (e) {
      if (mounted) {
        final msg = api.extractError(e, e.toString().replaceFirst('Exception: ', ''));
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: Theme.of(context).colorScheme.error,
            content: Text(msg),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _punching = false);
    }
  }

  Future<void> _pickCustomRange() async {
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2024, 1, 1),
      lastDate: DateTime.now().add(const Duration(days: 30)),
      initialDateRange: DateTimeRange(start: _fromDate, end: _toDate),
    );
    if (picked != null) {
      setState(() {
        _fromDate = picked.start;
        _toDate = picked.end;
      });
      await _loadAll();
    }
  }

  Future<void> _selectThisMonth() async {
    final now = DateTime.now();
    setState(() {
      _fromDate = DateTime(now.year, now.month, 1);
      _toDate = now;
    });
    await _loadAll();
  }

  Future<void> _selectLastMonth() async {
    final now = DateTime.now();
    final first = DateTime(now.year, now.month - 1, 1);
    final last = DateTime(now.year, now.month, 0);
    setState(() {
      _fromDate = first;
      _toDate = last;
    });
    await _loadAll();
  }

  Future<void> _openLeaveDialog() async {
    final api = AttendanceApiService.active;
    if (api == null) return;

    String leaveType = 'Casual';
    DateTime start = DateTime.now().add(const Duration(days: 1));
    DateTime end = start;
    final reasonCtrl = TextEditingController();

    final sent = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => AlertDialog(
          title: const Text('Request Leave'),
          content: SizedBox(
            width: 420,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                DropdownButtonFormField<String>(
                  initialValue: leaveType,
                  decoration: const InputDecoration(labelText: 'Leave Type'),
                  items: const ['Casual', 'Sick', 'Earned', 'Unpaid']
                      .map((t) => DropdownMenuItem(value: t, child: Text(t)))
                      .toList(),
                  onChanged: (v) => setState(() => leaveType = v ?? leaveType),
                ),
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  icon: const Icon(Icons.date_range_outlined, size: 18),
                  label: Text(
                    '${_displayFmt.format(start)}  →  ${_displayFmt.format(end)}',
                  ),
                  onPressed: () async {
                    final range = await showDateRangePicker(
                      context: ctx,
                      firstDate: DateTime.now(),
                      lastDate: DateTime.now().add(const Duration(days: 180)),
                      initialDateRange: DateTimeRange(start: start, end: end),
                    );
                    if (range != null) {
                      setState(() {
                        start = range.start;
                        end = range.end;
                      });
                    }
                  },
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: reasonCtrl,
                  maxLines: 3,
                  decoration: const InputDecoration(
                    labelText: 'Reason',
                    hintText: 'Briefly explain your leave request...',
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Cancel'),
            ),
            FilledButton.icon(
              icon: const Icon(Icons.send_rounded, size: 16),
              label: const Text('Submit Request'),
              onPressed: () async {
                if (reasonCtrl.text.trim().isEmpty) return;
                await api.requestLeave(
                  leaveType: leaveType,
                  startDate: _dateFmt.format(start),
                  endDate: _dateFmt.format(end),
                  reason: reasonCtrl.text.trim(),
                );
                if (ctx.mounted) Navigator.of(ctx).pop(true);
              },
            ),
          ],
        ),
      ),
    );

    reasonCtrl.dispose();
    if (sent == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Leave request sent to HR / Management for approval.'),
        ),
      );
      await _loadAll();
    }
  }

  Future<void> _openPolicyDialog() async {
    final api = AttendanceApiService.active;
    if (api == null || _policy == null) return;

    final p = _policy!;
    final nameCtrl = TextEditingController(
      text: (p['officeName'] ?? 'Head Office').toString(),
    );
    final latCtrl = TextEditingController(
      text: (p['officeLat'] ?? 28.5706).toString(),
    );
    final lngCtrl = TextEditingController(
      text: (p['officeLng'] ?? 77.3260).toString(),
    );
    final radiusCtrl = TextEditingController(
      text: (p['geofenceRadiusMeters'] ?? 150).toString(),
    );
    int inStart = (p['punchInStartMinutes'] as num?)?.toInt() ?? 560;
    int inEnd = (p['punchInEndMinutes'] as num?)?.toInt() ?? 580;
    int outStart = (p['punchOutStartMinutes'] as num?)?.toInt() ?? 1100;
    int outEnd = (p['punchOutEndMinutes'] as num?)?.toInt() ?? 1120;

    String fmtMin(int m) {
      final h = m ~/ 60;
      final min = m % 60;
      final tod = TimeOfDay(hour: h, minute: min);
      return tod.format(context);
    }

    Future<int> pickMin(BuildContext ctx, int initial) async {
      final tod = await showTimePicker(
        context: ctx,
        initialTime: TimeOfDay(hour: initial ~/ 60, minute: initial % 60),
      );
      if (tod == null) return initial;
      return tod.hour * 60 + tod.minute;
    }

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => AlertDialog(
          title: const Text('Attendance Geofence & Time Rules'),
          content: SizedBox(
            width: 440,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TextField(
                    controller: nameCtrl,
                    decoration: const InputDecoration(labelText: 'Office Name'),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: latCtrl,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(
                            labelText: 'Latitude',
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: TextField(
                          controller: lngCtrl,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(
                            labelText: 'Longitude',
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    key: const Key('attendance_policy_use_current_location'),
                    icon: const Icon(Icons.my_location_rounded, size: 18),
                    label: const Text('Use Current Location'),
                    onPressed: () async {
                      try {
                        final enabled =
                            await Geolocator.isLocationServiceEnabled();
                        if (!enabled) {
                          throw Exception('Turn on GPS / Location services.');
                        }
                        var perm = await Geolocator.checkPermission();
                        if (perm == LocationPermission.denied) {
                          perm = await Geolocator.requestPermission();
                        }
                        if (perm == LocationPermission.denied ||
                            perm == LocationPermission.deniedForever) {
                          throw Exception('Location permission denied.');
                        }
                        final pos = await Geolocator.getCurrentPosition(
                          locationSettings: const LocationSettings(
                            accuracy: LocationAccuracy.high,
                          ),
                        );
                        setState(() {
                          latCtrl.text = pos.latitude.toStringAsFixed(6);
                          lngCtrl.text = pos.longitude.toStringAsFixed(6);
                        });
                        if (ctx.mounted) {
                          ScaffoldMessenger.of(ctx).showSnackBar(
                            const SnackBar(
                              content: Text(
                                'Captured current office coordinates!',
                              ),
                            ),
                          );
                        }
                      } catch (e) {
                        if (ctx.mounted) {
                          ScaffoldMessenger.of(ctx).showSnackBar(
                            SnackBar(
                              backgroundColor: Theme.of(ctx).colorScheme.error,
                              content: Text(
                                e.toString().replaceFirst('Exception: ', ''),
                              ),
                            ),
                          );
                        }
                      }
                    },
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: radiusCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Geofence Radius (meters)',
                    ),
                  ),
                  const SizedBox(height: 14),
                  const Text(
                    'Punch-In Window (default 9:20–9:40 AM)',
                    style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12),
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () async {
                            final v = await pickMin(ctx, inStart);
                            setState(() => inStart = v);
                          },
                          child: Text('From: ${fmtMin(inStart)}'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () async {
                            final v = await pickMin(ctx, inEnd);
                            setState(() => inEnd = v);
                          },
                          child: Text('To: ${fmtMin(inEnd)}'),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'Punch-Out Window (default 6:20–6:40 PM)',
                    style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12),
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () async {
                            final v = await pickMin(ctx, outStart);
                            setState(() => outStart = v);
                          },
                          child: Text('From: ${fmtMin(outStart)}'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () async {
                            final v = await pickMin(ctx, outEnd);
                            setState(() => outEnd = v);
                          },
                          child: Text('To: ${fmtMin(outEnd)}'),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () async {
                await api.updatePolicy({
                  'officeName': nameCtrl.text.trim(),
                  'officeLat': double.tryParse(latCtrl.text.trim()) ?? 28.5706,
                  'officeLng': double.tryParse(lngCtrl.text.trim()) ?? 77.3260,
                  'geofenceRadiusMeters':
                      double.tryParse(radiusCtrl.text.trim()) ?? 150,
                  'punchInStartMinutes': inStart,
                  'punchInEndMinutes': inEnd,
                  'punchOutStartMinutes': outStart,
                  'punchOutEndMinutes': outEnd,
                });
                if (ctx.mounted) Navigator.of(ctx).pop(true);
              },
              child: const Text('Save Policy'),
            ),
          ],
        ),
      ),
    );

    nameCtrl.dispose();
    latCtrl.dispose();
    lngCtrl.dispose();
    radiusCtrl.dispose();
    if (saved == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Attendance policy updated!')),
      );
      await _loadAll();
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final hasPunchedIn = _todayLog?['punchInAt'] != null;
    final hasPunchedOut = _todayLog?['punchOutAt'] != null;
    final inWindow = _policy?['punchInWindowLabel'] ?? '9:20 AM – 9:40 AM';
    final outWindow = _policy?['punchOutWindowLabel'] ?? '6:20 PM – 6:40 PM';
    final radius = (_policy?['geofenceRadiusMeters'] as num?)?.toInt() ?? 150;
    final officeName = (_policy?['officeName'] ?? 'Head Office').toString();

    return Scaffold(
      body: RefreshIndicator(
        onRefresh: _loadAll,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'My Attendance & Leave',
                        style: theme.textTheme.headlineSmall?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      Text(
                        '$officeName • Radius ${radius}m',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                if (widget.user.isAdmin)
                  OutlinedButton.icon(
                    onPressed: _openPolicyDialog,
                    icon: const Icon(Icons.tune_rounded, size: 18),
                    label: const Text('Settings'),
                  ),
              ],
            ),
            const SizedBox(height: 14),

            if (_error != null) ...[
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: colorScheme.errorContainer,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  _error!,
                  style: TextStyle(color: colorScheme.onErrorContainer),
                ),
              ),
              const SizedBox(height: 12),
            ],

            // Punch card (hidden for SUPER_ADMIN per requirement)
            if (!widget.user.isSuperAdmin)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        spacing: 12,
                        runSpacing: 6,
                        children: [
                          _WindowPill(
                            label: 'Punch-In: $inWindow',
                            color: colorScheme.primary,
                          ),
                          _WindowPill(
                            label: 'Punch-Out: $outWindow',
                            color: colorScheme.onSurfaceVariant,
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      Wrap(
                        spacing: 10,
                        runSpacing: 10,
                        children: [
                          FilledButton.icon(
                            onPressed: _punching || hasPunchedIn
                                ? null
                                : () => _doPunch('IN'),
                            icon: const Icon(Icons.login_rounded, size: 18),
                            label: Text(
                              hasPunchedIn ? 'Punched In ✓' : 'Punch In',
                            ),
                          ),
                          OutlinedButton.icon(
                            onPressed:
                                _punching || !hasPunchedIn || hasPunchedOut
                                ? null
                                : () => _doPunch('OUT'),
                            icon: const Icon(Icons.logout_rounded, size: 18),
                            label: Text(
                              hasPunchedOut ? 'Punched Out ✓' : 'Punch Out',
                            ),
                          ),
                          OutlinedButton.icon(
                            onPressed: _openLeaveDialog,
                            icon: const Icon(
                              Icons.event_busy_outlined,
                              size: 18,
                            ),
                            label: const Text('Request Leave'),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            const SizedBox(height: 14),

            // Date filter bar (1-Month + Custom Range)
            Wrap(
              spacing: 8,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                ActionChip(
                  label: const Text('This Month'),
                  onPressed: _selectThisMonth,
                ),
                ActionChip(
                  label: const Text('Last Month'),
                  onPressed: _selectLastMonth,
                ),
                OutlinedButton.icon(
                  onPressed: _pickCustomRange,
                  icon: const Icon(Icons.date_range_outlined, size: 16),
                  label: Text(
                    '${_displayFmt.format(_fromDate)} → ${_displayFmt.format(_toDate)}',
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),

            // KPI Summary Strip
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                _StatCard(
                  label: 'Present',
                  value: '${_summary['presentDays'] ?? 0}',
                  color: const Color(0xFF15803D),
                ),
                _StatCard(
                  label: 'Absent',
                  value: '${_summary['absentDays'] ?? 0}',
                  color: colorScheme.error,
                ),
                _StatCard(
                  label: 'On Leave',
                  value: '${_summary['leaveDays'] ?? 0}',
                  color: const Color(0xFF0284C7),
                ),
                _StatCard(
                  label: 'Half-Day',
                  value: '${_summary['halfDays'] ?? 0}',
                  color: const Color(0xFFD97706),
                ),
              ],
            ),
            const SizedBox(height: 16),

            if (_loading)
              const CrmSkeletonLoader(
                variant: CrmSkeletonVariant.list,
                itemCount: 4,
                message: 'Loading attendance records...',
              )
            else ...[
              // Pending leave approvals for HR/Admin
              if (widget.user.isAdmin && _pendingLeaves.isNotEmpty) ...[
                Text(
                  'Pending Leave Approvals (${_pendingLeaves.length})',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 8),
                for (final lv in _pendingLeaves)
                  Card(
                    margin: const EdgeInsets.only(bottom: 8),
                    child: ListTile(
                      title: Text(
                        '${(lv['user'] as Map?)?['fullName'] ?? 'Employee'} • ${lv['leaveType']}',
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      subtitle: Text(
                        '${lv['startDate']} → ${lv['endDate']}\n${lv['reason']}',
                      ),
                      isThreeLine: true,
                      trailing: Wrap(
                        spacing: 6,
                        children: [
                          IconButton(
                            tooltip: 'Approve',
                            icon: const Icon(
                              Icons.check_circle,
                              color: Color(0xFF15803D),
                            ),
                            onPressed: () async {
                              await AttendanceApiService.active?.decideLeave(
                                id: lv['id'].toString(),
                                decision: 'APPROVED',
                              );
                              await _loadAll();
                            },
                          ),
                          IconButton(
                            tooltip: 'Reject',
                            icon: Icon(Icons.cancel, color: colorScheme.error),
                            onPressed: () async {
                              await AttendanceApiService.active?.decideLeave(
                                id: lv['id'].toString(),
                                decision: 'REJECTED',
                              );
                              await _loadAll();
                            },
                          ),
                        ],
                      ),
                    ),
                  ),
                const SizedBox(height: 16),
              ],

              Text(
                'Attendance History (${_records.length})',
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 8),
              if (_records.isEmpty)
                Card(
                  child: CrmEmptyState(
                    icon: Icons.event_available_outlined,
                    title: 'No attendance records',
                    subtitle:
                        'No punches were logged between ${_displayFmt.format(_fromDate)} and ${_displayFmt.format(_toDate)}.',
                  ),
                )
              else
                for (final r in _records)
                  Card(
                    margin: const EdgeInsets.only(bottom: 8),
                    child: ListTile(
                      leading: Icon(
                        Icons.verified_outlined,
                        color: colorScheme.primary,
                      ),
                      title: Text(
                        '${r['date']} • ${r['status']}',
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      subtitle: Text(
                        'In: ${_fmtTime(r['punchInAt'])}  |  Out: ${_fmtTime(r['punchOutAt'])}  •  ${r['distanceMeters'] ?? '-'}m',
                      ),
                    ),
                  ),
              const SizedBox(height: 16),

              Text(
                'My Leave Requests (${_myLeaves.length})',
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 8),
              if (_myLeaves.isEmpty)
                Card(
                  child: CrmEmptyState(
                    icon: Icons.beach_access_outlined,
                    title: 'No leave requests yet',
                    subtitle:
                        'Need time off? Submit a leave request for HR approval.',
                    primaryActionLabel: widget.user.isSuperAdmin
                        ? null
                        : 'Request Leave',
                    primaryActionIcon: Icons.event_busy_outlined,
                    onPrimaryAction:
                        widget.user.isSuperAdmin ? null : _openLeaveDialog,
                  ),
                )
              else
                for (final lv in _myLeaves)
                  Card(
                    margin: const EdgeInsets.only(bottom: 8),
                    child: ListTile(
                      title: Text(
                        '${lv['leaveType']} • ${lv['startDate']} → ${lv['endDate']}',
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                      subtitle: Text('${lv['reason']}'),
                      trailing: _WindowPill(
                        label: '${lv['status']}',
                        color: lv['status'] == 'APPROVED'
                            ? const Color(0xFF15803D)
                            : lv['status'] == 'REJECTED'
                            ? colorScheme.error
                            : const Color(0xFFD97706),
                      ),
                    ),
                  ),
            ],
          ],
        ),
      ),
    );
  }

  String _fmtTime(Object? raw) {
    if (raw == null) return '--:--';
    final dt = DateTime.tryParse(raw.toString())?.toLocal();
    if (dt == null) return '--:--';
    return DateFormat('hh:mm a').format(dt);
  }
}

class _StatCard extends StatelessWidget {
  final String label;
  final String value;
  final Color color;

  const _StatCard({
    required this.label,
    required this.value,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 118,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: color,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            value,
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w800,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}

class _WindowPill extends StatelessWidget {
  final String label;
  final Color color;

  const _WindowPill({required this.label, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 11.5,
          fontWeight: FontWeight.w700,
          color: color,
        ),
      ),
    );
  }
}
