// lib/screens/fundi/components/home_hero_card.dart

import 'package:flutter/material.dart';

import '../../../config/app_theme.dart';

/// Welcome card: greeting, name, pending-requests chip, unread-chat chip.
class HomeHeroCard extends StatelessWidget {
  final String name;
  final String initial;
  final String greeting;
  final String? pendingText;
  final int unreadChats;
  final VoidCallback onChatTap;
  final VoidCallback onPendingTap;
  final bool isTablet;

  const HomeHeroCard({
    super.key,
    required this.name,
    required this.initial,
    required this.greeting,
    required this.pendingText,
    required this.unreadChats,
    required this.onChatTap,
    required this.onPendingTap,
    required this.isTablet,
  });

  Widget _chip(
      String text, {
        bool filled = false,
        IconData? icon,
        VoidCallback? onTap,
      }) {
    final fg = filled ? AppTheme.primary : Colors.white;
    return Material(
      color: filled ? AppTheme.secondary : Colors.white.withValues(alpha: 0.18),
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[
                Icon(icon, size: 14, color: fg),
                const SizedBox(width: 5),
              ],
              Text(
                text,
                style: TextStyle(
                  inherit: true,
                  color: fg,
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final compact = MediaQuery.sizeOf(context).width < 360;

    return Container(
      width: double.infinity,
      clipBehavior: Clip.antiAlias,
      padding: EdgeInsets.all(
        isTablet
            ? 24
            : compact
            ? 14
            : 20,
      ),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [AppTheme.primary, AppTheme.primaryDark],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(28),
        boxShadow: [
          BoxShadow(
            color: AppTheme.primary.withValues(alpha: 0.35),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Stack(
        // Let the decorative circles reach the card edge; the outer
        // Container clips them to the rounded shape.
        clipBehavior: Clip.none,
        children: [
          Positioned(
            right: -40,
            top: -50,
            child: Container(
              width: 150,
              height: 150,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [
                    AppTheme.secondary.withValues(alpha: 0.28),
                    AppTheme.secondary.withValues(alpha: 0),
                  ],
                ),
              ),
            ),
          ),
          Positioned(
            right: 14,
            bottom: -34,
            child: Container(
              width: 96,
              height: 96,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                  color: Colors.white.withValues(alpha: 0.10),
                  width: 1.4,
                ),
              ),
            ),
          ),
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(3),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: AppTheme.secondary, width: 2),
                ),
                child: CircleAvatar(
                  radius: isTablet
                      ? 34
                      : compact
                      ? 24
                      : 29,
                  backgroundColor: Colors.white,
                  child: Text(
                    initial,
                    style: TextStyle(
                      inherit: true,
                      color: AppTheme.primary,
                      fontSize: isTablet ? 28 : 24,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      greeting,
                      style: TextStyle(
                        inherit: true,
                        color: Colors.white.withValues(alpha: 0.80),
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        inherit: true,
                        color: Colors.white,
                        fontSize: compact ? 17 : 20,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.4,
                      ),
                    ),
                    if (pendingText != null || unreadChats > 0) ...[
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        children: [
                          if (pendingText != null)
                            _chip(
                              pendingText!,
                              filled: true,
                              onTap: onPendingTap,
                            ),
                          if (unreadChats > 0)
                            _chip(
                              unreadChats > 99 ? '99+' : '$unreadChats',
                              icon: Icons.chat_bubble_rounded,
                              onTap: onChatTap,
                            ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}