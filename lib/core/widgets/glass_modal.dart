import 'dart:ui';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:liquidum/liquidum.dart';
import 'package:provider/provider.dart';

import '../constants/app_dimens.dart';
import '../immersive/immersive_liquid_glass.dart';
import '../immersive/immersive_tokens.dart';
import '../providers/settings_provider.dart';
import 'liquid_glass.dart';

/// The frosted surface shared by modal sheets.
///
/// Wrap the sheet content in this and keep the `showModalBottomSheet`
/// background transparent, so the page behind the sheet stays visible through
/// the blur instead of being hidden by a flat panel. The inner [Material] is
/// transparent but keeps [InkWell]/[ListTile] ink working.
class GlassSheet extends StatelessWidget {
  const GlassSheet({
    super.key,
    required this.child,
    this.borderRadius = const BorderRadius.vertical(
      top: Radius.circular(AppDimens.radiusXxl),
    ),
    this.opacity = 0.55,
    this.padding = EdgeInsets.zero,
    this.margin = EdgeInsets.zero,
  });

  final Widget child;

  final BorderRadius borderRadius;

  /// Alpha of the surface tint over the blurred backdrop.
  final double opacity;

  final EdgeInsetsGeometry padding;

  final EdgeInsetsGeometry margin;

  @override
  Widget build(BuildContext context) {
    if (context.dependOnInheritedWidgetOfExactType<_GlassSheetScope>() !=
        null) {
      return child;
    }

    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final platform = Theme.of(context).platform;
    final isMobile =
        !kIsWeb &&
        MediaQuery.sizeOf(context).width < 600 &&
        (platform == TargetPlatform.android || platform == TargetPlatform.iOS);
    final glass = isMobile
        ? ImmersiveLiquidGlass(
            reduceEffects: context
                .watch<SettingsProvider>()
                .reduceEffectsEnabled,
            borderRadius: borderRadius,
            tint: ImmersiveTokens.raisedSurface.withValues(alpha: opacity),
            padding: padding,
            margin: margin,
            child: child,
          )
        : LiquidGlass(
            borderRadius: borderRadius,
            tint: ImmersiveTokens.raisedSurface,
            opacity: isDark ? 0.72 : 0.82,
            blur: 24,
            padding: padding,
            margin: margin,
            child: child,
          );

    return Material(
      color: Colors.transparent,
      borderRadius: borderRadius,
      clipBehavior: Clip.antiAlias,
      child: _GlassSheetScope(child: glass),
    );
  }
}

class _GlassSheetScope extends InheritedWidget {
  const _GlassSheetScope({required super.child});

  @override
  bool updateShouldNotify(_GlassSheetScope oldWidget) => false;
}

bool _isImmersiveMobile(BuildContext context) {
  final platform = Theme.of(context).platform;
  return !kIsWeb &&
      MediaQuery.sizeOf(context).width < 600 &&
      (platform == TargetPlatform.android || platform == TargetPlatform.iOS);
}

/// Presents a standard modal sheet with a Liquidum surface on mobile.
///
/// Existing sheets that already include [GlassSheet] keep their content and
/// layout; the inherited scope prevents a second glass layer.
Future<T?> showImmersiveModalBottomSheet<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  Color? backgroundColor,
  String? barrierLabel,
  double? elevation,
  ShapeBorder? shape,
  Clip? clipBehavior,
  BoxConstraints? constraints,
  Color? barrierColor,
  bool isScrollControlled = false,
  double scrollControlDisabledMaxHeightRatio = 9.0 / 16.0,
  bool useRootNavigator = false,
  bool isDismissible = true,
  bool enableDrag = true,
  bool? showDragHandle,
  bool useSafeArea = false,
  RouteSettings? routeSettings,
  AnimationController? transitionAnimationController,
  Offset? anchorPoint,
  AnimationStyle? sheetAnimationStyle,
  bool? requestFocus,
}) {
  final mobile = _isImmersiveMobile(context);
  return showModalBottomSheet<T>(
    context: context,
    builder: (sheetContext) {
      final content = builder(sheetContext);
      return mobile ? GlassSheet(child: content) : content;
    },
    backgroundColor: mobile ? Colors.transparent : backgroundColor,
    barrierLabel: barrierLabel,
    elevation: mobile ? 0 : elevation,
    shape: mobile
        ? shape ??
              const RoundedRectangleBorder(
                borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
              )
        : shape,
    clipBehavior: mobile ? clipBehavior ?? Clip.antiAlias : clipBehavior,
    constraints: constraints,
    barrierColor: barrierColor,
    isScrollControlled: isScrollControlled,
    scrollControlDisabledMaxHeightRatio: scrollControlDisabledMaxHeightRatio,
    useRootNavigator: useRootNavigator,
    isDismissible: isDismissible,
    enableDrag: enableDrag,
    showDragHandle: showDragHandle,
    useSafeArea: useSafeArea,
    routeSettings: routeSettings,
    transitionAnimationController: transitionAnimationController,
    anchorPoint: anchorPoint,
    sheetAnimationStyle: sheetAnimationStyle,
    requestFocus: requestFocus,
  );
}

