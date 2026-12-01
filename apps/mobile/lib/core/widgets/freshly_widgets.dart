import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../models/enums.dart';
import '../sync/sync_service.dart';
import '../theme/freshly_tokens.dart';

/// Accessible expiry/freshness priority badge pairing icon + color + label.
class FreshlyStatusBadge extends StatelessWidget {
  const FreshlyStatusBadge({
    super.key,
    required this.statusCode,
    this.compact = false,
  });

  final String? statusCode;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final style = StatusBadgeStyle.fromCode(statusCode);
    return Semantics(
      label: 'Priority: ${style.label}',
      child: Container(
        padding: EdgeInsets.symmetric(
          horizontal: compact ? FreshlySpacing.s2 : FreshlySpacing.s3,
          vertical: compact ? 3 : 5,
        ),
        decoration: BoxDecoration(
          color: style.backgroundColor,
          borderRadius: FreshlyRadii.controlSmRadius,
          border: Border.all(
            color: style.borderColor,
            width: FreshlyElevation.borderWidth,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              style.icon,
              size: compact ? 14 : 16,
              color: style.foregroundColor,
            ),
            const SizedBox(width: FreshlySpacing.s1),
            Text(
              style.label,
              style: TextStyle(
                fontFamily: FreshlyTypography.bodyFont,
                fontFamilyFallback: FreshlyTypography.bodyFallback,
                fontSize: compact ? 11 : 12,
                fontWeight: FontWeight.w600,
                color: style.foregroundColor,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Surface card following Botanical Intelligence tokens.
class FreshlyCard extends StatelessWidget {
  const FreshlyCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(FreshlySpacing.s4),
    this.onTap,
    this.backgroundColor = FreshlyColors.surface,
    this.borderColor = FreshlyColors.border,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;
  final Color backgroundColor;
  final Color borderColor;

  @override
  Widget build(BuildContext context) {
    final content = Container(
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: FreshlyRadii.cardRadius,
        border: Border.all(
          color: borderColor,
          width: FreshlyElevation.borderWidth,
        ),
        boxShadow: FreshlyElevation.cardShadow,
      ),
      child: Padding(padding: padding, child: child),
    );

    if (onTap == null) return content;

    return Material(
      color: Colors.transparent,
      borderRadius: FreshlyRadii.cardRadius,
      child: InkWell(
        onTap: onTap,
        borderRadius: FreshlyRadii.cardRadius,
        child: content,
      ),
    );
  }
}

/// Section header with optional trailing action.
class FreshlySectionHeader extends StatelessWidget {
  const FreshlySectionHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.actionLabel,
    this.onAction,
  });

  final String title;
  final String? subtitle;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: textTheme.titleMedium),
              if (subtitle != null && subtitle!.isNotEmpty) ...[
                const SizedBox(height: 2),
                Text(subtitle!, style: textTheme.bodySmall),
              ],
            ],
          ),
        ),
        if (actionLabel != null && onAction != null)
          TextButton(
            onPressed: onAction,
            child: Text(actionLabel!),
          ),
      ],
    );
  }
}

/// Persistent sync & offline cache status banner.
class FreshlySyncBanner extends StatelessWidget {
  const FreshlySyncBanner({
    super.key,
    required this.syncState,
    this.fromCache = false,
    this.onSyncNow,
    this.onInspectQueue,
  });

  final SyncStateSnapshot syncState;
  final bool fromCache;
  final VoidCallback? onSyncNow;
  final VoidCallback? onInspectQueue;

