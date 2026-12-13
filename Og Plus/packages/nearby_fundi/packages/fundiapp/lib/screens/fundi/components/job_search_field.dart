// lib/screens/fundi/components/job_search_field.dart

import 'package:flutter/material.dart';

import '../../../config/app_theme.dart';
import '../../../l10n/app_localizations.dart';
import 'fundi_ui_helpers.dart';

class JobSearchField extends StatelessWidget {
  final TextEditingController controller;
  final ValueChanged<String> onChanged;
  final VoidCallback onClear;

  const JobSearchField({
    super.key,
    required this.controller,
    required this.onChanged,
    required this.onClear,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final accent = isDark ? AppTheme.secondary : AppTheme.primary;
    final muted = isDark ? AppTheme.darkTextSecondary : AppTheme.greyText;

    return Container(
      decoration: BoxDecoration(
        color: isDark ? AppTheme.darkSurface : Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: isDark
              ? AppTheme.darkBorder
              : AppTheme.borderLight.withValues(alpha: 0.35),
        ),
      ),
      child: TextField(
        controller: controller,
        onChanged: onChanged,
        textInputAction: TextInputAction.search,
        cursorColor: accent,
        style: TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w600,
          color: fundiInk(isDark),
        ),
        decoration: InputDecoration(
          hintText: l10n.searchJobsHint,
          hintStyle: TextStyle(fontSize: 13.5, color: muted),
          prefixIcon: Icon(Icons.search_rounded, color: accent),
          suffixIcon: ValueListenableBuilder<TextEditingValue>(
            valueListenable: controller,
            builder: (_, value, __) => value.text.isEmpty
                ? const SizedBox.shrink()
                : IconButton(
              icon: Icon(Icons.clear_rounded, color: muted),
              onPressed: onClear,
            ),
          ),
          filled: false,
          border: InputBorder.none,
          enabledBorder: InputBorder.none,
          focusedBorder: InputBorder.none,
          contentPadding:
          const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
        ),
      ),
    );
  }
}