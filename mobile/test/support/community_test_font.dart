import 'dart:convert';
import 'dart:io';
import 'package:flutter/services.dart';

Future<void> loadCommunityTestFont() async {
  final configuration = File('.dart_tool/package_config.json').absolute;
  final packages =
      jsonDecode(await configuration.readAsString())['packages'] as List;
  final flutter = packages.singleWhere((p) => p['name'] == 'flutter');
  final sdk =
      Directory.fromUri(configuration.uri.resolve(flutter['rootUri'] as String))
          .parent
          .parent;
  final loader = FontLoader('D3Roboto');
  for (final name in [
    'roboto-regular.ttf',
    'roboto-medium.ttf',
    'roboto-bold.ttf'
  ]) {
    final bytes = await File.fromUri(
            sdk.uri.resolve('bin/cache/artifacts/material_fonts/$name'))
        .readAsBytes();
    loader.addFont(Future.value(ByteData.sublistView(bytes)));
  }
  await loader.load();
}
