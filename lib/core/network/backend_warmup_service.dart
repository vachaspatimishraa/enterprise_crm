import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

import '../logging/crm_logger.dart';

enum BackendWarmupState { idle, warming, ready, unreachable }

/// Fires a non-blocking `GET /health` ping on app startup so cold-sleeping
/// backends (e.g., Render free tier ~57s wake time + Neon DB wake) start
/// booting while the user is typing their login credentials.
class BackendWarmupService {
  BackendWarmupService._();

  static final BackendWarmupService instance = BackendWarmupService._();

  final ValueNotifier<BackendWarmupState> status = ValueNotifier(
    BackendWarmupState.idle,
  );

  bool _inFlight = false;

  Uri _buildHealthUri(Uri baseUri) {
    final normalizedPath = baseUri.path.replaceAll(RegExp(r'/+$'), '');
    final healthPath = normalizedPath.endsWith('/api/v1')
        ? '$normalizedPath/health'
        : normalizedPath.isEmpty
            ? '/api/v1/health'
            : '$normalizedPath/health';
    return baseUri.replace(path: healthPath, query: '', fragment: '');
  }

  /// Triggers an asynchronous health ping without blocking app startup or UI.
  void warmUp(Uri baseUri, {Dio? client}) {
    if (_inFlight || status.value == BackendWarmupState.ready) return;

    final healthUri = _buildHealthUri(baseUri);
    _inFlight = true;
    status.value = BackendWarmupState.warming;

    CrmLogger.info('Warmup', 'Pinging backend health endpoint: $healthUri');

    final dio = client ??
        Dio(
          BaseOptions(
            connectTimeout: const Duration(seconds: 75),
            receiveTimeout: const Duration(seconds: 75),
            headers: const {'Accept': 'application/json'},
          ),
        );

    unawaited(_ping(dio, healthUri));
  }

  Future<void> _ping(Dio dio, Uri healthUri) async {
    try {
      final response = await dio.getUri<Object?>(healthUri);
      final ok = response.statusCode != null &&
          response.statusCode! >= 200 &&
          response.statusCode! < 300;
      if (ok) {
        status.value = BackendWarmupState.ready;
        CrmLogger.info('Warmup', 'Backend is awake and healthy.');
      } else {
        status.value = BackendWarmupState.unreachable;
        CrmLogger.info(
          'Warmup',
          'Backend health returned HTTP ${response.statusCode}.',
        );
      }
    } catch (e) {
      status.value = BackendWarmupState.unreachable;
      CrmLogger.info('Warmup', 'Backend warm-up ping failed: $e');
    } finally {
      _inFlight = false;
    }
  }

  @visibleForTesting
  void reset() {
    _inFlight = false;
    status.value = BackendWarmupState.idle;
  }
}
