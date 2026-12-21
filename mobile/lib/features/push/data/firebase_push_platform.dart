import 'dart:async';
import 'dart:io';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import '../../../core/config/app_config.dart';
import '../domain/push_models.dart';

@pragma('vm:entry-point')
Future<void> cirviaPushBackground(RemoteMessage message) async {
  // Notification payload is displayed by Android. No private-content read, local duplicate or HTTP here.
}

class FirebasePushPlatform implements PushPlatform {
  static const enabled =
      bool.fromEnvironment('FCM_ENABLED', defaultValue: true);
  final _foreground = StreamController<PushEnvelope>.broadcast(),
      _taps = StreamController<PushEnvelope>.broadcast();
  final _tokens = StreamController<String>.broadcast();
  bool _ready = false, _started = false;
  @override
  Stream<PushEnvelope> get foreground => _foreground.stream;
  @override
  Stream<PushEnvelope> get taps => _taps.stream;
  @override
  Stream<String> get tokenChanges => _tokens.stream;
  void emit(RemoteMessage m, StreamController<PushEnvelope> controller) {
    final envelope = PushEnvelope.parse(m.data);
    if (envelope != null) controller.add(envelope);
  }

  @override
  Future<bool> initialize() async {
    if (_started) return _ready;
    _started = true;
    if (!enabled || !Platform.isAndroid || AppConfig.isMockMode) return false;
    try {
      await Firebase.initializeApp();
      FirebaseMessaging.onBackgroundMessage(cirviaPushBackground);
      FirebaseMessaging.onMessage.listen((m) => emit(m, _foreground));
      FirebaseMessaging.onMessageOpenedApp.listen((m) => emit(m, _taps));
      FirebaseMessaging.instance.onTokenRefresh
          .listen(_tokens.add, onError: (Object _) {});
      _ready = true;
      final initial = await FirebaseMessaging.instance.getInitialMessage();
      if (initial != null) emit(initial, _taps);
      return true;
    } catch (_) {
      _ready = false;
      return false;
    }
  }

  @override
  Future<PushPermission> permission({bool request = false}) async {
    if (!_ready) return PushPermission.unavailable;
    final setting = request
        ? await FirebaseMessaging.instance
            .requestPermission(alert: true, badge: true, sound: true)
        : await FirebaseMessaging.instance.getNotificationSettings();
    return setting.authorizationStatus == AuthorizationStatus.authorized ||
            setting.authorizationStatus == AuthorizationStatus.provisional
        ? PushPermission.granted
        : PushPermission.denied;
  }

  @override
  Future<String?> token() async {
    if (!_ready) return null;
    await FirebaseMessaging.instance.setAutoInitEnabled(true);
    return FirebaseMessaging.instance.getToken();
  }

  @override
  Future<void> deleteToken() async {
    if (_ready) {
      await FirebaseMessaging.instance.setAutoInitEnabled(false);
      await FirebaseMessaging.instance.deleteToken();
    }
  }
}
