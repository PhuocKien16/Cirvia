import 'package:flutter/material.dart';
import '../theme/community_theme.dart';

class CirviaWordmark extends StatelessWidget {
  const CirviaWordmark({super.key});

  @override
  Widget build(BuildContext context) => Semantics(
        label: 'Cirvia',
        image: true,
        excludeSemantics: true,
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Image.asset('assets/branding/cirvia_logo.png',
              key: const ValueKey('cirvia-official-logo'),
              height: 36,
              fit: BoxFit.contain,
              filterQuality: FilterQuality.medium),
          const SizedBox(width: 1),
          Text('irvia',
              style: TextStyle(
                  color: CommunityTheme.of(context).primaryColor,
                  fontSize: 29,
                  height: 1,
                  letterSpacing: -.8,
                  fontWeight: FontWeight.w800)),
        ]),
      );
}
