import 'package:flutter/material.dart';
import 'push_controller.dart';
import '../domain/push_models.dart';

class PushSettingsTile extends StatelessWidget {
  final PushController controller;
  const PushSettingsTile({super.key, required this.controller});
  @override
  Widget build(BuildContext context) => ListenableBuilder(
      listenable: controller,
      builder: (context, _) => Column(children: [
            SwitchListTile(
                secondary: const Icon(Icons.notifications_outlined),
                title: const Text('Thông báo đẩy'),
                subtitle: Text(controller.status),
                value: controller.optedIn &&
                    controller.configured &&
                    controller.systemPermission == PushPermission.granted,
                onChanged: controller.busy ? null : controller.setEnabled),
            if (controller.configured)
              Align(
                  alignment: Alignment.centerRight,
                  child: TextButton(
                      onPressed:
                          controller.busy ? null : controller.synchronize,
                      child: const Text('Đồng bộ lại'))),
          ]));
}
