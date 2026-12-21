import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:http/http.dart' as http;
import '../config/app_config.dart';
import 'api_exception.dart';
import 'private_media_source.dart';

export 'api_exception.dart';

class ApiClient {
  final http.Client _client;
  final Duration _timeout;
  String? _authToken;
  int _sessionRevision = 0;
  Future<void>? _sessionCheck;
  int? _sessionCheckRevision;

  Future<void> Function()? onAuthenticationFailure;

  ApiClient(
      {http.Client? client, Duration timeout = const Duration(seconds: 15)})
      : _client = client ?? http.Client(),
        _timeout = timeout;

  void setAuthToken(String? token) {
    if (_authToken == token) return;
    _authToken = token;
    _sessionRevision++;
  }

  void clearAuthToken() {
    _authToken = null;
    _sessionRevision++;
  }

  int get sessionRevision => _sessionRevision;

  /// Current in-memory credential for an injected authenticated transport.
  /// Does not persist the session or change the user's Remember me choice.
  Future<String?> tokenForAuthenticatedTransport() async => _authToken;

  PrivateMediaSource privateChatMedia(String endpoint) {
    if (!RegExp(r'^/conversations/[1-9][0-9]*/attachments/[1-9][0-9]*/content$')
        .hasMatch(endpoint)) {
      throw ApiException('Đường dẫn media không hợp lệ.',
          code: 'INVALID_MEDIA_PATH');
    }
    return _privateSource(endpoint);
  }

  PrivateMediaSource privateStoryMedia(String endpoint) {
    if (!RegExp(r'^/stories/[1-9][0-9]*/content$').hasMatch(endpoint)) {
      throw ApiException('Đường dẫn tin không hợp lệ.',
          code: 'INVALID_MEDIA_PATH');
    }
    return _privateSource(endpoint);
  }

  PrivateMediaSource _privateSource(String endpoint) {
    if (_authToken == null) {
      throw ApiException('Vui lòng đăng nhập lại.', code: 'AUTH_REQUIRED');
    }
    return PrivateMediaSource(Uri.parse('${AppConfig.apiBaseUrl}$endpoint'),
        {'Authorization': 'Bearer $_authToken'}, _sessionRevision);
  }

  Future<void> _privateStatus(int status, String token, int revision) async {
    _ensureCurrent(revision, true);
    if (status == 401) {
      await _endInvalidSession(revision);
    } else if (status == 403) {
      await _checkSession(token, revision);
    }
    _ensureCurrent(revision, true);
  }

  Future<Uint8List> privateChatBytes(String endpoint,
          {required int maxBytes}) =>
      _privateBytes(privateChatMedia(endpoint), maxBytes);

  Future<Uint8List> privateStoryBytes(String endpoint,
          {required int maxBytes}) =>
      _privateBytes(privateStoryMedia(endpoint), maxBytes);

  Future<Uint8List> privateUploadBytes(String url) {
    final base = Uri.parse(AppConfig.apiBaseUrl), uri = Uri.parse(url);
    final resolved = base.resolveUri(uri);
    if (resolved.origin != base.origin ||
        resolved.hasQuery ||
        resolved.hasFragment ||
        !RegExp(r'^/uploads/[0-9]+-[0-9a-fA-F-]{36}\.(jpg|jpeg|png|webp)$')
            .hasMatch(resolved.path) ||
        _authToken == null) {
      throw ApiException('Đường dẫn ảnh không hợp lệ.');
    }
    return _privateBytes(
        PrivateMediaSource(resolved, {'Authorization': 'Bearer $_authToken'},
            _sessionRevision),
        10 * 1024 * 1024);
  }

  Future<Uint8List> _privateBytes(
      PrivateMediaSource source, int maxBytes) async {
    final revision = source.sessionRevision;
    final token = _authToken!;
    final abort = Completer<void>();
    try {
      final request =
          http.AbortableRequest('GET', source.uri, abortTrigger: abort.future)
            ..followRedirects = false
            ..headers.addAll(source.headers);
      final response = await _client.send(request).timeout(_timeout);
      await _privateStatus(response.statusCode, token, revision);
      if (response.statusCode != 200) {
        final error =
            await http.Response.fromStream(response).timeout(_timeout);
        _handleResponse(error);
        throw ApiException('Không thể đọc media.', code: 'MEDIA_UNAVAILABLE');
      }
      if ((response.contentLength ?? 0) > maxBytes) {
        throw ApiException('Tệp vượt giới hạn kích thước.',
            code: 'MEDIA_TOO_LARGE');
      }
      final bytes = BytesBuilder(copy: false);
      await for (final chunk in response.stream.timeout(_timeout)) {
        _ensureCurrent(revision, true);
        if (bytes.length + chunk.length > maxBytes) {
          throw ApiException('Tệp vượt giới hạn kích thước.',
              code: 'MEDIA_TOO_LARGE');
        }
        bytes.add(chunk);
      }
      _ensureCurrent(revision, true);
      return bytes.takeBytes();
    } on ApiException {
      rethrow;
    } catch (_) {
      _ensureCurrent(revision, true);
      throw ApiException('Không thể tải media. Vui lòng thử lại.',
          code: 'MEDIA_DOWNLOAD_FAILED');
    } finally {
      if (!abort.isCompleted) abort.complete();
    }
  }