  @override
  Widget build(BuildContext context) {
    final status = syncState.displayStatus;
    final hasQueueAttention = syncState.totalAttentionCount > 0;

    if (status == SyncConnectivityStatus.online && !fromCache) {
      return const SizedBox.shrink();
    }

    late final Color bg;
    late final Color border;
    late final Color fg;
    late final IconData icon;
    late final String title;
    late final String message;

    switch (status) {
      case SyncConnectivityStatus.syncing:
        bg = FreshlyColors.infoSurface;
        border = FreshlyColors.infoBorder;
        fg = FreshlyColors.info;
        icon = Icons.sync;
        title = 'Synchronizing changes...';
        message = syncState.pendingCount > 0
            ? '${syncState.pendingCount} pending change(s) syncing with Freshly.'
            : 'Refreshing household records.';
      case SyncConnectivityStatus.conflict:
        bg = FreshlyColors.errorSurface;
        border = FreshlyColors.errorBorder;
        fg = FreshlyColors.error;
        icon = Icons.warning_amber_rounded;
        title = 'Sync conflict needs review';
        message =
            '${syncState.conflictCount} offline change(s) conflicted with newer server updates.';
      case SyncConnectivityStatus.failed:
        bg = FreshlyColors.errorSurface;
        border = FreshlyColors.errorBorder;
        fg = FreshlyColors.error;
        icon = Icons.error_outline;
        title = 'Some changes failed to sync';
        message =
            '${syncState.failedCount} queued operation(s) can be retried in the sync queue.';
      case SyncConnectivityStatus.offline:
        bg = FreshlyColors.warningSurface;
        border = FreshlyColors.warningBorder;
        fg = FreshlyColors.warningText;
        icon = Icons.cloud_off_outlined;
        title = 'Offline mode — showing cached data';
        message = hasQueueAttention
            ? '${syncState.pendingCount} change(s) queued locally and will sync once online.'
            : 'You can browse cached inventory and queue updates offline.';
      case SyncConnectivityStatus.pending:
        bg = FreshlyColors.warningSurface;
        border = FreshlyColors.warningBorder;
        fg = FreshlyColors.warningText;
        icon = Icons.schedule_send_outlined;
        title = '${syncState.pendingCount} change(s) queued for sync';
        message = 'Tap Sync Now to send pending updates to your household.';
      case SyncConnectivityStatus.online:
        bg = FreshlyColors.infoSurface;
        border = FreshlyColors.infoBorder;
        fg = FreshlyColors.info;
        icon = Icons.storage_outlined;
        title = 'Showing cached snapshot';
        message = 'Server was unreachable during last refresh.';
    }

    return Container(
      margin: const EdgeInsets.only(bottom: FreshlySpacing.s3),
      padding: const EdgeInsets.all(FreshlySpacing.s3),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: FreshlyRadii.cardRadius,
        border: Border.all(color: border, width: FreshlyElevation.borderWidth),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: fg, size: 20),
          const SizedBox(width: FreshlySpacing.s3),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 13,
                    color: fg,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  message,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: FreshlyColors.textPrimary,
                      ),
                ),
                if (onSyncNow != null || onInspectQueue != null) ...[
                  const SizedBox(height: FreshlySpacing.s2),
                  Wrap(
                    spacing: FreshlySpacing.s2,
                    children: [
                      if (onSyncNow != null &&
                          status != SyncConnectivityStatus.syncing)
                        TextButton(
                          onPressed: onSyncNow,
                          style: TextButton.styleFrom(
                            visualDensity: VisualDensity.compact,
                            padding: const EdgeInsets.symmetric(
                              horizontal: FreshlySpacing.s2,
                            ),
                          ),
                          child: const Text('Sync Now'),
                        ),
                      if (onInspectQueue != null && hasQueueAttention)
                        TextButton(
                          onPressed: onInspectQueue,
                          style: TextButton.styleFrom(
                            visualDensity: VisualDensity.compact,
                            padding: const EdgeInsets.symmetric(
                              horizontal: FreshlySpacing.s2,
                            ),
                          ),
                          child: const Text('Inspect Queue'),
                        ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Non-intrusive trust & food-safety boundary disclaimer banner.
class FreshlyDisclaimerNote extends StatelessWidget {
  const FreshlyDisclaimerNote({
    super.key,
    this.text =
        'Freshly provides consumption decision support signals, not a food safety certification. Always inspect food condition before eating.',
    this.icon = Icons.info_outline,
  });

  final String text;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(FreshlySpacing.s3),
      decoration: BoxDecoration(
        color: FreshlyColors.infoSurface,
        borderRadius: FreshlyRadii.controlRadius,
        border: Border.all(
          color: FreshlyColors.infoBorder,
          width: FreshlyElevation.borderWidth,
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18, color: FreshlyColors.info),
          const SizedBox(width: FreshlySpacing.s2),
          Expanded(
            child: Text(
              text,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: FreshlyColors.textPrimary,
                  ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Empty state component with clear title, description, and optional actions.
class FreshlyEmptyState extends StatelessWidget {
  const FreshlyEmptyState({
    super.key,
    required this.icon,
    required this.title,
    required this.message,
    this.primaryLabel,
    this.onPrimary,
    this.secondaryLabel,
    this.onSecondary,
  });

  final IconData icon;
  final String title;
  final String message;
  final String? primaryLabel;
  final VoidCallback? onPrimary;
  final String? secondaryLabel;
  final VoidCallback? onSecondary;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(FreshlySpacing.s6),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 56,
              height: 56,
              decoration: const BoxDecoration(
                color: FreshlyColors.primaryLight,
                shape: BoxShape.circle,
              ),
              child: Icon(icon, color: FreshlyColors.primary, size: 28),
            ),
            const SizedBox(height: FreshlySpacing.s4),
            Text(
              title,
              style: textTheme.titleLarge,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: FreshlySpacing.s2),
            Text(
              message,
              style: textTheme.bodyMedium?.copyWith(
                color: FreshlyColors.textSecondary,
              ),
              textAlign: TextAlign.center,
            ),
            if (primaryLabel != null && onPrimary != null) ...[
              const SizedBox(height: FreshlySpacing.s5),
              ElevatedButton(
                onPressed: onPrimary,
                child: Text(primaryLabel!),
              ),
            ],
            if (secondaryLabel != null && onSecondary != null) ...[
              const SizedBox(height: FreshlySpacing.s2),
              OutlinedButton(
                onPressed: onSecondary,
                child: Text(secondaryLabel!),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Error state component with retry trigger.
class FreshlyErrorState extends StatelessWidget {
  const FreshlyErrorState({
    super.key,
    required this.message,
    this.onRetry,
    this.title = 'Something went wrong',
  });

  final String title;
  final String message;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(FreshlySpacing.s6),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.error_outline,
              color: FreshlyColors.error,
              size: 40,
            ),
            const SizedBox(height: FreshlySpacing.s3),
            Text(
              title,
              style: textTheme.titleLarge,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: FreshlySpacing.s2),
            Text(
              message,
              style: textTheme.bodyMedium?.copyWith(
                color: FreshlyColors.textSecondary,
              ),
              textAlign: TextAlign.center,
            ),
            if (onRetry != null) ...[
              const SizedBox(height: FreshlySpacing.s4),
              ElevatedButton.icon(
                onPressed: onRetry,
                icon: const Icon(Icons.refresh),
                label: const Text('Retry'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Monospaced date/metadata row keeping package date and shelf-life estimates distinct.
class FreshlyMetadataRow extends StatelessWidget {
  const FreshlyMetadataRow({
    super.key,
    required this.label,
    required this.value,
    this.badgeText,
  });

  final String label;
  final String value;
  final String? badgeText;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
            flex: 4,
            child: Text(
              label,
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
          Expanded(
            flex: 5,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                Flexible(
                  child: Text(
                    value,
                    style: FreshlyTypography.mono(
                      color: FreshlyColors.textPrimary,
                      fontWeight: FontWeight.w500,
                    ),
                    textAlign: TextAlign.end,
                  ),
                ),
                if (badgeText != null && badgeText!.isNotEmpty) ...[
                  const SizedBox(width: FreshlySpacing.s2),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: FreshlyColors.surfaceMuted,
                      borderRadius: FreshlyRadii.controlSmRadius,
                      border: Border.all(color: FreshlyColors.border),
                    ),
                    child: Text(
                      badgeText!,
                      style: Theme.of(context).textTheme.labelSmall,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Formats YYYY-MM-DD or DateTime cleanly for Freshly UI.
abstract final class FreshlyFormatters {
  static String formatDateString(String? isoDate) {
    if (isoDate == null || isoDate.trim().isEmpty) return 'Not set';
    final parsed = DateTime.tryParse(isoDate);
    if (parsed == null) return isoDate;
    return DateFormat('yyyy-MM-dd').format(parsed);
  }

  static String formatDateTime(DateTime? dt) {
    if (dt == null) return 'Never';
    return DateFormat('MMM d, yyyy • HH:mm').format(dt.toLocal());
  }

  static String formatQuantity(double quantity, String unit) {
    final formatted = quantity == quantity.roundToDouble()
        ? quantity.toInt().toString()
        : quantity.toStringAsFixed(2).replaceFirst(RegExp(r'\.?0+$'), '');
    return '$formatted $unit';
  }

  static String dateBasisSourceLabel(DateBasis basis) {
    switch (basis) {
      case DateBasis.packageDate:
        return 'Package Date';
      case DateBasis.estimatedShelfLife:
        return 'Rule (Estimated Shelf-Life)';
      case DateBasis.openedAt:
        return 'Opened Date + Rule';
      case DateBasis.purchaseDate:
        return 'Purchase Date + Rule';
      case DateBasis.productionDate:
        return 'Production Date + Rule';
      case DateBasis.none:
        return 'UNKNOWN';
    }
  }
}
