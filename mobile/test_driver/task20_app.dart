// Explicit performance-test entrypoint. Normal lib/main.dart never imports it.
import 'dart:async';
import 'dart:convert';
import 'dart:developer' as developer;
import 'dart:io';
import 'dart:ui' show FramePhase;
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_driver/driver_extension.dart';
import 'package:http/http.dart' as http;
import 'package:cirvia_mobile/app/app.dart';
import 'package:cirvia_mobile/app/di/service_locator.dart';
import 'package:cirvia_mobile/core/config/app_config.dart';
import 'package:cirvia_mobile/core/network/api_client.dart';
import 'package:cirvia_mobile/core/session/secure_session_storage.dart';
import 'package:cirvia_mobile/core/session/session_manager.dart';

final _navigator = GlobalKey<NavigatorState>();
final _record = _Recorder();
final _actors = <int, String>{};
bool _configured = false;

void main() {
  final uri = Uri.parse(AppConfig.apiBaseUrl);
  if (!const bool.fromEnvironment('CIRVIA_TASK20_BENCHMARK') ||
      uri.port != 18080 ||
      !['10.0.2.2', '127.0.0.1', 'localhost'].contains(uri.host)) {
    throw StateError(
        'The explicit isolated Task 20 benchmark configuration is required.');
  }
  // Keep raw HTTP headers/bodies out of VM timelines. The wrapper exports only
  // request timing, sanitized paths and response status, with real IO underneath.
  HttpClient.enableTimelineLogging = false;
  enableFlutterDriverExtension(handler: _command, silenceErrors: true);
  WidgetsFlutterBinding.ensureInitialized();
  GestureBinding.instance.pointerRouter.addGlobalRoute((event) {
    if (event is PointerDownEvent) {
      _record.pointer();
    }
  });
  SchedulerBinding.instance.addTimingsCallback(_record.frames);
  ServiceLocator().initialize(
    client: ApiClient(client: _TimingClient(http.Client())),
    sessions:
        SessionManager(storage: _TimedStorage(FlutterSecureSessionStorage())),
  );
  ServiceLocator().authController.addListener(() {
    if (ServiceLocator().authController.isLoading) _record.feedback();
  });
  runApp(CirviaApp(navigatorKey: _navigator));
}

Future<String> _command(String? message) async {
  final command = jsonDecode(message ?? '{}') as Map<String, dynamic>;
  switch (command['op']) {
    case 'configure':
      final actors = command['actors'] as Map<String, dynamic>;
      _actors
        ..clear()
        ..addAll(actors.map((key, value) => MapEntry(value as int, key)));
      _configured = true;
      return '{"ready":true}';
    case 'begin':
      if (!_configured) {
        throw StateError('Configure the benchmark fixture first.');
      }
      _record.begin(command['name'] as String,
          delayLogoutMs: command['delayLogoutMs'] as int? ?? 0,
          offlineLogout: command['offlineLogout'] as bool? ?? false);
      return '{"started":true}';
    case 'end':
      return jsonEncode(_record.end());
    case 'state':
      final di = ServiceLocator();
      return jsonEncode({
        'actor': _actors[di.authController.currentUser?.id] ?? 'anonymous',
        'authenticated': di.authController.isAuthenticated,
        'authLoading': di.authController.isLoading,
        'loggingOut': di.authController.isLoggingOut,
        'restoring': di.authController.isRestoring,
        'feedCount': di.postController.posts.length,
        'feedLoading': di.postController.isLoading,
        'profileCount': di.profileController.loadedPostCount,
        'profileLoading': di.profileController.isLoading,
        'savedCount': di.savedPostsController.items.length,
        'savedLoading': di.savedPostsController.loading,
        'notificationCount': di.notificationController.items.length,
        'notificationLoading': di.notificationController.loading,
        'friendsCount': di.friendsController.friends.length,
        'friendsLoading': di.friendsController.loading,
        'pendingApi': _record.pendingApi,
      });
    case 'navigate':
      final route = command['route'] as String;
      if (!const [
        '/feed',
        '/profile',
        '/friends',
        '/notifications',
        '/friend-requests',
        '/settings'
      ].contains(route)) {
        throw StateError('Unsupported benchmark route.');
      }
      // This uses CirviaApp's actual route factory and authentication guard.
      unawaited(_navigator.currentState!.pushNamed(route));
      return '{"requested":true}';
    case 'back':
      if (_navigator.currentState!.canPop()) _navigator.currentState!.pop();
      return '{"requested":true}';
    default:
      throw StateError('Unsupported benchmark operation.');
  }
}

class _Recorder {
  int generation = 0, pendingApi = 0, deleteCount = 0, delayLogoutMs = 0;
  bool offlineLogout = false, active = false, pointerSeen = false;
  String name = '';
  Stopwatch clock = Stopwatch();
  int frameWindowStartUs = 0;
  final api = <Map<String, Object>>[];
  final buildUs = <int>[], rasterUs = <int>[];
  int? feedbackStateUs, feedbackFrameUs, secureClearUs;

