// Operator types their own email/password/OTP in the isolated benchmark app.
// No credentials, widget text, screenshots or raw timelines are collected.
import 'dart:convert';
import 'dart:io';
import 'package:flutter_driver/flutter_driver.dart';

Future<void> main(List<String> args) async {
  final endpoint = Platform.environment['TASK20_VM_URL'];
  if (endpoint == null || Uri.parse(endpoint).host != '127.0.0.1') {
    throw StateError('Local benchmark service required.');
  }
  driverLog = (_, __) {};
  final driver = await FlutterDriver.connect(dartVmServiceUrl: endpoint,
      printCommunication: false, logCommunicationToFile: false);
  try {
    await driver.requestData('{"op":"configure","actors":{}}');
    await driver.requestData('{"op":"begin","name":"operator-registration-otp-login"}');
    stdout.writeln('Operator measurement ready; enter credentials only in app.');
    final clock = Stopwatch()..start();
    var authenticated = false;
    while (clock.elapsed < const Duration(minutes: 4)) {
      final state = jsonDecode(await driver.requestData('{"op":"state"}')) as Map;
      if (state['authenticated'] == true && state['pendingApi'] == 0) {
        authenticated = true;
        break;
      }
      await Future<void>.delayed(const Duration(milliseconds: 500));
    }
    final result = jsonDecode(await driver.requestData('{"op":"end"}')) as Map;
    result['operatorAuthenticated'] = authenticated;
    result['inboxDeliveryMeasured'] = false;
    await File(args.single).writeAsString(const JsonEncoder.withIndent('  ').convert(result));
    stdout.writeln('Operator timing captured; authenticated=$authenticated.');
  } finally {
    await driver.close();
  }
}