/// The tint used by glass dialogs, so an `AlertDialog` that needs an explicit
/// colour can stay translucent instead of falling back to an opaque surface.
Color glassDialogColor(BuildContext context) {
  final bool isDark = Theme.of(context).brightness == Brightness.dark;
  final isMobile = _isImmersiveMobile(context);
  final alpha = isMobile
      ? 0.58
      : isDark
      ? 0.84
      : 0.92;
  return ImmersiveTokens.raisedSurface.withValues(alpha: alpha);
}

/// Uses Liquidum's native glass alert on mobile and keeps a Material fallback
/// for wider layouts.
Future<bool?> showGlassConfirmation({
  required BuildContext context,
  required String title,
  required String message,
  required String cancelLabel,
  required String confirmLabel,
  bool destructive = false,
}) async {
  if (_isImmersiveMobile(context)) {
    final action = await showGlassAlert(
      context: context,
      title: title,
      message: message,
      actions: [
        GlassAlertAction(label: cancelLabel, cancel: true),
        GlassAlertAction(label: confirmLabel, destructive: destructive),
      ],
    );
    return action == null ? null : !action.cancel;
  }

  return showGlassDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      backgroundColor: glassDialogColor(dialogContext),
      title: Text(title),
      content: Text(message),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(dialogContext, false),
          child: Text(cancelLabel),
        ),
        TextButton(
          onPressed: () => Navigator.pop(dialogContext, true),
          style: destructive
              ? TextButton.styleFrom(
                  foregroundColor: ImmersiveTokens.destructive,
                )
              : null,
          child: Text(confirmLabel),
        ),
      ],
    ),
  );
}

/// Prompts for one line of text using Liquidum's native alert on mobile.
Future<String?> showGlassTextInput({
  required BuildContext context,
  required String title,
  required TextEditingController controller,
  required String placeholder,
  required String cancelLabel,
  required String confirmLabel,
  String? message,
  TextInputType? keyboardType,
  TextCapitalization textCapitalization = TextCapitalization.none,
}) {
  if (_isImmersiveMobile(context)) {
    return showGlassAlert(
      context: context,
      title: title,
      message: message,
      textFields: [
        GlassAlertTextField(
          controller: controller,
          placeholder: placeholder,
          keyboardType: keyboardType,
        ),
      ],
      actions: [
        GlassAlertAction(label: cancelLabel, cancel: true),
        GlassAlertAction(label: confirmLabel),
      ],
    ).then(
      (action) =>
          action == null || action.cancel ? null : controller.text.trim(),
    );
  }

  return showGlassDialog<String>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      backgroundColor: glassDialogColor(dialogContext),
      title: Text(title),
      content: TextField(
        controller: controller,
        autofocus: true,
        keyboardType: keyboardType,
        textCapitalization: textCapitalization,
        decoration: InputDecoration(
          labelText: placeholder,
          hintText: placeholder,
        ),
        onSubmitted: (value) => Navigator.pop(dialogContext, value.trim()),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(dialogContext),
          child: Text(cancelLabel),
        ),
        TextButton(
          onPressed: () => Navigator.pop(dialogContext, controller.text.trim()),
          child: Text(confirmLabel),
        ),
      ],
    ),
  );
}

/// Shows a dialog over a blurred page.
///
/// [showDialog] paints the barrier but leaves the page behind it sharp, which
/// is why dialogs read as flat panels. This route blurs the whole backdrop
/// first, so the translucent dialog (see `DialogThemeData` in `AppTheme`) looks
/// like frosted glass on every screen.
Future<T?> showGlassDialog<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  bool barrierDismissible = true,
  Color? barrierColor,
  String? barrierLabel,
  bool useRootNavigator = true,
  RouteSettings? routeSettings,
}) {
  final bool isDark = Theme.of(context).brightness == Brightness.dark;

  return showGeneralDialog<T>(
    context: context,
    barrierDismissible: barrierDismissible,
    barrierLabel:
        barrierLabel ??
        MaterialLocalizations.of(context).modalBarrierDismissLabel,
    barrierColor:
        barrierColor ?? Colors.black.withValues(alpha: isDark ? 0.42 : 0.22),
    useRootNavigator: useRootNavigator,
    routeSettings: routeSettings,
    transitionDuration: const Duration(milliseconds: 220),
    transitionBuilder: (context, animation, secondaryAnimation, child) {
      final curved = CurvedAnimation(
        parent: animation,
        curve: Curves.easeOutCubic,
      );
      return FadeTransition(
        opacity: curved,
        child: ScaleTransition(
          scale: Tween<double>(begin: 0.94, end: 1).animate(curved),
          child: child,
        ),
      );
    },
    pageBuilder: (context, animation, secondaryAnimation) {
      return Stack(
        children: [
          Positioned.fill(
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 14, sigmaY: 14),
              child: const SizedBox.expand(),
            ),
          ),
          builder(context),
        ],
      );
    },
  );
}