  void begin(String value,
      {required int delayLogoutMs, required bool offlineLogout}) {
    generation++;
    name = value;
    active = true;
    pointerSeen = false;
    this.delayLogoutMs = delayLogoutMs;
    this.offlineLogout = offlineLogout;
    deleteCount = 0;
    api.clear();
    buildUs.clear();
    rasterUs.clear();
    feedbackStateUs = feedbackFrameUs = secureClearUs = null;
    clock = Stopwatch()..start();
    frameWindowStartUs = developer.Timeline.now;
  }

  void pointer() {
    if (!active || pointerSeen) return;
    pointerSeen = true;
    clock
      ..reset()
      ..start();
  }

  void feedback() {
    if (!active || feedbackStateUs != null) return;
    feedbackStateUs = clock.elapsedMicroseconds;
    final stamp = generation;
    SchedulerBinding.instance.addPostFrameCallback((_) {
      if (active && stamp == generation) {
        feedbackFrameUs ??= clock.elapsedMicroseconds;
      }
    });
  }

  void deleted(int stamp) {
    if (!active || stamp != generation) return;
    if (++deleteCount == 3) secureClearUs = clock.elapsedMicroseconds;
  }

  void frames(List<FrameTiming> timings) {
    if (!active) return;
    for (final timing in timings) {
      if (timing.timestampInMicroseconds(FramePhase.vsyncStart) <
          frameWindowStartUs) {
        continue;
      }
      if (buildUs.length >= 2000) break;
      buildUs.add(timing.buildDuration.inMicroseconds);
      rasterUs.add(timing.rasterDuration.inMicroseconds);
    }
  }

  Map<String, Object?> end() {
    active = false;
    clock.stop();
    return {
      'name': name,
      'buildMode':
          kProfileMode ? 'profile' : (kReleaseMode ? 'release' : 'debug'),
      'elapsedUs': clock.elapsedMicroseconds,
      'feedbackStateUs': feedbackStateUs,
      'feedbackPostFrameUs': feedbackFrameUs,
      'secureClearUs': secureClearUs,
      'api': List.of(api),
      'buildUs': List.of(buildUs),
      'rasterUs': List.of(rasterUs),
      'faultDelayLogoutMs': delayLogoutMs,
      'faultOfflineLogout': offlineLogout,
    };
  }
}

class _TimingClient extends http.BaseClient {
  final http.Client inner;
  _TimingClient(this.inner);
  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    final stamp = _record.generation;
    final started = Stopwatch()..start();
    final path = request.url.path
        .split('/')
        .map((part) => int.tryParse(part) != null
            ? ':id'
            : (part.contains('@') ? ':redacted' : part))
        .join('/');
    final task = developer.TimelineTask()
      ..start('cirvia.http', arguments: {
        'method': request.method,
        'path': path,
      });
    _record.pendingApi++;
    var finished = false;
    void finish(int status) {
      if (finished) return;
      finished = true;
      _record.pendingApi--;
      task.finish(arguments: {'status': status});
      if (_record.active && stamp == _record.generation) {
        _record.api.add({
          'method': request.method,
          'path': path,
          'status': status,
          'elapsedUs': started.elapsedMicroseconds,
        });
      }
    }

    try {
      if (path.endsWith('/auth/logout')) {
        if (_record.offlineLogout) {
          throw const SocketException('Explicit Task 20 offline fault');
        }
        if (_record.delayLogoutMs > 0) {
          await Future<void>.delayed(
              Duration(milliseconds: _record.delayLogoutMs));
        }
      }
      final response = await inner.send(request);
      Stream<List<int>> body() async* {
        try {
          yield* response.stream;
        } finally {
          finish(response.statusCode);
        }
      }

      return http.StreamedResponse(body(), response.statusCode,
          headers: response.headers,
          contentLength: response.contentLength,
          isRedirect: response.isRedirect,
          persistentConnection: response.persistentConnection,
          reasonPhrase: response.reasonPhrase,
          request: response.request);
    } catch (_) {
      finish(0);
      rethrow;
    }
  }

  @override
  void close() => inner.close();
}

class _TimedStorage implements SecureSessionStorage {
  final SecureSessionStorage inner;
  _TimedStorage(this.inner);
  @override
  Future<void> write({required String key, required String value}) =>
      inner.write(key: key, value: value);
  @override
  Future<String?> read({required String key}) => inner.read(key: key);
  @override
  Future<void> delete({required String key}) async {
    final stamp = _record.generation;
    await inner.delete(key: key);
    _record.deleted(stamp);
  }

  @override
  Future<void> deleteAll() => inner.deleteAll();
}
