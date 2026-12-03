import 'dart:async';
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../models/enums.dart';
import '../sync/sync_service.dart';
import '../theme/freshly_motion.dart';
import '../theme/freshly_tokens.dart';

/// Full-bleed atmospheric backdrop shared by app screens and the web preview.
class FreshlyAtmosphericBackground extends StatelessWidget {
  const FreshlyAtmosphericBackground({super.key});

  @override
  Widget build(BuildContext context) {
    return const Stack(
      fit: StackFit.expand,
      children: [
        IgnorePointer(
          child: DecoratedBox(
            decoration: BoxDecoration(gradient: FreshlyGradients.atmosphere),
          ),
        ),
        IgnorePointer(
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: RadialGradient(
                center: Alignment(-0.75, -0.82),
                radius: 0.95,
                colors: [
                  Color(0x24174C3C), // rgba(23, 76, 60, 0.14)
                  Color(0x00174C3C),
                ],
              ),
            ),
          ),
        ),
        IgnorePointer(
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: RadialGradient(
                center: Alignment(0.78, -0.76),
                radius: 0.85,
                colors: [
                  Color(0x2DF2A65A), // rgba(242, 166, 90, 0.18)
                  Color(0x00F2A65A),
                ],
              ),
            ),
          ),
        ),
        IgnorePointer(
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: RadialGradient(
                center: Alignment(0.0, 0.25),
                radius: 1.05,
                colors: [
                  Color(0x47A8B8A0), // rgba(168, 184, 160, 0.28)
                  Color(0x00A8B8A0),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// Atmospheric Botanical Bento scaffold rendering the backdrop behind a
/// transparent `Scaffold` and `SafeArea`.
class FreshlyAtmosphericScaffold extends StatelessWidget {
  const FreshlyAtmosphericScaffold({
    super.key,
    required this.body,
    this.appBar,
    this.bottomNavigationBar,
    this.floatingActionButton,
    this.floatingActionButtonLocation,
    this.drawer,
    this.resizeToAvoidBottomInset = true,
    this.extendBody,
    this.extendBodyBehindAppBar = false,
    this.useSafeArea = true,
  });

  final Widget body;
  final PreferredSizeWidget? appBar;
  final Widget? bottomNavigationBar;
  final Widget? floatingActionButton;
  final FloatingActionButtonLocation? floatingActionButtonLocation;
  final Widget? drawer;
  final bool resizeToAvoidBottomInset;
  final bool? extendBody;
  final bool extendBodyBehindAppBar;
  final bool useSafeArea;

  @override
  Widget build(BuildContext context) {
    final shouldExtendBody = extendBody ?? (bottomNavigationBar != null);

    return Stack(
      fit: StackFit.expand,
      children: [
        const FreshlyAtmosphericBackground(),
        FreshlyCardStaggerScope(
          child: Scaffold(
            backgroundColor: Colors.transparent,
            appBar: appBar,
            drawer: drawer,
            floatingActionButton: floatingActionButton,
            floatingActionButtonLocation: floatingActionButtonLocation,
            bottomNavigationBar: bottomNavigationBar,
            resizeToAvoidBottomInset: resizeToAvoidBottomInset,
            extendBody: shouldExtendBody,
            extendBodyBehindAppBar: extendBodyBehindAppBar,
            body: useSafeArea
                ? SafeArea(
                    bottom: bottomNavigationBar == null,
                    child: body,
                  )
                : body,
          ),
        ),
      ],
    );
  }
}

/// Staggers card entry animations for descendants on a screen.
class FreshlyCardStaggerScope extends StatefulWidget {
  const FreshlyCardStaggerScope({
    super.key,
    required this.child,
  });

  final Widget child;

  @override
  State<FreshlyCardStaggerScope> createState() =>
      _FreshlyCardStaggerScopeState();
}

class _FreshlyCardStaggerScopeState extends State<FreshlyCardStaggerScope> {
  int _nextCardIndex = 0;

  Duration nextEntryDelay() {
    final delayMs = _nextCardIndex++ *
        FreshlyMotion.cardEntryStaggerInterval.inMilliseconds;
    return Duration(
      milliseconds: delayMs.clamp(
        0,
        FreshlyMotion.cardEntryMaxStagger.inMilliseconds,
      ),
    );
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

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
          borderRadius: FreshlyRadii.pillRadius,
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

/// Surface roles for Botanical Bento cards.
enum FreshlyCardVariant {
  solid,
  glass,
  highlight,
  ink,
}

/// Surface card following Botanical Bento tokens.
class FreshlyCard extends StatefulWidget {
  const FreshlyCard({
    super.key,
    required this.child,
    this.variant = FreshlyCardVariant.solid,
    this.padding = const EdgeInsets.all(FreshlySpacing.s4),
    this.onTap,
    this.backgroundColor,
    this.borderColor,
    this.borderRadius,
    this.boxShadow,
  });

  final Widget child;
  final FreshlyCardVariant variant;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;
  final Color? backgroundColor;
  final Color? borderColor;
  final BorderRadius? borderRadius;
  final List<BoxShadow>? boxShadow;

  @override
  State<FreshlyCard> createState() => _FreshlyCardState();
}

class _FreshlyCardState extends State<FreshlyCard>
    with SingleTickerProviderStateMixin {
  late final AnimationController _entryController;
  late final CurvedAnimation _entryOpacity;
  late final CurvedAnimation _entryScaleCurve;
  late final Animation<double> _entryScale;
  Timer? _entryTimer;
  Duration? _entryDelay;
  bool _pressed = false;

  @override
  void initState() {
    super.initState();
    _entryController = AnimationController(
      vsync: this,
      duration: FreshlyMotion.cardEntryDuration,
    );
    _entryOpacity = CurvedAnimation(
      parent: _entryController,
      curve: FreshlyMotion.smoothCurve,
    );
    _entryScaleCurve = CurvedAnimation(
      parent: _entryController,
      curve: FreshlyMotion.popCurve,
    );
    _entryScale = Tween<double>(
      begin: FreshlyMotion.cardScaleBegin,
      end: 1,
    ).animate(_entryScaleCurve);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _entryDelay ??= context
            .findAncestorStateOfType<_FreshlyCardStaggerScopeState>()
            ?.nextEntryDelay() ??
        Duration.zero;

    if (MediaQuery.of(context).disableAnimations) {
      _entryTimer?.cancel();
      _entryTimer = null;
      _entryController.value = 1;
    } else if (_entryController.status == AnimationStatus.dismissed &&
        _entryTimer == null) {
      final delay = _entryDelay!;
      if (delay == Duration.zero) {
        _entryController.forward();
      } else {
        _entryTimer = Timer(delay, () {
          _entryTimer = null;
          if (!mounted) return;
          if (MediaQuery.of(context).disableAnimations) {
            _entryController.value = 1;
          } else {
            _entryController.forward();
          }
        });
      }
    }
  }

  @override
  void dispose() {
    _entryTimer?.cancel();
    _entryOpacity.dispose();
    _entryScaleCurve.dispose();
    _entryController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final resolvedRadius = widget.borderRadius ?? FreshlyRadii.cardRadius;
    final resolvedShadow = widget.boxShadow ?? FreshlyElevation.cardShadow;

    late final Color defaultBg;
    late final Color defaultBorder;
    switch (widget.variant) {
      case FreshlyCardVariant.solid:
        defaultBg = FreshlyColors.surface;
        defaultBorder = FreshlyColors.border;
      case FreshlyCardVariant.glass:
        defaultBg = FreshlyColors.glassSurface;
        defaultBorder = FreshlyColors.glassBorder;
      case FreshlyCardVariant.highlight:
        defaultBg = FreshlyColors.accent;
        defaultBorder = FreshlyColors.highlightBorder;
      case FreshlyCardVariant.ink:
        defaultBg = FreshlyColors.ink;
        defaultBorder = FreshlyColors.inkBorder;
    }

    final effectiveBg = widget.backgroundColor ?? defaultBg;
    final effectiveBorder = widget.borderColor ?? defaultBorder;

    final innerContent = widget.onTap == null
        ? Padding(padding: widget.padding, child: widget.child)
        : Material(
            color: Colors.transparent,
            borderRadius: resolvedRadius,
            child: InkWell(
              onTap: widget.onTap,
              borderRadius: resolvedRadius,
              onHighlightChanged: (pressed) {
                if (_pressed != pressed) setState(() => _pressed = pressed);
              },
              child: Padding(padding: widget.padding, child: widget.child),
            ),
          );

    Widget surfaceCard = Container(
      decoration: BoxDecoration(
        color: effectiveBg,
        borderRadius: resolvedRadius,
        border: Border.all(
          color: effectiveBorder,
          width: FreshlyElevation.borderWidth,
        ),
      ),
      child: innerContent,
    );

    if (widget.variant == FreshlyCardVariant.glass) {
      surfaceCard = BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
        child: surfaceCard,
      );
    }

    final card = Container(
      decoration: BoxDecoration(
        borderRadius: resolvedRadius,
        boxShadow: resolvedShadow,
      ),
      child: ClipRRect(
        borderRadius: resolvedRadius,
        child: surfaceCard,
      ),
    );

    if (MediaQuery.of(context).disableAnimations) return card;

    return AnimatedScale(
      scale: _pressed ? FreshlyMotion.cardPressScale : 1,
      duration: FreshlyMotion.pressDuration,
      curve: FreshlyMotion.smoothCurve,
      child: FadeTransition(
        opacity: _entryOpacity,
        child: ScaleTransition(
          scale: _entryScale,
          child: card,
        ),
      ),
    );
  }
}

/// Visual variants for `FreshlyPillButton`.
enum FreshlyButtonVariant {
  primary,
  highlight,
  ink,
  secondary,
}

/// Botanical Bento pill CTA button with optional trailing circular `↗` badge.
class FreshlyPillButton extends StatefulWidget {
  const FreshlyPillButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.variant = FreshlyButtonVariant.primary,
    this.trailingArrow = false,
    this.icon,
    this.isLoading = false,
    this.expanded = false,
    this.compact = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final FreshlyButtonVariant variant;
  final bool trailingArrow;
  final IconData? icon;
  final bool isLoading;
  final bool expanded;
  final bool compact;

  @override
  State<FreshlyPillButton> createState() => _FreshlyPillButtonState();
}

class _FreshlyPillButtonState extends State<FreshlyPillButton> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onPressed != null && !widget.isLoading;
    final disableAnimations = MediaQuery.of(context).disableAnimations;

    late final Color bgColor;
    late final Color fgColor;
    late final Color borderColor;
    late final Color badgeBg;
    late final Color badgeFg;

    switch (widget.variant) {
      case FreshlyButtonVariant.primary:
        bgColor = FreshlyColors.primary;
        fgColor = FreshlyColors.textOnPrimary;
        borderColor = FreshlyColors.primary;
        badgeBg = FreshlyColors.surface;
        badgeFg = FreshlyColors.primary;
      case FreshlyButtonVariant.highlight:
        bgColor = FreshlyColors.accent;
        fgColor = FreshlyColors.ink;
        borderColor = FreshlyColors.accent;
        badgeBg = FreshlyColors.ink;
        badgeFg = FreshlyColors.surface;
      case FreshlyButtonVariant.ink:
        bgColor = FreshlyColors.ink;
        fgColor = FreshlyColors.surface;
        borderColor = FreshlyColors.ink;
        badgeBg = FreshlyColors.accent;
        badgeFg = FreshlyColors.ink;
      case FreshlyButtonVariant.secondary:
        bgColor = FreshlyColors.surface;
        fgColor = FreshlyColors.ink;
        borderColor = FreshlyColors.border;
        badgeBg = FreshlyColors.ink;
        badgeFg = FreshlyColors.surface;
    }

    final resolvedBg = enabled ? bgColor : FreshlyColors.surfaceMuted;
    final resolvedFg = enabled ? fgColor : FreshlyColors.textSecondary;
    final resolvedBorder = enabled ? borderColor : FreshlyColors.border;

    final horizontalPadding =
        widget.compact ? FreshlySpacing.s4 : FreshlySpacing.s5;
    final rightPadding =
        widget.trailingArrow ? FreshlySpacing.s2 : horizontalPadding;
    final verticalPadding =
        widget.compact ? FreshlySpacing.s2 : FreshlySpacing.s3;
    final minHeight = widget.compact ? 40.0 : 48.0;

    final buttonRow = Row(
      mainAxisSize: widget.expanded ? MainAxisSize.max : MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (widget.isLoading) ...[
          SizedBox(
            width: 16,
            height: 16,
            child: CircularProgressIndicator(
              strokeWidth: 2,
              valueColor: AlwaysStoppedAnimation<Color>(resolvedFg),
            ),
          ),
          const SizedBox(width: FreshlySpacing.s2),
        ] else if (widget.icon != null) ...[
          Icon(widget.icon, size: widget.compact ? 16 : 18, color: resolvedFg),
          const SizedBox(width: FreshlySpacing.s2),
        ],
        Flexible(
          child: Text(
            widget.label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontFamily: FreshlyTypography.bodyFont,
              fontFamilyFallback: FreshlyTypography.bodyFallback,
              fontSize: widget.compact ? 13 : 15,
              fontWeight: FontWeight.w600,
              color: resolvedFg,
            ),
          ),
        ),
        if (widget.trailingArrow) ...[
          const SizedBox(width: FreshlySpacing.s3),
          Container(
            width: widget.compact ? 24 : 28,
            height: widget.compact ? 24 : 28,
            decoration: BoxDecoration(
              color: enabled ? badgeBg : FreshlyColors.border,
              shape: BoxShape.circle,
            ),
            child: Icon(
              Icons.arrow_outward,
              size: widget.compact ? 14 : 16,
              color: enabled ? badgeFg : FreshlyColors.textSecondary,
            ),
          ),
        ],
      ],
    );

    return Semantics(
      button: true,
      enabled: enabled,
      label: widget.label,
      child: AnimatedScale(
        scale:
            !disableAnimations && _pressed ? FreshlyMotion.buttonPressScale : 1,
        duration:
            disableAnimations ? Duration.zero : FreshlyMotion.pressDuration,
        curve: FreshlyMotion.smoothCurve,
        child: ConstrainedBox(
          constraints: BoxConstraints(
            minHeight: minHeight,
            minWidth: widget.expanded ? double.infinity : 0,
          ),
          child: Material(
            color: resolvedBg,
            clipBehavior: Clip.antiAlias,
            shape: StadiumBorder(
              side: BorderSide(
                color: resolvedBorder,
                width: FreshlyElevation.borderWidth,
              ),
            ),
            child: InkWell(
              onTap: enabled ? widget.onPressed : null,
              onHighlightChanged: (pressed) {
                if (_pressed != pressed) setState(() => _pressed = pressed);
              },
              customBorder: const StadiumBorder(),
              child: Padding(
                padding: EdgeInsets.only(
                  left: horizontalPadding,
                  right: rightPadding,
                  top: verticalPadding,
                  bottom: verticalPadding,
                ),
                child: buttonRow,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Uppercase tracked monospace micro-eyebrow for Botanical Bento card headers.
class FreshlyEyebrow extends StatelessWidget {
  const FreshlyEyebrow(
    this.text, {
    super.key,
    this.color = FreshlyColors.textSecondary,
    this.fontSize = 11.0,
    this.textAlign,
  });

  final String text;
  final Color color;
  final double fontSize;
  final TextAlign? textAlign;

  @override
  Widget build(BuildContext context) {
    return Text(
      text.toUpperCase(),
      textAlign: textAlign,
      style: FreshlyTypography.mono(
        fontSize: fontSize,
        fontWeight: FontWeight.w600,
        color: color,
        letterSpacing: fontSize * 0.09,
        height: 1.2,
      ),
    );
  }
}

/// Oversized tabular `Manrope` KPI display numeral for Bento metric cards.
class FreshlyMetricText extends StatelessWidget {
  const FreshlyMetricText(
    this.value, {
    super.key,
    this.color = FreshlyColors.textPrimary,
    this.fontSize = 36.0,
    this.textAlign,
  });

  final String value;
  final Color color;
  final double fontSize;
  final TextAlign? textAlign;

  @override
  Widget build(BuildContext context) {
    return Text(
      value,
      textAlign: textAlign,
      style: TextStyle(
        fontFamily: FreshlyTypography.displayFont,
        fontFamilyFallback: FreshlyTypography.displayFallback,
        fontSize: fontSize,
        fontWeight: FontWeight.w700,
        color: color,
        height: 1.05,
        letterSpacing: -fontSize * 0.03,
        fontFeatures: const [FontFeature.tabularFigures()],
      ),
    );
  }
}

/// 5-dot visual progress / signal meter matching Web `DotMeter`.
class FreshlyDotMeter extends StatelessWidget {
  const FreshlyDotMeter({
    super.key,
    this.total = 5,
    required this.active,
    this.activeColor = FreshlyColors.primary,
    this.inactiveColor = FreshlyColors.border,
    this.dotSize = 10.0,
    this.spacing = 6.0,
    this.semanticLabel,
  });

  final int total;
  final int active;
  final Color activeColor;
  final Color inactiveColor;
  final double dotSize;
  final double spacing;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final safeTotal = total < 1 ? 1 : total;
    final clampedActive = active.clamp(0, safeTotal);

    return Semantics(
      label: semanticLabel ?? '$clampedActive of $safeTotal',
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: List.generate(safeTotal, (index) {
          final isFilled = index < clampedActive;
          return Container(
            width: dotSize,
            height: dotSize,
            margin: EdgeInsets.only(
              right: index == safeTotal - 1 ? 0 : spacing,
            ),
            decoration: BoxDecoration(
              color: isFilled ? activeColor : inactiveColor,
              shape: BoxShape.circle,
            ),
          );
        }),
      ),
    );
  }
}

/// Navigation item descriptor for `FreshlyFloatingNavBar`.
@immutable
class FreshlyNavItem {
  const FreshlyNavItem({
    required this.label,
    required this.icon,
    this.activeIcon,
    this.badgeCount = 0,
  });

  final String label;
  final IconData icon;
  final IconData? activeIcon;
  final int badgeCount;
}

/// Floating frosted-white pill bottom navigation bar with active forest pill.
class FreshlyFloatingNavBar extends StatelessWidget {
  const FreshlyFloatingNavBar({
    super.key,
    required this.items,
    required this.currentIndex,
    required this.onTap,
  });

  final List<FreshlyNavItem> items;
  final int currentIndex;
  final ValueChanged<int> onTap;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          FreshlySpacing.s4,
          FreshlySpacing.s2,
          FreshlySpacing.s4,
          FreshlySpacing.s3,
        ),
        child: Center(
          heightFactor: 1.0,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 460),
            child: Container(
              decoration: const BoxDecoration(
                borderRadius: FreshlyRadii.pillRadius,
                boxShadow: FreshlyElevation.pillShadow,
              ),
              child: ClipRRect(
                borderRadius: FreshlyRadii.pillRadius,
                child: BackdropFilter(
                  filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
                  child: Container(
                    padding: const EdgeInsets.all(6),
                    decoration: BoxDecoration(
                      color: const Color(0xEBFFFFFF),
                      borderRadius: FreshlyRadii.pillRadius,
                      border: Border.all(
                        color: FreshlyColors.glassBorder,
                        width: FreshlyElevation.borderWidth,
                      ),
                    ),
                    child: Row(
                      children: List.generate(items.length, (index) {
                        final item = items[index];
                        final selected = index == currentIndex;
                        final iconData = selected
                            ? (item.activeIcon ?? item.icon)
                            : item.icon;
                        final fg = selected
                            ? FreshlyColors.textOnPrimary
                            : FreshlyColors.textSecondary;

                        return Expanded(
                          child: Semantics(
                            button: true,
                            selected: selected,
                            label: item.badgeCount > 0
                                ? '${item.label}, ${item.badgeCount} unread'
                                : item.label,
                            child: Material(
                              color: Colors.transparent,
                              child: InkWell(
                                onTap: () => onTap(index),
                                customBorder: const StadiumBorder(),
                                child: AnimatedContainer(
                                  duration:
                                      MediaQuery.of(context).disableAnimations
                                          ? Duration.zero
                                          : const Duration(milliseconds: 180),
                                  curve: Curves.easeOut,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: FreshlySpacing.s2,
                                    vertical: FreshlySpacing.s2,
                                  ),
                                  decoration: ShapeDecoration(
                                    color: selected
                                        ? FreshlyColors.primary
                                        : Colors.transparent,
                                    shape: const StadiumBorder(),
                                  ),
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Stack(
                                        clipBehavior: Clip.none,
                                        children: [
                                          Icon(iconData, size: 20, color: fg),
                                          if (item.badgeCount > 0)
                                            Positioned(
                                              right: -6,
                                              top: -4,
                                              child: Container(
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                  horizontal: 4,
                                                  vertical: 1,
                                                ),
                                                decoration: BoxDecoration(
                                                  color: selected
                                                      ? FreshlyColors.accent
                                                      : FreshlyColors.error,
                                                  borderRadius:
                                                      FreshlyRadii.pillRadius,
                                                ),
                                                child: Text(
                                                  item.badgeCount > 99
                                                      ? '99+'
                                                      : '${item.badgeCount}',
                                                  style: TextStyle(
                                                    fontSize: 9,
                                                    fontWeight: FontWeight.w700,
                                                    color: selected
                                                        ? FreshlyColors.ink
                                                        : FreshlyColors
                                                            .textOnPrimary,
                                                  ),
                                                ),
                                              ),
                                            ),
                                        ],
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        item.label,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontFamily:
                                              FreshlyTypography.bodyFont,
                                          fontFamilyFallback:
                                              FreshlyTypography.bodyFallback,
                                          fontSize: 11,
                                          fontWeight: selected
                                              ? FontWeight.w600
                                              : FontWeight.w500,
                                          color: fg,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                        );
                      }),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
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
