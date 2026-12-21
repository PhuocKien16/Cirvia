import 'package:flutter/material.dart';
import '../../../../shared/theme/app_theme.dart';
import '../../../../shared/theme/theme_controller.dart';
import 'settings_section.dart';

String appearanceLabel(ThemeMode mode) => switch (mode) {
      ThemeMode.system => 'Hệ thống',
      ThemeMode.light => 'Sáng',
      ThemeMode.dark => 'Tối'
    };

class AppearanceSettings extends StatelessWidget {
  final ThemeController controller;
  const AppearanceSettings({super.key, required this.controller});
  @override
  Widget build(BuildContext context) => ListenableBuilder(
      listenable: controller,
      builder: (context, _) => SettingsTile(
          icon: Icons.brightness_6_outlined,
          title: 'Giao diện',
          subtitle: appearanceLabel(controller.mode),
          onTap: () => showModalBottomSheet<void>(
              context: context,
              backgroundColor: Colors.transparent,
              isScrollControlled: true,
              builder: (_) => _AppearanceSheet(controller: controller))));
}

class _AppearanceSheet extends StatelessWidget {
  final ThemeController controller;
  const _AppearanceSheet({required this.controller});
  @override
  Widget build(BuildContext context) => ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        // A modal captures the page's Theme. Resolve again so the open selector
        // itself follows the user's choice immediately, including System mode.
        final dark = controller.mode == ThemeMode.dark ||
            (controller.mode == ThemeMode.system &&
                MediaQuery.platformBrightnessOf(context) == Brightness.dark);
        return Theme(
            data: dark ? AppTheme.darkTheme : AppTheme.lightTheme,
            child: Builder(
                builder: (context) => Material(
                    color: Theme.of(context).colorScheme.surface,
                    borderRadius:
                        const BorderRadius.vertical(top: Radius.circular(20)),
                    clipBehavior: Clip.antiAlias,
                    child: SafeArea(
                        top: false,
                        child: SingleChildScrollView(
                            padding: EdgeInsets.fromLTRB(16, 20, 16,
                                20 + MediaQuery.viewInsetsOf(context).bottom),
                            child: Column(
                                mainAxisSize: MainAxisSize.min,
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  Text('Giao diện',
                                      style: Theme.of(context)
                                          .textTheme
                                          .titleLarge),
                                  const SizedBox(height: 12),
                                  for (final mode in ThemeMode.values)
                                    Semantics(
                                        selected: mode == controller.mode,
                                        child: ListTile(
                                            key: ValueKey(
                                                'appearance-${mode.name}'),
                                            enabled: !controller.saving,
                                            leading: Icon(switch (mode) {
                                              ThemeMode.system =>
                                                Icons.brightness_auto_outlined,
                                              ThemeMode.light =>
                                                Icons.light_mode_outlined,
                                              ThemeMode.dark =>
                                                Icons.dark_mode_outlined
                                            }),
                                            title: Text(appearanceLabel(mode)),
                                            trailing: Icon(
                                                mode == controller.mode
                                                    ? Icons.radio_button_checked
                                                    : Icons.radio_button_off,
                                                color: mode == controller.mode
                                                    ? Theme.of(context)
                                                        .colorScheme
                                                        .primary
                                                    : null),
                                            onTap: () =>
                                                controller.select(mode))),
                                  if (controller.saving)
                                    const LinearProgressIndicator(minHeight: 2),
                                  if (controller.error != null) ...[
                                    Text(controller.error!,
                                        style: TextStyle(
                                            color: Theme.of(context)
                                                .colorScheme
                                                .error)),
                                    TextButton(
                                        onPressed: () =>
                                            controller.select(controller.mode),
                                        child: const Text('Thử lại')),
                                  ],
                                ]))))));
      });
}
