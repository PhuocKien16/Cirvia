import 'package:flutter/material.dart';
import '../controllers/friends_controller.dart';

class FriendsCountButton extends StatelessWidget {
  final FriendsController controller;
  const FriendsCountButton({super.key, required this.controller});
  @override
  Widget build(BuildContext context) => ListenableBuilder(
      listenable: controller,
      builder: (context, _) =>
          Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            OutlinedButton.icon(
              onPressed: () async {
                await Navigator.of(context).pushNamed('/friends');
                if (context.mounted) await controller.loadCount();
              },
              icon: const Icon(Icons.people_outline),
              label: Text(controller.totalFriends == null
                  ? 'Bạn bè'
                  : 'Bạn bè (${controller.totalFriends})'),
            ),
            if (controller.countLoading)
              const SizedBox(width: 96, child: LinearProgressIndicator()),
            if (controller.countError != null)
              TextButton(
                  onPressed: controller.loadCount,
                  child: const Text('Thử lại số bạn bè')),
          ]));
}
