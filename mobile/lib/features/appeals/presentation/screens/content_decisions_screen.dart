import 'package:flutter/material.dart';
import '../../../../shared/widgets/community_page.dart';
import '../controllers/content_workflow_controller.dart';
import '../../domain/content_workflow.dart';

class ContentDecisionsScreen extends StatefulWidget {
  final OwnerDecisionController controller;
  final int? decisionId;
  const ContentDecisionsScreen(
      {super.key, required this.controller, this.decisionId});
  @override
  State<ContentDecisionsScreen> createState() => _ContentDecisionsScreenState();
}

class _ContentDecisionsScreenState extends State<ContentDecisionsScreen> {
  final reason = TextEditingController();
  @override
  void initState() {
    super.initState();
    widget.controller.load(id: widget.decisionId);
  }

  @override
  void dispose() {
    reason.dispose();
    widget.controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => CommunityPage(
      builder: (context) => ListenableBuilder(
          listenable: widget.controller,
          builder: (context, _) {
            final c = widget.controller, d = c.selected, a = c.appeal;
            return Scaffold(
                appBar: AppBar(
                    title: Text(widget.decisionId == null
                        ? 'Nội dung & khiếu nại'
                        : 'Quyết định kiểm duyệt')),
                body: RefreshIndicator(
                    onRefresh: () => c.load(id: widget.decisionId),
                    child: ListView(
                        padding: const EdgeInsets.all(16),
                        physics: const AlwaysScrollableScrollPhysics(),
                        children: [
                          if (c.loading) const LinearProgressIndicator(),
                          if (c.error != null)
                            Column(children: [
                              Text(c.error!,
                                  style: TextStyle(
                                      color:
                                          Theme.of(context).colorScheme.error)),
                              TextButton(
                                  onPressed: c.loading
                                      ? null
                                      : () => c.load(id: widget.decisionId),
                                  child: const Text('Thử tải lại'))
                            ]),
                          if (widget.decisionId == null) ...[
                            if (!c.loading &&
                                c.error == null &&
                                c.items.isEmpty)
                              const Padding(
                                  padding: EdgeInsets.all(32),
                                  child: Text(
                                      'Chưa có quyết định kiểm duyệt cho nội dung của bạn.')),
                            for (final item in c.items)
                              Padding(
                                  padding: const EdgeInsets.only(bottom: 8),
                                  child: Card(
                                      child: ListTile(
                                          leading:
                                              const Icon(Icons.policy_outlined),
                                          title: Text(
                                              '${item.targetType == 'POST' ? 'Bài viết' : 'Bình luận'} #${item.targetId}'),
                                          subtitle: Text(item.reason,
                                              maxLines: 3,
                                              overflow: TextOverflow.ellipsis),
                                          trailing:
                                              const Icon(Icons.chevron_right),
                                          onTap: () => Navigator.of(context)
                                              .pushNamed('/content-decision',
                                                  arguments: item.id)))),
                            if (c.hasMore)
                              TextButton(
                                  onPressed: c.loading
                                      ? null
                                      : () => c.load(next: true),
                                  child: const Text('Xem thêm')),
                          ],
                          if (d != null) ...[
                            Text(
                                '${d.targetType == 'POST' ? 'Bài viết' : 'Bình luận'} #${d.targetId}',
                                style: Theme.of(context).textTheme.titleLarge),
                            const SizedBox(height: 12),
                            Text('Trạng thái hiện tại: ${d.visibility}'),
                            const SizedBox(height: 12),
                            Text(d.reason),
                            const SizedBox(height: 16),
                            Card(
                                child: Padding(
                                    padding: const EdgeInsets.all(16),
                                    child: SelectableText(d.text ??
                                        'Nội dung đã xóa hoặc không còn khả dụng.'))),
                            for (final url in d.images)
                              Padding(
                                  padding:
                                      const EdgeInsets.symmetric(vertical: 8),
                                  child: c.images[url] == null
                                      ? const Text(
                                          'Ảnh chưa tải được hoặc không còn khả dụng.')
                                      : Image.memory(c.images[url]!,
                                          fit: BoxFit.contain,
                                          gaplessPlayback: false)),
                            if (a != null) ...[
                              const SizedBox(height: 16),
                              Text(
                                  'Khiếu nại #${a.id} · ${appealStatusLabel(a.status)}',
                                  style:
                                      Theme.of(context).textTheme.titleMedium),
                              Text(a.reason),
                              if (a.reviewReason != null)
                                Padding(
                                    padding: const EdgeInsets.only(top: 12),
                                    child: Text('Kết quả: ${a.reviewReason}'))
                            ],
                            if (d.canAppeal && a == null) ...[
                              const SizedBox(height: 24),
                              const Text(
                                  'Bạn có thể yêu cầu Admin xem xét lại quyết định này.'),
                              const SizedBox(height: 12),
                              TextField(
                                  controller: reason,
                                  maxLength: 1000,
                                  minLines: 3,
                                  maxLines: 6,
                                  enabled: !c.loading,
                                  decoration: const InputDecoration(
                                      labelText: 'Lý do khiếu nại',
                                      hintText:
                                          'Giải thích ngữ cảnh và lý do cần xem xét lại')),
                              FilledButton(
                                  onPressed: c.loading
                                      ? null
                                      : () => c.submit(reason.text),
                                  child: const Text('Gửi khiếu nại'))
                            ],
                          ]
                        ])));
          }));
}
