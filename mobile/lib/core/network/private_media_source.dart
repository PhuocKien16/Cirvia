/// Session-scoped credentials for the native video decoder. Never persist/log.
class PrivateMediaSource {
  final Uri uri;
  final Map<String, String> headers;
  final int sessionRevision;
  PrivateMediaSource(
      this.uri, Map<String, String> headers, this.sessionRevision)
      : headers = Map.unmodifiable(headers);
  @override
  String toString() => 'PrivateMediaSource[redacted]';
}
