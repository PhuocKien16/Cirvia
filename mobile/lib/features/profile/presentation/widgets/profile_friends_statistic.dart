import 'package:flutter/material.dart';
import '../../../../shared/theme/cirvia_icons.dart';
import 'profile_statistic_tile.dart';

class ProfileFriendsStatistic extends StatelessWidget {
  final int? count;
  final bool restricted;
  final VoidCallback? onTap;
  const ProfileFriendsStatistic(
      {super.key, this.count, this.restricted = false, this.onTap});

  @override
  Widget build(BuildContext context) => ProfileStatisticTile(
      value: restricted ? 'Chỉ bạn bè' : count?.toString() ?? '—',
      label: 'Bạn bè',
      icon: CirviaIcons.friends,
      restricted: restricted,
      onTap: restricted || count == null ? null : onTap);
}
