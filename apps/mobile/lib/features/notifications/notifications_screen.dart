import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/models/enums.dart';
import '../../core/models/feature_models.dart';
import '../../core/theme/freshly_tokens.dart';
import '../../core/widgets/freshly_widgets.dart';
import '../households/household_provider.dart';
import 'notifications_provider.dart';

/// In-app notifications inbox with read/unread tracking and preferences shortcut.
class NotificationsScreen extends ConsumerWidget {
  const NotificationsScreen({super.key});

  IconData _iconForType(NotificationType type) {
    switch (type) {
      case NotificationType.inventoryAttention:
      case NotificationType.expiryPriorityChanged:
        return Icons.schedule_outlined;
      case NotificationType.householdInvitation:
        return Icons.mail_outline;
      case NotificationType.scanCompleted:
        return Icons.document_scanner_outlined;
      case NotificationType.householdActivity:
        return Icons.group_outlined;
      case NotificationType.account:
        return Icons.person_outline;
      case NotificationType.system:
        return Icons.notifications_outlined;
    }
  }

  void _openTarget(BuildContext context, AppNotification notification) {
    final refType = notification.referenceType?.toLowerCase();
    final refId = notification.referenceId;
    if (refType == 'inventory_item' && refId != null && refId.isNotEmpty) {
      context.push('/inventory/$refId');
      return;
    }
    if (notification.notificationType == NotificationType.householdInvitation ||
        refType == 'household') {
      if (notification.householdId != null) {
        context.push('/households/${notification.householdId}');
      } else {
        context.push('/households');
      }
      return;
    }
    if (notification.notificationType == NotificationType.scanCompleted) {
      context.go('/scan');
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(notificationsProvider);
    final notifier = ref.read(notificationsProvider.notifier);
    final activeHousehold = ref.watch(householdProvider).activeHousehold;
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Notifications'),
            if (activeHousehold != null && state.scopeToActiveHousehold)
              Text(activeHousehold.name, style: textTheme.bodySmall),
          ],
        ),
        actions: [
          if (state.unreadCount > 0)
            TextButton(
              onPressed: state.isMutating
                  ? null
                  : () async {
                      final count = await notifier.markAllRead();
                      if (count != null && context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(
                              'Marked $count notification(s) as read.',
                            ),
                          ),
                        );
                      }
                    },
              child: const Text('Mark all read'),
            ),
          IconButton(
            icon: const Icon(Icons.tune_outlined),
            tooltip: 'Notification preferences',
            onPressed: () => context.push('/settings'),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: notifier.load,
        child: ListView(
          padding: const EdgeInsets.all(FreshlySpacing.s4),
          children: [
            const FreshlyDisclaimerNote(
              text:
                  'Notifications are consumption reminders and household updates — never food-safety verdicts.',
            ),
            const SizedBox(height: FreshlySpacing.s3),

            if (state.fromCache)
              Padding(
                padding: const EdgeInsets.only(bottom: FreshlySpacing.s3),
                child: FreshlyCard(
                  backgroundColor: FreshlyColors.warningSurface,
                  borderColor: FreshlyColors.warningBorder,
                  child: Text(
                    'Offline — showing cached notifications.',
                    style: textTheme.bodySmall?.copyWith(
                      color: FreshlyColors.warningText,
                    ),
                  ),
                ),
              ),

            if (state.errorMessage != null)
              Padding(
                padding: const EdgeInsets.only(bottom: FreshlySpacing.s3),
                child: FreshlyCard(
                  backgroundColor: FreshlyColors.errorSurface,
                  borderColor: FreshlyColors.errorBorder,
                  child: Text(
                    state.errorMessage!,
                    style: textTheme.bodySmall?.copyWith(
                      color: FreshlyColors.error,
                    ),
                  ),
                ),
              ),

            Wrap(
              spacing: FreshlySpacing.s2,
              runSpacing: FreshlySpacing.s2,
              children: [
                FilterChip(
                  label: const Text('Unread only'),
                  selected: state.unreadOnly,
                  onSelected: notifier.setUnreadOnly,
                ),
                if (activeHousehold != null)
                  FilterChip(
                    label: Text(activeHousehold.name),
                    selected: state.scopeToActiveHousehold,
                    onSelected: notifier.setScopeToActiveHousehold,
                  ),
              ],
            ),
            const SizedBox(height: FreshlySpacing.s4),

            if (state.isLoading && state.notifications.isEmpty)
              const Padding(
                padding: EdgeInsets.all(FreshlySpacing.s8),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (state.errorMessage != null && state.notifications.isEmpty)
              FreshlyErrorState(
                message: state.errorMessage!,
                onRetry: notifier.load,
              )
            else if (state.notifications.isEmpty)
              FreshlyEmptyState(
                icon: Icons.notifications_none_outlined,
                title: state.unreadOnly
                    ? 'No unread notifications'
                    : 'No notifications yet',
                message: state.unreadOnly
                    ? 'All caught up! Switch off "Unread only" to view past updates.'
                    : 'Expiry attention alerts, household invitations, and scan updates will appear here.',
                primaryLabel:
                    state.unreadOnly ? 'Show All Notifications' : null,
                onPrimary: state.unreadOnly
                    ? () => notifier.setUnreadOnly(false)
                    : null,
              )
            else
              ...state.notifications.map((n) {
                final isUnread = !n.isRead;
                return Padding(
                  padding: const EdgeInsets.only(bottom: FreshlySpacing.s3),
                  child: FreshlyCard(
                    borderColor: isUnread
                        ? FreshlyColors.primary
                        : FreshlyColors.border,
                    backgroundColor: isUnread
                        ? FreshlyColors.primaryLight
                        : FreshlyColors.surface,
                    onTap: () async {
                      if (isUnread) {
                        await notifier.markRead(n.id);
                      }
                      if (context.mounted) {
                        _openTarget(context, n);
                      }
                    },
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          width: 38,
                          height: 38,
                          decoration: BoxDecoration(
                            color: isUnread
                                ? FreshlyColors.surface
                                : FreshlyColors.surfaceMuted,
                            borderRadius: FreshlyRadii.controlSmRadius,
                          ),
                          child: Icon(
                            _iconForType(n.notificationType),
                            color: isUnread
                                ? FreshlyColors.primary
                                : FreshlyColors.textSecondary,
                            size: 20,
                          ),
                        ),
                        const SizedBox(width: FreshlySpacing.s3),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      n.title,
                                      style: textTheme.titleSmall?.copyWith(
                                        fontWeight: isUnread
                                            ? FontWeight.w700
                                            : FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                  if (isUnread)
                                    Container(
                                      width: 8,
                                      height: 8,
                                      margin: const EdgeInsets.only(
                                        left: FreshlySpacing.s2,
                                      ),
                                      decoration: const BoxDecoration(
                                        color: FreshlyColors.primary,
                                        shape: BoxShape.circle,
                                      ),
                                    ),
                                ],
                              ),
                              const SizedBox(height: 4),
                              Text(n.message, style: textTheme.bodyMedium),
                              const SizedBox(height: FreshlySpacing.s2),
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      '${n.notificationType.label} • ${FreshlyFormatters.formatDateTime(n.createdAt)}',
                                      style: textTheme.bodySmall,
                                    ),
                                  ),
                                  if (isUnread)
                                    TextButton(
                                      style: TextButton.styleFrom(
                                        visualDensity: VisualDensity.compact,
                                      ),
                                      onPressed: state.isMutating
                                          ? null
                                          : () => notifier.markRead(n.id),
                                      child: const Text('Mark read'),
                                    ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }),
          ],
        ),
      ),
    );
  }
}
