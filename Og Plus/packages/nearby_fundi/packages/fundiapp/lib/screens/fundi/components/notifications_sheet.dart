// lib/screens/fundi/components/notifications_sheet.dart

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../config/app_theme.dart';
import '../../../l10n/app_localizations.dart';
import '../../../providers/notification_provider.dart';
import 'fundi_ui_helpers.dart';

/// Dialog on wide screens, bottom sheet on phones.
/// [onSelect] is called AFTER the sheet/dialog has been closed.
void showFundiNotifications(
    BuildContext context, {
      required ValueChanged<Map<String, dynamic>> onSelect,
    }) {
  final theme = Theme.of(context);
  final isDark = theme.brightness == Brightness.dark;
  final isWide = MediaQuery.sizeOf(context).width >= 800;

  if (isWide) {
    showDialog<void>(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: const EdgeInsets.all(24),
        child: Container(
          width: 600,
          height: 700,
          decoration: BoxDecoration(
            color: isDark ? AppTheme.darkSurface : Colors.white,
            borderRadius: BorderRadius.circular(24),
          ),
          clipBehavior: Clip.antiAlias,
          child: _NotificationsSheet(
            controller: ScrollController(),
            showDragHandle: false,
            onClose: () => Navigator.of(ctx).pop(),
            onSelect: (notification) {
              Navigator.of(ctx).pop();
              onSelect(notification);
            },
          ),
        ),
      ),
    );
  } else {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      constraints: const BoxConstraints(maxWidth: 640),
      builder: (sheetCtx) {
        return DraggableScrollableSheet(
          initialChildSize: 0.85,
          minChildSize: 0.5,
          maxChildSize: 0.95,
          expand: false,
          builder: (_, scrollController) {
            return Container(
              decoration: BoxDecoration(
                color: isDark ? AppTheme.darkSurface : Colors.white,
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(30),
                ),
              ),
              child: _NotificationsSheet(
                controller: scrollController,
                showDragHandle: true,
                onClose: () => Navigator.of(sheetCtx).pop(),
                onSelect: (notification) {
                  Navigator.of(sheetCtx).pop();
                  onSelect(notification);
                },
              ),
            );
          },
        );
      },
    );
  }
}

// ================================================================
// SHEET
// ================================================================

class _NotificationsSheet extends StatelessWidget {
  final ScrollController controller;
  final ValueChanged<Map<String, dynamic>> onSelect;
  final bool showDragHandle;
  final VoidCallback onClose;

