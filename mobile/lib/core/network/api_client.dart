import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:http/http.dart' as http;
import '../config/app_config.dart';

class ApiException implements Exception {
  final String message;
  final String? code;
  final int? statusCode;

  ApiException(this.message, {this.code, this.statusCode});

  @override
  String toString() => message;
}

class ApiClient {
  final http.Client _client;
  final Duration _timeout;
  String? _authToken;

  ApiClient({
    http.Client? client,
    Duration timeout = const Duration(seconds: 15),
  })  : _client = client ?? http.Client(),
        _timeout = timeout;

  void setAuthToken(String? token) {
    _authToken = token;
  }

  void clearAuthToken() {
    _authToken = null;
  }

  Map<String, String> _buildHeaders() {
    final headers = {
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
      throw ApiException(
        'Hết thời gian chờ phản hồi từ máy chủ (Timeout)',
        code: 'NETWORK_TIMEOUT',
      );
    } on SocketException {
      throw ApiException(
        'Không thể kết nối tới máy chủ Cirvia. Vui lòng kiểm tra mạng hoặc trạng thái máy chủ.',
        code: 'NETWORK_UNAVAILABLE',
      );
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
      throw ApiException(
        'Hết thời gian chờ phản hồi từ máy chủ (Timeout)',
        code: 'NETWORK_TIMEOUT',
      );
    } on SocketException {
      throw ApiException(
        'Không thể kết nối tới máy chủ Cirvia. Vui lòng kiểm tra mạng hoặc trạng thái máy chủ.',
        code: 'NETWORK_UNAVAILABLE',
      );
    } catch (e) {
      if (e is ApiException) rethrow;
      throw ApiException('Lỗi kết nối: ${e.toString()}', code: 'NETWORK_ERROR');
    }
  }

  Future<dynamic> patch(String endpoint, {Map<String, dynamic>? body}) async {
    try {
      final uri = Uri.parse('${AppConfig.apiBaseUrl}$endpoint');
      final response = await _client
          .patch(
            uri,
            headers: _buildHeaders(),
            body: body != null ? jsonEncode(body) : null,
          )
          .timeout(_timeout);
      return _handleResponse(response);
    } on TimeoutException {
      throw ApiException(
        'Hết thời gian chờ phản hồi từ máy chủ (Timeout)',
        code: 'NETWORK_TIMEOUT',
      );
    } on SocketException {
      throw ApiException(
        'Không thể kết nối tới máy chủ Cirvia. Vui lòng kiểm tra mạng hoặc trạng thái máy chủ.',
        code: 'NETWORK_UNAVAILABLE',
      );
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
      throw ApiException(
        'Hết thời gian chờ phản hồi từ máy chủ (Timeout)',
        code: 'NETWORK_TIMEOUT',
      );
    } on SocketException {
      throw ApiException(
        'Không thể kết nối tới máy chủ Cirvia. Vui lòng kiểm tra mạng hoặc trạng thái máy chủ.',
        code: 'NETWORK_UNAVAILABLE',
      );
    } catch (e) {
      if (e is ApiException) rethrow;
      throw ApiException('Lỗi kết nối: ${e.toString()}', code: 'NETWORK_ERROR');
    }
  }

  Future<dynamic> uploadMultipart(
    String endpoint,
    File file, {
    String fieldName = 'file',
  }) async {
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
      throw ApiException(
        'Hết thời gian tải lên hình ảnh (Timeout)',
        code: 'NETWORK_TIMEOUT',
      );
    } on SocketException {
      throw ApiException(
        'Không thể kết nối mạng khi tải lên tệp tin.',
        code: 'NETWORK_UNAVAILABLE',
      );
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
      var message = json['message'] as String?;
      final code = json['code'] as String? ?? 'HTTP_${response.statusCode}';

      if (json['details'] is List && (json['details'] as List).isNotEmpty) {
        final detailsList = json['details'] as List;
        final firstDetail = detailsList.first;
        if (firstDetail is Map && firstDetail['message'] != null) {
          message = '${firstDetail['message']}';
        }
      }

      if (message == null || message.isEmpty) {
        message = _defaultErrorMessage(response.statusCode);
      }

      throw ApiException(message, code: code, statusCode: response.statusCode);
    } catch (e) {
      if (e is ApiException) rethrow;
      throw ApiException(
        _defaultErrorMessage(response.statusCode),
        code: 'HTTP_${response.statusCode}',
        statusCode: response.statusCode,
      );
    }
  }

  String _defaultErrorMessage(int statusCode) {
    if (statusCode == 400) {
      return 'Yêu cầu không hợp lệ. Vui lòng kiểm tra lại thông tin.';
    } else if (statusCode == 401) {
      return 'Phiên đăng nhập đã hết hạn hoặc không có quyền truy cập.';
    } else if (statusCode == 403) {
      return 'Bạn không có quyền thực hiện thao tác này.';
    } else if (statusCode == 404) {
      return 'Không tìm thấy tài nguyên yêu cầu trên máy chủ.';
    } else if (statusCode >= 500) {
      return 'Máy chủ nội bộ gặp sự cố. Vui lòng thử lại sau.';
    }
    return 'Máy chủ phản hồi mã lỗi: $statusCode';
  }
}
