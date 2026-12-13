// lib/screens/fundi/components/section_title.dart

import 'package:flutter/material.dart';

import '../../../config/app_theme.dart';
import 'fundi_ui_helpers.dart';

/// Small section heading with the yellow accent bar.
class SectionTitle extends StatelessWidget {
  final String title;
  final int? count;

  const SectionTitle({super.key, required this.title, this.count});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final ink = fundiInk(isDark);

    return Row(
      children: [
        Container(
          width: 4,
          height: 22,
          decoration: BoxDecoration(
            color: AppTheme.secondary,
            borderRadius: BorderRadius.circular(4),
          ),
        ),
        const SizedBox(width: 10),
        Flexible(
          child: Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 19,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.4,
              color: ink,
            ),
          ),
        ),
      ],
    );
  }
}