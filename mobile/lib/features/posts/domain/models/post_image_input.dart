import 'dart:io';

/// Ordered composer input; remote references are revalidated by the server.
class PostImageInput {
  final File? file;
  final String? url;
  const PostImageInput.local(File value)
      : file = value,
        url = null;
  const PostImageInput.remote(String value)
      : file = null,
        url = value;
}
