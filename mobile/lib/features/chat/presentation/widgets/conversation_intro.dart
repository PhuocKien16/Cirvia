import 'package:flutter/material.dart';
import '../../../../shared/theme/community_theme.dart';
import '../../../../shared/widgets/profile_avatar.dart';

/// Messenger-inspired conversation introduction rendered at the true beginning
/// of a chat history. Uses only verified recipient data and zero decorative cards.
class ConversationIntro extends StatelessWidget {
  final String displayName;
  final String? avatarId;
  final String? relationshipLabel;
  final bool isEmpty;
  final VoidCallback? onViewProfile;

  const ConversationIntro({
    super.key,
    required this.displayName,
    this.avatarId,
    this.relationshipLabel,
    this.isEmpty = false,
    this.onViewProfile,
  });

  @override
  Widget build(BuildContext context) {
    final colors = CommunityTheme.of(context);
    return Padding(
      key: const ValueKey('conversation-intro'),
      padding: EdgeInsets.fromLTRB(24, 28, 24, isEmpty ? 24 : 16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          ProfileAvatar(
            displayName: displayName,
            avatarId: avatarId,
            backgroundColor: colors.primarySoft,
            foregroundColor: colors.primaryColor,
            radius: 46,
          ),
          const SizedBox(height: 14),
          Text(
            displayName,
            key: const ValueKey('conversation-intro-name'),
            textAlign: TextAlign.center,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 21,
              height: 1.25,
              letterSpacing: -0.3,
              fontWeight: FontWeight.w700,
              color: colors.textPrimaryColor,
            ),
          ),
          if (relationshipLabel != null && relationshipLabel!.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              relationshipLabel!,
              key: const ValueKey('conversation-intro-relationship'),
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 13.5,
                height: 1.35,
                color: colors.textSecondaryColor,
              ),
            ),
          ],
          if (onViewProfile != null) ...[
            const SizedBox(height: 14),
            FilledButton.tonal(
              key: const ValueKey('conversation-intro-profile-button'),
              style: FilledButton.styleFrom(
                backgroundColor: colors.elevatedSurfaceColor,
                foregroundColor: colors.textPrimaryColor,
                elevation: 0,
                minimumSize: const Size(0, 40),
                padding:
                    const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(999),
                ),
                textStyle: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
              ),
              onPressed: onViewProfile,
              child: const Text('Xem trang cá nhân'),
            ),
          ],
          if (isEmpty) ...[
            const SizedBox(height: 18),
            Text(
              'Hãy gửi lời chào để bắt đầu cuộc trò chuyện.',
              key: const ValueKey('conversation-intro-empty-hint'),
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 13.5,
                height: 1.45,
                color: colors.textSecondaryColor,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
