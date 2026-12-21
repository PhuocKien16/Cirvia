import 'package:flutter/material.dart';
import '../controllers/content_workflow_controller.dart';

class ContentInboxSection extends StatelessWidget {
  final ContentInboxController controller;
  const ContentInboxSection({super.key, required this.controller});
  @override
  Widget build(BuildContext context) => ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final c = controller;
        return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (c.countError != null)
                TextButton(onPressed: c.loadCount, child: Text(c.countError!)),
              if (c.activityLoading) const LinearProgressIndicator(),
              if (c.activityError != null)
                TextButton(
                    onPressed: () => c.refreshActivity(),
                    child: Text(c.activityError!)),
              for (final a in c.activities)
                Card(
                    child: ListTile(
                        leading: Icon(
                            a.unread
                                ? Icons.notifications_active_outlined
                                : Icons.notifications_none_outlined,
                            color: Theme.of(context).colorScheme.primary),
                        title: Text(a.message),
                        subtitle: Text('${a.createdAt.toLocal()}'),
                        onTap: () async {
                          final post = await c.openActivity(a);
                          if (post != null && context.mounted) {
                            await Navigator.of(context)
                                .pushNamed('/post-detail', arguments: (
                              post: post,
                              showComments: a.commentId != null
                            ));
                          }
                        })),
              if (c.activityHasMore)
                TextButton(
                    onPressed: c.activityLoading
                        ? null
                        : () => c.refreshActivity(next: true),
                    child: const Text('Xem thêm tương tác')),
              if (c.items.isNotEmpty)
                Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Text('Nội dung & khiếu nại',
                        style: Theme.of(context).textTheme.titleMedium)),
              if (c.loading) const LinearProgressIndicator(),
              if (c.error != null)
                TextButton(onPressed: () => c.refresh(), child: Text(c.error!)),
              for (final n in c.items)
                Card(
                    child: ListTile(
                        leading: Icon(
                            n.unread
                                ? Icons.mark_email_unread_outlined
                                : Icons.policy_outlined,
                            color: Theme.of(context).colorScheme.primary),
                        title: Text(n.message),
                        subtitle: Text('${n.createdAt.toLocal()}'),
                        onTap: () async {
                          if (await c.read(n.id) && context.mounted) {
                            await Navigator.of(context).pushNamed(
                                '/content-decision',
                                arguments: n.decisionId);
                          }
                        })),
              if (c.hasMore)
                TextButton(
                    onPressed: c.more ? null : () => c.refresh(next: true),
                    child: Text(
                        c.more ? 'Đang tải…' : 'Xem thêm thông báo nội dung')),
            ]);
      });
}
