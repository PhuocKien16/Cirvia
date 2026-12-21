class ApiException implements Exception {
  final String message;
  final String? code;
  final int? statusCode;
  final int? retryAfterSeconds;

  ApiException(this.message,
      {this.code, this.statusCode, this.retryAfterSeconds});

  @override
  String toString() => message;
}
