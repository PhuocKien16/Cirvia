import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import '../../../core/config/app_config.dart';
import '../domain/repositories/chat_realtime.dart';
import 'chat_codec.dart';

typedef ChatSocketConnector = Future<WebSocket> Function(
    Uri uri, List<String> protocols);

/// Raw T28 JSON. JWT exists only in the first AUTH frame, never in URI/logs.
class ChatRealtimeClient implements ChatRealtime {
  final Future<String?> Function() tokenProvider;
  final Future<void> Function() verifySession;
  final ChatSocketConnector connector;
  final Uri endpoint;
  ChatRealtimeClient(
      {required this.tokenProvider,
      required this.verifySession,
      ChatSocketConnector? connector,
      Uri? endpoint})
      : connector = connector ??
            ((uri, protocols) =>
                WebSocket.connect(uri.toString(), protocols: protocols)),
        endpoint = endpoint ?? socketUri(Uri.parse(AppConfig.apiBaseUrl));
  static Uri socketUri(Uri api) => Uri(
      scheme: api.scheme == 'https' ? 'wss' : 'ws',
      host: api.host,
      port: api.hasPort ? api.port : null,
      path: '/ws/chat');
  final _events = StreamController<ChatLiveEvent>.broadcast();
  @override
  Stream<ChatLiveEvent> get events => _events.stream;
  final Set<int> _wanted = {};
  final Set<String> _seen = {};
  WebSocket? _socket;
  Timer? _retry, _ping, _authDeadline;
  int? _userId;
  int _generation = 0, _attempt = 0;
  bool _active = true, _authenticated = false, _authRejected = false;
  bool _transientAuthFailure = false;
  DateTime _lastFrame = DateTime.now();
  void _emit(ChatLiveEvent event) {
    if (!_events.isClosed) _events.add(event);
  }

  @override
  void start(int userId) {
    stop();
    _userId = userId;
    _attempt = 0;
    _authRejected = false;
    if (_active) _connect();
  }

  @override
  void stop() {
    _generation++;
    _userId = null;
    _authenticated = false;
    _retry?.cancel();
    _ping?.cancel();
    _authDeadline?.cancel();
    final socket = _socket;
    _socket = null;
    socket?.close();
    _seen.clear();
    _wanted.clear();
  }

  @override
  void setActive(bool active) {
    if (_active == active) return;
    _active = active;
    if (!active) {
      _generation++;
      _retry?.cancel();
      _ping?.cancel();
      _authDeadline?.cancel();
      _authenticated = false;
      _socket?.close();
      _socket = null;
    } else if (_userId != null && !_authRejected) {
      _attempt = 0;
      _connect();
    }
  }

  Future<void> _connect() async {
    if (!_active || _userId == null || _authRejected) return;
    final generation = ++_generation, userId = _userId;
    try {
      final token = await tokenProvider();
      if (generation != _generation || !_active || userId != _userId) return;
      if (token == null || token.isEmpty) {
        _authRejected = true;
        return;
      }
      final connection = connector(endpoint, ['cirvia.chat.v1']);
      unawaited(connection.then((socket) {
        if (generation != _generation || !_active) unawaited(socket.close());
      }).catchError((Object _) {}));
      final socket = await connection.timeout(const Duration(seconds: 8));
      if (generation != _generation || !_active) {
        await socket.close();
        return;
      }
      if (socket.protocol != 'cirvia.chat.v1') {
        await socket.close();
        throw const FormatException('Protocol mismatch');
      }
      _socket = socket;
      _authenticated = false;
      _transientAuthFailure = false;
      _lastFrame = DateTime.now();
      socket.listen((frame) {
        if (generation == _generation) _receive(frame, userId!);
      }, onError: (Object _) {
        if (generation == _generation) _lost();
      }, onDone: () {
        if (generation == _generation) {
          if (socket.closeCode == 4401 &&
              !_authRejected &&
              !_transientAuthFailure) {
            _rejectAuth();
          } else {
            _lost();
          }
        }
      });
      socket.add(jsonEncode({
        'type': 'AUTH',
        'authorization': 'Bearer $token',
        'requestId': 'auth-$generation'
      }));
      _authDeadline = Timer(const Duration(seconds: 5), () {
        if (generation == _generation && !_authenticated) _lost();
      });
    } catch (_) {
      if (generation == _generation) _lost();
    }
  }

