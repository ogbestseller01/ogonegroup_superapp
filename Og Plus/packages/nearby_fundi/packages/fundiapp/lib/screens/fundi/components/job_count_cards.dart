// lib/screens/fundi/components/job_count_cards.dart

import 'package:flutter/material.dart';

import '../../../config/app_theme.dart';
import '../../../widgets/work_status_widgets.dart';
import 'fundi_ui_helpers.dart';

/// Row of job counters. Tapping one filters the list below.
class JobCountCards extends StatelessWidget {
  final List<String> filters;
  final Map<String, int> counts;
  final Map<String, String> labels;
  final String selected;
  final ValueChanged<String> onSelected;

  const JobCountCards({
    super.key,
    required this.filters,
    required this.counts,
    required this.labels,
    required this.selected,
    required this.onSelected,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final allColor = isDark ? AppTheme.secondary : AppTheme.primary;

    return Row(
      children: [
        for (var i = 0; i < filters.length; i++) ...[
          if (i > 0) const SizedBox(width: 8),
          Expanded(
            child: _CountCard(
              value: counts[filters[i]] ?? 0,
              label: labels[filters[i]] ?? filters[i],
              color: filters[i] == 'all'
                  ? allColor
                  : workStatusColor(filters[i]),
              selected: selected == filters[i],
              isDark: isDark,
              onTap: () => onSelected(filters[i]),
            ),
          ),
        ],
      ],
    );
  }
}

class _CountCard extends StatelessWidget {
  final int value;
  final String label;
  final Color color;
  final bool selected;
  final bool isDark;
  final VoidCallback onTap;

  const _CountCard({
    required this.value,
    required this.label,
    required this.color,
    required this.selected,
    required this.isDark,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final muted = isDark ? AppTheme.darkTextSecondary : AppTheme.greyText;

    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Ink(
          padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 6),
          decoration: BoxDecoration(
            color: selected
                ? color.withValues(alpha: isDark ? 0.18 : 0.10)
                : (isDark ? AppTheme.darkSurface : Colors.white),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: selected
                  ? color
                  : (isDark
                  ? AppTheme.darkBorder
                  : AppTheme.borderLight.withValues(alpha: 0.35)),
              width: selected ? 1.6 : 1,
            ),
          ),
          child: Column(
            children: [
              Text(
                '$value',
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                  color: fundiInk(isDark),
                  height: 1.0,
                ),
              ),
              const SizedBox(height: 6),
              SizedBox(
                width: double.infinity,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    label,
                    maxLines: 1,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: selected ? color : muted,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}