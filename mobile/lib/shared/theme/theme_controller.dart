import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

abstract interface class ThemePreferenceStore {
  Future<String?> read();
  Future<void> write(String mode);
}

class LocalThemePreferenceStore implements ThemePreferenceStore {
  static const key = 'cirvia.appearance.mode';
  @override
  Future<String?> read() async =>
      (await SharedPreferences.getInstance()).getString(key);
  @override
  Future<void> write(String mode) async {
    final saved =
        await (await SharedPreferences.getInstance()).setString(key, mode);
    if (!saved) throw StateError('Theme preference was not saved');
  }
}

class ThemeController extends ChangeNotifier {
  final ThemePreferenceStore _store;
  ThemeMode _mode;
  bool _saving = false;
  bool _disposed = false;
  String? _error;
  ThemeController(this._store, {ThemeMode mode = ThemeMode.system})
      : _mode = mode;
  ThemeMode get mode => _mode;
  bool get saving => _saving;
  String? get error => _error;

  static Future<ThemeController> restore(ThemePreferenceStore store) async {
    String? stored;
    try {
      stored = await store.read();
    } catch (_) {/* System is a safe local default. */}
    final mode =
        ThemeMode.values.where((mode) => mode.name == stored).firstOrNull ??
            ThemeMode.system;
    return ThemeController(store, mode: mode);
  }

  Future<void> select(ThemeMode mode) async {
    if (_disposed || _saving || (_mode == mode && _error == null)) return;
    _mode = mode;
    _saving = true;
    _error = null;
    notifyListeners();
    try {
      await _store.write(mode.name);
    } catch (_) {
      _error = 'Chưa lưu được giao diện. Vui lòng thử lại.';
    } finally {
      _saving = false;
      if (!_disposed) notifyListeners();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}

class ThemeModeScope extends InheritedNotifier<ThemeController> {
  const ThemeModeScope(
      {super.key, required ThemeController controller, required super.child})
      : super(notifier: controller);
  static ThemeController? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<ThemeModeScope>()?.notifier;
}