  void _receive(dynamic raw, int userId) {
    _lastFrame = DateTime.now();
    try {
      if (raw is! String || raw.length > 65536) {
        _lost();
        return;
      }
      final j = chatJson(jsonDecode(raw)), type = j['type'];
      if (type == 'ERROR') {
        final code = j['code'] as String? ?? '';
        if (code == 'AUTH_UNAVAILABLE') _transientAuthFailure = true;
        if (code.startsWith('AUTH_') && code != 'AUTH_UNAVAILABLE') {
          _rejectAuth();
          return;
        }
        if (code == 'CONVERSATION_UNAVAILABLE') {
          _emit(ChatLiveEvent(ChatLiveKind.resync,
              conversationId: j['conversationId'] as int?));
        } else {
          _emit(const ChatLiveEvent(ChatLiveKind.resync));
        }
        return;
      }
      if (type == 'AUTHENTICATED') {
        if (_authenticated ||
            j['userId'] != userId ||
            j['protocol'] != 'cirvia.chat.v1') {
          _rejectAuth();
          return;
        }
        _authenticated = true;
        _attempt = 0;
        _authDeadline?.cancel();
        _seen.clear();
        _emit(const ChatLiveEvent(ChatLiveKind.ready));
        for (final id in _wanted) {
          _command('SUBSCRIBE', id);
        }
        _ping?.cancel();
        _ping = Timer.periodic(const Duration(seconds: 25), (_) {
          if (DateTime.now().difference(_lastFrame).inSeconds >= 55) {
            _lost();
          } else {
            _socket?.add('{"type":"PING"}');
          }
        });
        return;
      }
      if (!_authenticated) return;
      if (type == 'SUBSCRIBED') {
        _emit(ChatLiveEvent(ChatLiveKind.subscribed,
            conversationId: j['conversationId'] as int));
        return;
      }
      if (type == 'PONG' || type == 'UNSUBSCRIBED') return;
      final eventId = j['eventId'] as String?;
      if (eventId == null || !_seen.add(eventId)) return;
      if (_seen.length > 2048) _seen.remove(_seen.first);
      final id = j['conversationId'] as int;
      switch (type) {
        case 'CONVERSATION_UPDATED':
          final summary = decodeConversation(j['data']);
          if (summary.id == id) {
            _emit(ChatLiveEvent(ChatLiveKind.summary,
                conversationId: id, conversation: summary));
          }
        case 'MESSAGE_CREATED':
          final message = decodeMessage(j['data']);
          if (_wanted.contains(id) && message.conversationId == id) {
            _emit(ChatLiveEvent(ChatLiveKind.message,
                conversationId: id, message: message));
          }
        case 'MESSAGE_READ':
          final data = chatJson(j['data']);
          if (_wanted.contains(id)) {
            _emit(ChatLiveEvent(ChatLiveKind.read,
                conversationId: id,
                readerId: data['readerId'] as int,
                lastReadSequence: data['lastReadSequence'] as int));
          }
        default:
          break;
      }
    } catch (_) {
      _emit(const ChatLiveEvent(ChatLiveKind.resync));
    }
  }

  void _rejectAuth() {
    _authRejected = true;
    // REST confirms validity; an unavailable socket alone never signs the user out.
    unawaited(verifySession().catchError((Object _) {}));
    _lost();
  }

  void _lost() {
    _generation++;
    _authenticated = false;
    _authDeadline?.cancel();
    _ping?.cancel();
    _retry?.cancel();
    final socket = _socket;
    _socket = null;
    socket?.close();
    _emit(const ChatLiveEvent(ChatLiveKind.unavailable));
    if (!_active || _userId == null || _authRejected) return;
    final seconds = min(30, 1 << min(_attempt++, 5));
    _retry = Timer(
        Duration(milliseconds: seconds * 1000 + Random().nextInt(500)),
        _connect);
  }

  void _command(String type, int id) {
    if (_authenticated) {
      _socket?.add(jsonEncode({'type': type, 'conversationId': id}));
    }
  }

  @override
  void subscribe(int conversationId) {
    if (_wanted.add(conversationId)) _command('SUBSCRIBE', conversationId);
  }

  @override
  void unsubscribe(int conversationId) {
    if (_wanted.remove(conversationId)) _command('UNSUBSCRIBE', conversationId);
  }

  Future<void> dispose() async {
    stop();
    _wanted.clear();
    await _events.close();
  }
}
