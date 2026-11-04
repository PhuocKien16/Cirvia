import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:http/http.dart' as http;
import '../config/app_config.dart';
import 'api_exception.dart';

class ApiClient {
  final http.Client _client;
  final Duration _timeout;
  String? _authToken;

  ApiClient({http.Client? client, Duration timeout = const Duration(seconds: 15)})
      : _client = client ?? http.Client(),
        _timeout = timeout;

  void setAuthToken(String? token) {
    _authToken = token;
  }

  String? get authToken => _authToken;

  Map<String, String> _buildHeaders() {
    final headers = <String, String>{
      'Content-Type': 'application/json',
      'Accept': 'application/json',
    };
    if (_authToken != null) {
      headers['Authorization'] = 'Bearer $_authToken';
    }
    return headers;
  }

  Future<dynamic> get(String endpoint) async {
    try {
      final uri = Uri.parse('${AppConfig.apiBaseUrl}$endpoint');
      final response = await _client
          .get(uri, headers: _buildHeaders())
          .timeout(_timeout);
      return _handleResponse(response);
    } on TimeoutException {
      throw ApiException('Hết thời gian kết nối tới máy chủ (Timeout)', code: 'NETWORK_TIMEOUT');
    } on SocketException {
      throw ApiException('Không thể kết nối tới máy chủ. Vui lòng kiểm tra mạng.', code: 'NETWORK_UNAVAILABLE');
    } catch (e) {
      if (e is ApiException) rethrow;
      throw ApiException('Lỗi kết nối: ${e.toString()}', code: 'NETWORK_ERROR');
    }
  }

  Future<dynamic> post(String endpoint, {Map<String, dynamic>? body}) async {
    try {
      final uri = Uri.parse('${AppConfig.apiBaseUrl}$endpoint');
      final response = await _client
          .post(
            uri,
            headers: _buildHeaders(),
            body: body != null ? jsonEncode(body) : null,
          )
          .timeout(_timeout);
      return _handleResponse(response);
    } on TimeoutException {
      throw ApiException('Hết thời gian kết nối tới máy chủ (Timeout)', code: 'NETWORK_TIMEOUT');
    } on SocketException {
      throw ApiException('Không thể kết nối tới máy chủ. Vui lòng kiểm tra mạng.', code: 'NETWORK_UNAVAILABLE');
    } catch (e) {
      if (e is ApiException) rethrow;
      throw ApiException('Lỗi kết nối: ${e.toString()}', code: 'NETWORK_ERROR');
    }
  }

  Future<dynamic> delete(String endpoint) async {
    try {
      final uri = Uri.parse('${AppConfig.apiBaseUrl}$endpoint');
      final response = await _client
          .delete(uri, headers: _buildHeaders())
          .timeout(_timeout);
      return _handleResponse(response);
    } on TimeoutException {
      throw ApiException('Hết thời gian kết nối tới máy chủ (Timeout)', code: 'NETWORK_TIMEOUT');
    } on SocketException {
      throw ApiException('Không thể kết nối tới máy chủ. Vui lòng kiểm tra mạng.', code: 'NETWORK_UNAVAILABLE');
    } catch (e) {
      if (e is ApiException) rethrow;
      throw ApiException('Lỗi kết nối: ${e.toString()}', code: 'NETWORK_ERROR');
    }
  }

  Future<dynamic> uploadMultipart(String endpoint, File file, {String fieldName = 'file'}) async {
    try {
      final uri = Uri.parse('${AppConfig.apiBaseUrl}$endpoint');
      final request = http.MultipartRequest('POST', uri);

      if (_authToken != null) {
        request.headers['Authorization'] = 'Bearer $_authToken';
      }

      final multipartFile = await http.MultipartFile.fromPath(fieldName, file.path);
      request.files.add(multipartFile);

      final streamedResponse = await request.send().timeout(_timeout);
      final response = await http.Response.fromStream(streamedResponse);
      return _handleResponse(response);
    } on TimeoutException {
      throw ApiException('Hết thời gian tải lên hình ảnh (Timeout)', code: 'NETWORK_TIMEOUT');
    } on SocketException {
      throw ApiException('Không thể kết nối mạng khi tải lên tệp.', code: 'NETWORK_UNAVAILABLE');
    } catch (e) {
      if (e is ApiException) rethrow;
      throw ApiException('Lỗi tải tệp: ${e.toString()}', code: 'UPLOAD_ERROR');
    }
  }

  dynamic _handleResponse(http.Response response) {
    if (response.statusCode >= 200 && response.statusCode < 300) {
      if (response.body.isEmpty) return null;
      return jsonDecode(utf8.decode(response.bodyBytes));
    }

    try {
      final json = jsonDecode(utf8.decode(response.bodyBytes));
      final message = json['message'] ?? 'Yêu cầu không thành công';
      final code = json['code'] ?? 'HTTP_${response.statusCode}';
      throw ApiException(message, code: code, statusCode: response.statusCode);
    } catch (e) {
      if (e is ApiException) rethrow;
      throw ApiException(
        'Máy chủ phản hồi mã lỗi: ${response.statusCode}',
        code: 'HTTP_${response.statusCode}',
        statusCode: response.statusCode,
      );
    }
  }
}
