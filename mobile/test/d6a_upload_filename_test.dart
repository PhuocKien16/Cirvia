import 'dart:convert';
import 'dart:async';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:cirvia_mobile/core/network/api_client.dart';
import 'package:cirvia_mobile/features/posts/data/repositories/post_api_repository.dart';

class MultipartCapture extends http.BaseClient {
  http.MultipartRequest? request;
  @override
  Future<http.StreamedResponse> send(http.BaseRequest value) async {
    request = value as http.MultipartRequest;
    return http.StreamedResponse(
        Stream.value(utf8.encode('{"url":"/uploads/test-owned-image.png"}')),
        201);
  }
}

void main() {
  final signatures = <String, List<int>>{
    'jpg': [0xff, 0xd8, 0xff, 0xdb, 0, 1, 2, 3],
    'png': [137, 80, 78, 71, 13, 10, 26, 10, 0, 1, 2, 3],
    'webp': [82, 73, 70, 70, 0, 0, 0, 0, 87, 69, 66, 80],
  };
  Future<File> fixture(List<int> bytes) async {
    final directory =
        await Directory('build/d6a-tools').create(recursive: true);
    final file = File(
        '${directory.path}/filename-test-${DateTime.now().microsecondsSinceEpoch}.png');
    await file.writeAsBytes(bytes);
    addTearDown(() => file.delete());
    return file;
  }

  for (final entry in signatures.entries) {
    test(
        'multipart uses encoded ${entry.key} type even when picker path ends in png',
        () async {
      final client = MultipartCapture();
      final api = ApiClient(client: client);
      final repo = PostApiRepository(api);
      final file = await fixture(entry.value);
      await repo.uploadImage(file);
      expect(client.request!.url.path.endsWith('/media/upload'), isTrue);
      expect(client.request!.files.single.filename, 'photo.${entry.key}');
      expect(
          await client.request!.files.single.finalize().toBytes(), entry.value);
      client.close();
    });
  }
  test(
      'account switch during asynchronous filename resolution cannot upload A as B',
      () async {
    final client = MultipartCapture();
    final api = ApiClient(client: client);
    final file = await fixture(signatures['png']!);
    final name = Completer<String>();
    api.setAuthToken('test-session-a');
    final upload =
        api.uploadMultipart('/media/upload', file, fileName: name.future);
    api.setAuthToken('test-session-b');
    name.complete('photo.png');
    await expectLater(upload, throwsA(isA<ApiException>()));
    expect(client.request, isNull);
    client.close();
  });
  test('unsupported bytes fail before upload and keep the local file',
      () async {
    final client = MultipartCapture();
    final repo = PostApiRepository(ApiClient(client: client));
    final file = await fixture(utf8.encode('not an image'));
    await expectLater(repo.uploadImage(file), throwsA(isA<ApiException>()));
    expect(client.request, isNull);
    expect(await file.exists(), isTrue);
    client.close();
  });
  test(
      'other callers may omit multipart filename and retain their original behavior',
      () async {
    final client = MultipartCapture();
    final api = ApiClient(client: client);
    final file = await fixture(signatures['png']!);
    await api.uploadMultipart('/media/upload', file);
    expect(client.request!.files.single.filename, file.uri.pathSegments.last);
    client.close();
  });
}