  Future<dynamic> uploadChatFile(String endpoint, File file,
          {required String mimeType,
          required String sha256,
          required int sizeBytes,
          required Future<void> cancelled,
          required void Function(int sent, int total) onProgress}) =>
      _uploadPrivateFile(privateChatMedia(endpoint), file,
          mimeType: mimeType,
          sha256: sha256,
          sizeBytes: sizeBytes,
          cancelled: cancelled,
          onProgress: onProgress);

  Future<dynamic> uploadStoryFile(String endpoint, File file,
      {required String mimeType,
      required String sha256,
      required int sizeBytes,
      required Future<void> cancelled,
      required void Function(int sent, int total) onProgress}) {
    if (!RegExp(r'^/stories/uploads/[1-9][0-9]*/content$').hasMatch(endpoint)) {
      throw ApiException('Đường dẫn tải tin không hợp lệ.',
          code: 'INVALID_MEDIA_PATH');
    }
    return _uploadPrivateFile(_privateSource(endpoint), file,
        mimeType: mimeType,
        sha256: sha256,
        sizeBytes: sizeBytes,
        cancelled: cancelled,
        onProgress: onProgress);
  }

  Future<dynamic> _uploadPrivateFile(PrivateMediaSource source, File file,
      {required String mimeType,
      required String sha256,
      required int sizeBytes,
      required Future<void> cancelled,
      required void Function(int sent, int total) onProgress}) async {
    final revision = source.sessionRevision;
    final token = _authToken!, abort = Completer<void>();
    void cancel() {
      if (!abort.isCompleted) abort.complete();
    }

    unawaited(cancelled.then((_) => cancel()));
    try {
      final request = http.AbortableStreamedRequest('PUT', source.uri,
          abortTrigger: abort.future)
        ..followRedirects = false
        ..contentLength = sizeBytes
        ..headers.addAll({
          ...source.headers,
          'Content-Type': mimeType,
          'X-Content-SHA256': sha256
        });
      final responseFuture =
          _client.send(request).then(http.Response.fromStream);
      var sent = 0;
      Future<void> pump() async {
        try {
          await request.sink.addStream(file.openRead().map((chunk) {
            _ensureCurrent(revision, true);
            sent += chunk.length;
            onProgress(sent, sizeBytes);
            return chunk;
          }));
        } catch (_) {
          cancel();
        } finally {
          await request.sink.close();
        }
      }

      unawaited(pump().catchError((Object _) {
        cancel();
      }));
      final response = await responseFuture.timeout(const Duration(minutes: 3));
      await _privateStatus(response.statusCode, token, revision);
      return _handleResponse(response);
    } on ApiException {
      rethrow;
    } catch (_) {
      _ensureCurrent(revision, true);
      throw ApiException('Không thể tải tệp lên. Vui lòng thử lại.',
          code: 'MEDIA_UPLOAD_FAILED');
    } finally {
      cancel();
    }
  }

  bool _public(String endpoint) =>
      endpoint == '/auth/login' ||
      endpoint == '/auth/register' ||
      endpoint == '/auth/register/verify' ||
      endpoint == '/auth/register/resend-otp' ||
      endpoint == '/auth/password/forgot' ||
      endpoint == '/auth/password/forgot/resend' ||
      endpoint == '/auth/password/forgot/verify' ||
      endpoint == '/auth/password/reset' ||
      endpoint == '/health';

  Map<String, String> _headers(String? token, {bool json = true}) => {
        if (json) 'Content-Type': 'application/json',
        'Accept': 'application/json',
        if (token != null) 'Authorization': 'Bearer $token',
      };

  void _ensureCurrent(int revision, bool sessionBound) {
    if (sessionBound && revision != _sessionRevision) {
      throw ApiException('Phiên đăng nhập đã thay đổi.',
          code: 'SESSION_CHANGED');
    }
  }

  Future<dynamic> get(String endpoint) => _request('GET', endpoint);
  Future<dynamic> put(String endpoint, {Map<String, dynamic>? body}) =>
      _request('PUT', endpoint, body: body);
  Future<dynamic> patch(String endpoint, {Map<String, dynamic>? body}) =>
      _request('PATCH', endpoint, body: body);
  Future<dynamic> delete(String endpoint) => _request('DELETE', endpoint);

  Future<dynamic> post(String endpoint,
          {Map<String, dynamic>? body,
          bool sessionBound = true,
          Duration? timeout}) =>
      _request('POST', endpoint,
          body: body, sessionBound: sessionBound, timeout: timeout);

  Future<dynamic> uploadMultipart(String endpoint, File file,
          {String fieldName = 'file', FutureOr<String>? fileName}) =>
      _request('POST', endpoint,
          file: file, fieldName: fieldName, fileName: fileName);

