// Host-only driver. Runtime fixture credentials never enter source or reports.
import 'dart:convert';
import 'dart:io';
import 'package:flutter_driver/flutter_driver.dart';

Future<void> main(List<String> args) async {
  if (args.length < 3) throw ArgumentError('fixture, result, phase, [runs]');
  final fixture =
      jsonDecode(await File(args[0]).readAsString()) as Map<String, dynamic>;
  final accounts = fixture['accounts'] as Map<String, dynamic>;
  final endpoint = Platform.environment['TASK20_VM_URL'];
  if (endpoint == null || Uri.parse(endpoint).host != '127.0.0.1') {
    throw StateError('A local benchmark VM endpoint is required.');
  }
  final runs = args.length > 3 ? int.parse(args[3]) : 8;
  final samples = <Map<String, dynamic>>[];
  final checks = <String, bool>{};
  final details = <String, Object>{};
  String stage = 'connect';
  FlutterDriver? connection;
  // Driver logs can contain enterText arguments. Disable them completely.
  driverLog = (source, message) {};
  try {
    final driver = connection = await FlutterDriver.connect(
      dartVmServiceUrl: endpoint,
      printCommunication: false,
      logCommunicationToFile: false,
    );
    Future<Map<String, dynamic>> command(Map<String, dynamic> value) async =>
        jsonDecode(await driver.requestData(jsonEncode(value),
            timeout: const Duration(seconds: 60))) as Map<String, dynamic>;
    Future<Map<String, dynamic>> state() => command({'op': 'state'});
    Future<void> ready(bool Function(Map<String, dynamic>) predicate) async {
      final watch = Stopwatch()..start();
      while (watch.elapsed < const Duration(seconds: 60)) {
        final value = await state();
        if (predicate(value) && value['pendingApi'] == 0) return;
        await Future<void>.delayed(const Duration(milliseconds: 50));
      }
      throw StateError('Benchmark ready condition timed out.');
    }

    Future<void> measure(String name, Future<void> Function() action,
        {int delayLogoutMs = 0, bool offlineLogout = false}) async {
      stage = name;
      details.clear();
      await driver.runUnsynchronized(() async {
        await command({
          'op': 'begin',
          'name': name,
          'delayLogoutMs': delayLogoutMs,
          'offlineLogout': offlineLogout
        });
        final watch = Stopwatch()..start();
        await action();
        final observedMs = watch.elapsedMicroseconds / 1000;
        // Let FrameTiming's batched callback arrive before ending the sample.
        await Future<void>.delayed(const Duration(milliseconds: 250));
        final result = await command({'op': 'end'});
        result['driverObservedMs'] = observedMs;
        result.addAll(details);
        samples.add(result);
      });
      stdout.writeln('Measured $name');
    }

    Future<void> login(String actor, String name) async {
      stage = 'prepare-$name';
      final data = accounts[actor] as Map<String, dynamic>;
      await driver.waitFor(find.byValueKey('login-email'));
      await driver.tap(find.byValueKey('login-email'));
      await driver.enterText(data['email'] as String);
      await driver.tap(find.byValueKey('login-password'));
      await driver.enterText(data['password'] as String);
      await driver.scrollIntoView(find.byValueKey('login-submit'));
      await measure(name, () async {
        await driver.tap(find.byValueKey('login-submit'));
        await driver.waitFor(find.byType('PostCardWidget'));
        await ready((s) => s['actor'] == actor && s['feedLoading'] == false);
      });
    }

    Future<void> logout(String name,
        {int delay = 0, bool offline = false}) async {
      stage = 'prepare-$name';
      await driver.runUnsynchronized(() async {
        await command({'op': 'navigate', 'route': '/settings'});
        final settings = find.ancestor(
            of: find.text('Cài đặt & quyền riêng tư'),
            matching: find.byType('Scaffold'),
            firstMatchOnly: true);
        final list =
            find.descendant(of: settings, matching: find.byType('ListView'));
        await driver.scrollUntilVisible(list, find.text('Đăng xuất'),
            dyScroll: -400, timeout: const Duration(seconds: 20));
        await driver.tap(find.text('Đăng xuất'));
      });
      await measure(name, () async {
        final formWatch = Stopwatch()..start();
        await driver.tap(find.byValueKey('logout-confirm'));
        await driver.waitFor(find.byValueKey('login-email'));
        details['loginFormObservedMs'] = formWatch.elapsedMicroseconds / 1000;
        await ready(
            (s) => s['actor'] == 'anonymous' && s['loggingOut'] == false);
      }, delayLogoutMs: delay, offlineLogout: offline);
    }

    Future<void> section(String route, String loading, String name) async {
      await measure(name, () async {
        await command({'op': 'navigate', 'route': route});
        await driver.waitFor(find.byType(
            route == '/friends' ? 'FriendsScreen' : 'NotificationsScreen'));
        await ready((s) => s[loading] == false);
      });
      await command({'op': 'back'});
      await Future<void>.delayed(const Duration(milliseconds: 350));
    }

    await command({
      'op': 'configure',
      'actors': {
        for (final actor in ['A', 'B']) actor: (accounts[actor] as Map)['id'],
      }
    });
    await login('A', 'login-first');
    for (var i = 0; i < runs; i++) {
      await logout('logout-normal');
      await login('A', 'login-warm');
    }
    await File('${args[1]}.home.png').writeAsBytes(await driver.screenshot());
    for (var i = 0; i < runs; i++) {
      await measure('profile', () async {
        await driver.tap(find.byValueKey('main-nav-4'));
        await driver.waitFor(find.byType('ProfileScreen'));
        await ready(
            (s) => s['profileLoading'] == false && s['profileCount'] > 0);
      });
      await section('/friends', 'friendsLoading', 'friends');
      await section('/notifications', 'notificationLoading', 'notifications');
      await measure('saved', () async {
        final savedTab = find.descendant(
            of: find.byType('SegmentedButton<bool>'),
            matching: find.text('Đã lưu'));
        await driver.scrollIntoView(savedTab);
        await driver.tap(savedTab);
        await ready((s) => s['savedLoading'] == false && s['savedCount'] > 0);
      });
      await measure('feed', () async {
        await driver.tap(find.byValueKey('main-nav-0'));
        await ready((s) => s['feedLoading'] == false && s['feedCount'] > 0);
      });
    }
    await measure('feed-scroll', () async {
      final scaffold = find.ancestor(
          of: find.byValueKey('main-nav-0'),
          matching: find.byType('Scaffold'),
          firstMatchOnly: true);
      final feedScroll = find.descendant(
          of: scaffold, matching: find.byType('RefreshIndicator'));
      for (var i = 0; i < 12; i++) {
        await driver.scroll(
            feedScroll, 0, -550, const Duration(milliseconds: 350));
      }
      await ready((s) => s['feedLoading'] == false);
    });
    for (var i = 0; i < 3; i++) {
      await logout('logout-slow', delay: 2000);
      await login('A', 'login-after-slow');
    }
    await logout('logout-offline', offline: true);
    await login('B', 'login-B');
    await driver.tap(find.byValueKey('main-nav-4'));
    await ready((s) => s['profileLoading'] == false);
    await section('/friends', 'friendsLoading', 'friends-B');
    checks['B-friends-empty'] = (await state())['friendsCount'] == 0;
    await section('/notifications', 'notificationLoading', 'notifications-B');
    checks['B-notifications-empty'] = (await state())['notificationCount'] == 0;
    final savedTab = find.descendant(
        of: find.byType('SegmentedButton<bool>'),
        matching: find.text('Đã lưu'));
    await driver.scrollIntoView(savedTab);
    await driver.tap(savedTab);
    await ready((s) => s['savedLoading'] == false);
    checks['B-saved-empty'] = (await state())['savedCount'] == 0;
    checks['B-identity'] = (await state())['actor'] == 'B';
    await logout('logout-B');
    await File(args[1])
        .writeAsString(const JsonEncoder.withIndent('  ').convert({
      'phase': args[2],
      'runs': runs,
      'samples': samples,
      'checks': checks,
      'passed': checks.values.every((v) => v),
    }));
    if (checks.values.any((v) => !v)) exitCode = 1;
  } catch (error) {
    Map<String, dynamic>? lastState;
    try {
      lastState = jsonDecode(await connection!.requestData('{"op":"state"}'))
          as Map<String, dynamic>;
      samples.add(jsonDecode(await connection.requestData('{"op":"end"}'))
          as Map<String, dynamic>);
    } catch (_) {}
    String? diagnostic;
    if (stage == 'saved' || stage == 'feed-scroll') {
      diagnostic = error.toString();
      for (final actor in accounts.values) {
        for (final field in ['email', 'password']) {
          diagnostic = diagnostic!
              .replaceAll((actor as Map)[field] as String, '[redacted]');
        }
      }
      diagnostic =
          diagnostic!.replaceAll(RegExp(r'https?://\S+'), '[local endpoint]');
    }
    await File(args[1])
        .writeAsString(const JsonEncoder.withIndent('  ').convert({
      'phase': args[2],
      'runs': runs,
      'samples': samples,
      'checks': checks,
      'passed': false,
      'failedStage': stage,
      'errorType': error.runtimeType.toString(),
      'lastState': lastState,
      'diagnostic': diagnostic,
    }));
    stderr.writeln('Benchmark failed at $stage (${error.runtimeType}).');
    exitCode = 1;
  } finally {
    await connection?.close();
  }
}
