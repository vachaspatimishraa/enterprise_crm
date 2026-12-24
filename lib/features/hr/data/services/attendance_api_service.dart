import 'package:dio/dio.dart';

/// Live REST API bridge for Geofenced Time-Window Attendance & Leave Requests.
class AttendanceApiService {
  static AttendanceApiService? active;

  final Dio dio;

  AttendanceApiService({required this.dio});

  String extractError(Object e, String fallback) {
    if (e is DioException) {
      final data = e.response?.data;
      if (data is Map && data['message'] != null) {
        final m = data['message'];
        if (m is List && m.isNotEmpty) return m.first.toString();
        return m.toString();
      }
      if (e.message != null && e.message!.isNotEmpty) return e.message!;
    }
    return fallback;
  }

  Future<Map<String, dynamic>> getPolicy() async {
    final res = await dio.get<Map<String, dynamic>>('/attendance/policy');
    return res.data ?? const {};
  }

  Future<Map<String, dynamic>> updatePolicy(Map<String, dynamic> payload) async {
    final res = await dio.patch<Map<String, dynamic>>(
      '/attendance/policy',
      data: payload,
    );
    return res.data ?? const {};
  }

  Future<Map<String, dynamic>> punch({
    required String type, // 'IN' | 'OUT'
    required double latitude,
    required double longitude,
    required bool isMockLocation,
  }) async {
    final res = await dio.post<Map<String, dynamic>>(
      '/attendance/punch',
      data: {
        'type': type,
        'latitude': latitude,
        'longitude': longitude,
        'isMockLocation': isMockLocation,
      },
    );
    return res.data ?? const {};
  }

  Future<Map<String, dynamic>> getMyAttendance({
    required String from,
    required String to,
  }) async {
    final res = await dio.get<Map<String, dynamic>>(
      '/attendance/me',
      queryParameters: {'from': from, 'to': to},
    );
    return res.data ?? const {};
  }

  Future<Map<String, dynamic>> requestLeave({
    required String leaveType,
    required String startDate,
    required String endDate,
    required String reason,
  }) async {
    final res = await dio.post<Map<String, dynamic>>(
      '/attendance/leaves',
      data: {
        'leaveType': leaveType,
        'startDate': startDate,
        'endDate': endDate,
        'reason': reason,
      },
    );
    return res.data ?? const {};
  }

  Future<List<Map<String, dynamic>>> getMyLeaves() async {
    final res = await dio.get<List<dynamic>>('/attendance/leaves/me');
    return (res.data ?? const [])
        .whereType<Map<String, dynamic>>()
        .toList(growable: false);
  }

  Future<List<Map<String, dynamic>>> getPendingLeaves() async {
    final res = await dio.get<List<dynamic>>('/attendance/leaves/pending');
    return (res.data ?? const [])
        .whereType<Map<String, dynamic>>()
        .toList(growable: false);
  }

  Future<void> decideLeave({
    required String id,
    required String decision, // 'APPROVED' | 'REJECTED'
    String? reviewNote,
  }) async {
    await dio.patch<void>(
      '/attendance/leaves/$id/decision',
      data: {'decision': decision, 'reviewNote': ?reviewNote},
    );
  }
}