  Future<dynamic> _request(String method, String endpoint,
      {Map<String, dynamic>? body,
      File? file,
      String fieldName = 'file',
      FutureOr<String>? fileName,
      bool sessionBound = true,
      Duration? timeout}) async {
    final revision = _sessionRevision;
    final token = _public(endpoint) ? null : _authToken;
    try {
      final uri = Uri.parse('${AppConfig.apiBaseUrl}$endpoint');
      final http.BaseRequest request;
      if (file != null) {
        final resolvedName = await fileName;
        _ensureCurrent(revision, sessionBound);
        final multipart = http.MultipartRequest(method, uri);
        multipart.files.add(await http.MultipartFile.fromPath(
            fieldName, file.path,
            filename: resolvedName));
        request = multipart;
      } else {
        final jsonRequest = http.Request(method, uri);
        if (body != null) jsonRequest.body = jsonEncode(body);
        request = jsonRequest;
      }
      request.headers.addAll(_headers(token, json: file == null));
      _ensureCurrent(revision, sessionBound);
      final response = await _client
          .send(request)
          .then(http.Response.fromStream)
          .timeout(timeout ?? _timeout);
      _ensureCurrent(revision, sessionBound);
      if (sessionBound && token != null && !_public(endpoint)) {
        if (response.statusCode == 401 ||
            (response.statusCode == 403 && endpoint == '/auth/me')) {
          await _endInvalidSession(revision);
        } else if (response.statusCode == 403) {
          // Legacy endpoints also return 403 for expired JWTs. A resource-level
          // denial, such as blocking, must never sign out a valid session.
          await _checkSession(token, revision);
          _ensureCurrent(revision, sessionBound);
        }
      }
      return _handleResponse(response);
    } on ApiException {
      rethrow;
    } on TimeoutException {
      _ensureCurrent(revision, sessionBound);
      throw ApiException('Hết thời gian chờ máy chủ. Vui lòng thử lại.',
          code: 'NETWORK_TIMEOUT');
    } on SocketException {
      _ensureCurrent(revision, sessionBound);
      throw ApiException(
          'Không thể kết nối Cirvia. Vui lòng kiểm tra mạng và thử lại.',
          code: 'NETWORK_UNAVAILABLE');
    } catch (_) {
      _ensureCurrent(revision, sessionBound);
      throw ApiException('Không thể kết nối Cirvia. Vui lòng thử lại.',
          code: 'NETWORK_ERROR');
    }
  }

  Future<void> _endInvalidSession(int revision) async {
    if (revision == _sessionRevision) await onAuthenticationFailure?.call();
  }

  Future<void> _checkSession(String token, int revision) {
    final pending = _sessionCheck;
    if (pending != null && _sessionCheckRevision == revision) return pending;
    _sessionCheckRevision = revision;
    late final Future<void> check;
    check = _probeSession(token, revision).whenComplete(() {
      if (identical(_sessionCheck, check)) _sessionCheck = null;
    });
    _sessionCheck = check;
    return check;
  }

  Future<void> _probeSession(String token, int revision) async {
    try {
      final response = await _client
          .get(Uri.parse('${AppConfig.apiBaseUrl}/auth/me'),
              headers: _headers(token))
          .timeout(_timeout);
      if (response.statusCode == 401 || response.statusCode == 403) {
        await _endInvalidSession(revision);
      }
    } catch (_) {
      // An unavailable server cannot confirm that a credential is invalid.
    }
  }

  dynamic _handleResponse(http.Response response) {
    if (response.statusCode >= 200 && response.statusCode < 300) {
      return response.body.isEmpty
          ? null
          : jsonDecode(utf8.decode(response.bodyBytes));
    }
    String? message;
    String? code;
    try {
      final json = jsonDecode(utf8.decode(response.bodyBytes));
      if (json is Map) {
        message = json['message'] as String?;
        code = json['code'] as String?;
        final details = json['fieldErrors'] ?? json['details'];
        if (details is List && details.isNotEmpty && details.first is Map) {
          message = details.first['message'] as String? ?? message;
        }
      }
    } catch (_) {
      // Error responses may have an empty/non-JSON body.
    }
    throw ApiException(
      message == null || message.isEmpty
          ? _defaultErrorMessage(response.statusCode)
          : message,
      code: code ?? 'HTTP_${response.statusCode}',
      statusCode: response.statusCode,
      retryAfterSeconds: int.tryParse(response.headers['retry-after'] ?? ''),
    );
  }

  String _defaultErrorMessage(int status) {
    if (status == 400) {
      return 'Yêu cầu không hợp lệ. Vui lòng kiểm tra lại thông tin.';
    }
    if (status == 401) {
      return 'Phiên đăng nhập đã hết hạn. Vui lòng đăng nhập lại.';
    }
    if (status == 403) return 'Bạn không có quyền thực hiện thao tác này.';
    if (status == 404) return 'Không tìm thấy tài nguyên yêu cầu trên máy chủ.';
    if (status >= 500) return 'Máy chủ gặp sự cố. Vui lòng thử lại sau.';
    return 'Máy chủ phản hồi mã lỗi: $status';
  }
}