  const _NotificationsSheet({
    required this.controller,
    required this.onSelect,
    this.showDragHandle = true,
    required this.onClose,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context)!;
    final isDark = theme.brightness == Brightness.dark;

    return Column(
      children: [
        if (showDragHandle) ...[
          const SizedBox(height: 12),
          Container(
            width: 44,
            height: 4,
            decoration: BoxDecoration(
              color: theme.dividerColor,
              borderRadius: BorderRadius.circular(5),
            ),
          ),
          const SizedBox(height: 16),
        ] else
          const SizedBox(height: 16),

        // ── Header ──
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Consumer<NotificationProvider>(
            builder: (context, provider, _) {
              final unread = provider.unreadCount;
              return Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: AppTheme.secondary.withValues(alpha: 0.18),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Icon(
                      Icons.notifications_active_rounded,
                      color: isDark ? AppTheme.secondary : AppTheme.primary,
                      size: 24,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Flexible(
                              child: Text(
                                l10n.notifications,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  inherit: true,
                                  fontSize: 21,
                                  fontWeight: FontWeight.w800,
                                  color: fundiInk(isDark),
                                ),
                              ),
                            ),
                            if (unread > 0) ...[
                              const SizedBox(width: 8),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 8, vertical: 3),
                                decoration: BoxDecoration(
                                  color: AppTheme.secondary,
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Text(
                                  unread > 99 ? '99+' : '$unread',
                                  style: const TextStyle(
                                    inherit: true,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w800,
                                    color: AppTheme.primary,
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                        const SizedBox(height: 2),
                        Text(
                          l10n.homeNotificationsSubtitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            inherit: true,
                            fontSize: 12.5,
                            color: isDark
                                ? AppTheme.darkTextSecondary
                                : AppTheme.greyText,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (unread > 0)
                    TextButton.icon(
                      onPressed: provider.markAllAsRead,
                      icon: const Icon(Icons.done_all_rounded, size: 18),
                      style: TextButton.styleFrom(
                        foregroundColor: fundiInk(isDark),
                        backgroundColor:
                        AppTheme.primary.withValues(alpha: 0.08),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      label: Text(
                        l10n.markAllAsRead,
                        style: const TextStyle(
                          inherit: true,
                          fontWeight: FontWeight.w700,
                          fontSize: 12.5,
                        ),
                      ),
                    ),
                  if (!showDragHandle)
                    IconButton(
                      onPressed: onClose,
                      icon: Icon(
                        Icons.close_rounded,
                        color: fundiInk(isDark),
                      ),
                    ),
                ],
              );
            },
          ),
        ),
        const SizedBox(height: 10),

        // ── List ──
        Expanded(
          child: Consumer<NotificationProvider>(
            builder: (context, provider, _) {
              if (provider.isLoading && provider.notifications.isEmpty) {
                return const Center(
                  child: CircularProgressIndicator(color: AppTheme.primary),
                );
              }

              if (provider.notifications.isEmpty) {
                return RefreshIndicator(
                  color: AppTheme.primary,
                  onRefresh: () => provider.loadNotifications(silent: true),
                  child: ListView(
                    controller: controller,
                    physics: const AlwaysScrollableScrollPhysics(),
                    children: [
                      SizedBox(
                        height: 350,
                        child: Center(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(
                                width: 88,
                                height: 88,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: AppTheme.secondary
                                      .withValues(alpha: 0.14),
                                ),
                                child: Icon(
                                  Icons.notifications_off_outlined,
                                  size: 40,
                                  color: theme.hintColor,
                                ),
                              ),
                              const SizedBox(height: 16),
                              Text(
                                l10n.noNotificationsYet,
                                style: TextStyle(
                                  inherit: true,
                                  color: theme.hintColor,
                                  fontWeight: FontWeight.w600,
                                  fontSize: 16,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Padding(
                                padding:
                                const EdgeInsets.symmetric(horizontal: 40),
                                child: Text(
                                  l10n.homeNotificationsEmptyHint,
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    inherit: true,
                                    color:
                                    theme.hintColor.withValues(alpha: 0.7),
                                    fontSize: 13,
                                    height: 1.4,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              }

              return RefreshIndicator(
                color: AppTheme.primary,
                onRefresh: () => provider.loadNotifications(silent: true),
                child: ListView.separated(
                  controller: controller,
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                  itemCount: provider.notifications.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 10),
                  itemBuilder: (context, index) {
                    final notification = provider.notifications[index];
                    return _NotificationTile(
                      notification: notification,
                      onTap: () => onSelect(notification),
                    );
                  },
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

// ================================================================
// TILE
// ================================================================

class _NotificationTile extends StatelessWidget {
  final Map<String, dynamic> notification;
  final VoidCallback onTap;

  const _NotificationTile({
    required this.notification,
    required this.onTap,
  });

  Color _typeColor(String type, bool isDark) {
    switch (type) {
      case 'request_accepted':
      case 'request_completed':
        return AppTheme.success;
      case 'request_rejected':
      case 'request_cancelled':
        return AppTheme.error;
      case 'new_request':
        return AppTheme.warning;
      default:
        return isDark ? AppTheme.secondary : AppTheme.primary;
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final provider = context.read<NotificationProvider>();

    final isRead = provider.isNotificationRead(notification);
    final type = notification['type']?.toString() ?? '';
    final color = _typeColor(type, isDark);
    final time = fundiRelativeTime(context, notification['created_at']);
    final body = notification['body']?.toString() ?? '';
    final muted = isDark ? AppTheme.darkTextSecondary : AppTheme.greyText;

    return Material(
      color: isRead
          ? (isDark ? AppTheme.darkSurface : Colors.white)
          : (isDark
          ? AppTheme.secondary.withValues(alpha: 0.08)
          : AppTheme.secondary.withValues(alpha: 0.10)),
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: isRead
                  ? (isDark
                  ? AppTheme.darkBorder
                  : AppTheme.borderLight.withValues(alpha: 0.35))
                  : AppTheme.secondary.withValues(alpha: 0.6),
              width: 1.2,
            ),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.13),
                  borderRadius: BorderRadius.circular(13),
                ),
                child: Icon(provider.getNotificationIcon(type),
                    color: color, size: 21),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            notification['title']?.toString() ??
                                AppLocalizations.of(context)!
                                    .homeNotificationFallback,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              inherit: true,
                              fontWeight:
                              isRead ? FontWeight.w600 : FontWeight.w800,
                              fontSize: 14,
                              color: fundiInk(isDark),
                            ),
                          ),
                        ),
                        if (!isRead)
                          Container(
                            width: 9,
                            height: 9,
                            margin: const EdgeInsets.only(left: 8),
                            decoration: const BoxDecoration(
                              color: AppTheme.secondary,
                              shape: BoxShape.circle,
                            ),
                          ),
                      ],
                    ),
                    if (body.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        body,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          inherit: true,
                          fontSize: 13,
                          height: 1.35,
                          color: muted,
                        ),
                      ),
                    ],
                    if (time.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.schedule_rounded, size: 13, color: muted),
                          const SizedBox(width: 4),
                          Text(
                            time,
                            style: TextStyle(
                              inherit: true,
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                              color: muted,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}