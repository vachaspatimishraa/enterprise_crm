import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

/// Interactive Geofencing Attendance Punch-In / Punch-Out card.
///
/// Displays assigned branch geofence status, anti-spoofing verification badge,
/// and supports both inside-fence office punches and Field Sales client-visit
/// check-ins (routed for manager approval).
class GeofencePunchCard extends StatefulWidget {
  final String branchName;
  final double radiusMeters;
  final VoidCallback? onOpenOverrideDialog;

  const GeofencePunchCard({
    super.key,
    this.branchName = 'HQ Office — Sector 18',
    this.radiusMeters = 150,
    this.onOpenOverrideDialog,
  });

  @override
  State<GeofencePunchCard> createState() => _GeofencePunchCardState();
}

class _GeofencePunchCardState extends State<GeofencePunchCard> {
  bool _clockedIn = false;
  bool _insideGeofence = true;
  DateTime? _lastActionTime;
  final String _mockCoords = '28.5706° N, 77.3260° E';

  void _handlePunch() {
    setState(() {
      _clockedIn = !_clockedIn;
      _lastActionTime = DateTime.now();
    });

    final timeStr = DateFormat('hh:mm a').format(_lastActionTime!);
    final action = _clockedIn ? 'Punched In' : 'Punched Out';
    final note = _insideGeofence
        ? 'Verified inside ${widget.branchName} geofence'
        : 'Client-visit punch flagged for manager approval';

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('$action at $timeStr • $note')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final statusColor =
        _insideGeofence ? const Color(0xFF15803D) : const Color(0xFFD97706);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: statusColor.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(
                    _insideGeofence
                        ? Icons.location_on_rounded
                        : Icons.wrong_location_outlined,
                    color: statusColor,
                    size: 20,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Geofenced Attendance',
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      Text(
                        '${widget.branchName} • Radius ${widget.radiusMeters.toInt()}m',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    color: statusColor.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    _insideGeofence ? 'Inside Fence' : 'Client Visit',
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: statusColor,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 10,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                _InfoTag(
                  icon: Icons.gps_fixed_rounded,
                  label: _mockCoords,
                ),
                const _InfoTag(
                  icon: Icons.verified_user_outlined,
                  label: 'Anti-Spoof: Clear',
                ),
                _InfoTag(
                  icon: Icons.schedule_rounded,
                  label: _lastActionTime != null
                      ? 'Last: ${DateFormat('hh:mm a').format(_lastActionTime!)}'
                      : 'Not punched yet',
                ),
              ],
            ),
            const SizedBox(height: 14),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                FilledButton.icon(
                  key: const Key('geofence_punch_button'),
                  onPressed: _handlePunch,
                  icon: Icon(
                    _clockedIn ? Icons.logout_rounded : Icons.login_rounded,
                    size: 18,
                  ),
                  label: Text(
                    _clockedIn
                        ? 'Punch Out'
                        : (_insideGeofence
                            ? 'Punch In (Verified)'
                            : 'Punch In (Client Visit)'),
                  ),
                ),
                OutlinedButton.icon(
                  onPressed: () =>
                      setState(() => _insideGeofence = !_insideGeofence),
                  icon: const Icon(Icons.swap_horiz_rounded, size: 18),
                  label: Text(
                    _insideGeofence
                        ? 'Simulate Outside Fence'
                        : 'Simulate Inside Fence',
                  ),
                ),
                if (widget.onOpenOverrideDialog != null)
                  OutlinedButton.icon(
                    key: const Key('attendance_override_open_button'),
                    onPressed: widget.onOpenOverrideDialog,
                    icon: const Icon(Icons.edit_calendar_outlined, size: 18),
                    label: const Text('HR Override Punch'),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _InfoTag extends StatelessWidget {
  final IconData icon;
  final String label;

  const _InfoTag({required this.icon, required this.label});

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme.onSurfaceVariant;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 14, color: color),
        const SizedBox(width: 4),
        Text(
          label,
          style: TextStyle(fontSize: 12, color: color, fontWeight: FontWeight.w500),
        ),
      ],
    );
  }
}
