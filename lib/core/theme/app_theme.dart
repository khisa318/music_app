import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:liquidum/liquidum.dart';

import '../constants/app_colors.dart';
import '../constants/app_dimens.dart';
import '../immersive/immersive_tokens.dart';

/// The accent the reader picked, carried on the [ThemeData] itself.
///
/// The accent used to reach a widget only as a hand-passed
/// `SettingsProvider.accentColor` argument, so anything that resolved its
/// colour from `Theme.of(context)` fell back to [MainScreenColors.secondaryPink]
/// and ignored the choice that had been made.
@immutable
class MusiXAccent extends ThemeExtension<MusiXAccent> {
  const MusiXAccent(this.color);

  final Color color;

  @override
  MusiXAccent copyWith({Color? color}) => MusiXAccent(color ?? this.color);

  @override
  MusiXAccent lerp(ThemeExtension<MusiXAccent>? other, double t) {
    if (other is! MusiXAccent) {
      return this;
    }

    return MusiXAccent(Color.lerp(color, other.color, t) ?? color);
  }
}

extension MusiXThemeContext on BuildContext {
  /// The accent in force, falling back to the app default when the theme was
  /// built without one.
  Color get accentColor =>
      Theme.of(this).extension<MusiXAccent>()?.color ??
      MainScreenColors.secondaryPink;
}

class AppTheme {
  static ThemeData lightTheme(Color accentColor) => _build(
    ThemeData.light(),
    accentColor,
    surface: MainScreenColors.lightSurfaceColor,
    text: MainScreenColors.lightTextColor,
  );

  static ThemeData darkTheme(Color accentColor) => _build(
    ThemeData.dark(),
    accentColor,
    surface: MainScreenColors.darkSurfaceColor,
    text: MainScreenColors.darkTextColor,
  );

  static ThemeData immersiveDarkTheme(Color accentColor) => _buildImmersive(
    ThemeData.dark(),
    accentColor,
    brightness: Brightness.dark,
  );

  static ThemeData immersiveMobileTheme(
    Color accentColor, {
    required bool reduceEffects,
  }) {
    final glassButtonStyle = _liquidButtonStyle(reduceEffects: reduceEffects);
    final iconButtonStyle = glassButtonStyle.copyWith(
      shape: const WidgetStatePropertyAll(CircleBorder()),
    );

    return immersiveDarkTheme(accentColor).copyWith(
      dialogTheme: DialogThemeData(
        backgroundColor: ImmersiveTokens.raisedSurface.withValues(alpha: 0.58),
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(ImmersiveTokens.cardRadius * 2),
          side: const BorderSide(color: Color(0x33FFFFFF)),
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: Colors.transparent,
        modalBackgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: const BorderRadius.vertical(
            top: Radius.circular(ImmersiveTokens.cardRadius * 2),
          ),
          side: const BorderSide(color: Color(0x33FFFFFF)),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(style: glassButtonStyle),
      elevatedButtonTheme: ElevatedButtonThemeData(style: glassButtonStyle),
      outlinedButtonTheme: OutlinedButtonThemeData(style: glassButtonStyle),
      textButtonTheme: TextButtonThemeData(
        style: glassButtonStyle.copyWith(
          padding: const WidgetStatePropertyAll(
            EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          ),
        ),
      ),
      iconButtonTheme: IconButtonThemeData(style: iconButtonStyle),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: Colors.white.withValues(alpha: 0.14),
        foregroundColor: Colors.white,
        elevation: 0,
        shape: const CircleBorder(side: BorderSide(color: Color(0x33FFFFFF))),
      ),
    );
  }

  static ButtonStyle _liquidButtonStyle({required bool reduceEffects}) {
    const borderColor = Color(0x33FFFFFF);
    final radius = BorderRadius.circular(1000);

    return ButtonStyle(
      backgroundColor: const WidgetStatePropertyAll(Colors.transparent),
      foregroundColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.disabled)
            ? Colors.white38
            : Colors.white,
      ),
      surfaceTintColor: const WidgetStatePropertyAll(Colors.transparent),
      shadowColor: const WidgetStatePropertyAll(Colors.transparent),
      overlayColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.pressed)
            ? Colors.white.withValues(alpha: 0.12)
            : null,
      ),
      shape: WidgetStatePropertyAll(
        StadiumBorder(side: BorderSide(color: borderColor)),
      ),
      side: const WidgetStatePropertyAll(BorderSide(color: borderColor)),
      backgroundBuilder: (context, states, child) {
        final disabled = states.contains(WidgetState.disabled);
        final content = child ?? const SizedBox.shrink();
        final border = BoxDecoration(
          borderRadius: radius,
          border: Border.all(color: disabled ? Colors.white12 : borderColor),
        );

        if (reduceEffects) {
          return DecoratedBox(
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: disabled ? 0.04 : 0.08),
              borderRadius: radius,
              border: Border.all(
                color: disabled ? Colors.white12 : borderColor,
              ),
            ),
            child: content,
          );
        }

        return Glass(
          tint: Colors.white.withValues(alpha: disabled ? 0.03 : 0.08),
          brightness: Brightness.dark,
          interactive: !disabled,
          child: Stack(
            fit: StackFit.passthrough,
            children: [
              content,
              Positioned.fill(
                child: IgnorePointer(child: DecoratedBox(decoration: border)),
              ),
            ],
          ),
        );
      },
    );
  }

  static ThemeData _build(
    ThemeData base,
    Color accentColor, {
    required Color surface,
    required Color text,
  }) {
    return base.copyWith(
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: {
          TargetPlatform.android: FadeForwardsPageTransitionsBuilder(),
        },
      ),
      primaryColor: accentColor,
      // Transparent on purpose: the app-wide AnimatedAppBackground is painted
      // behind the navigator, and every Scaffold reveals it by leaving its own
      // background unset. A screen that wants a solid surface should set one
      // explicitly rather than relying on the scaffold colour.
      scaffoldBackgroundColor: Colors.transparent,
      appBarTheme: AppBarTheme(
        backgroundColor: surface,
        elevation: 0,
        titleTextStyle: TextStyle(
          color: text,
          fontSize: 24,
          fontWeight: FontWeight.bold,
        ),
        iconTheme: IconThemeData(color: text),
      ),
      textTheme: TextTheme(
        bodyLarge: TextStyle(color: text),
        bodyMedium: TextStyle(color: text),
      ),
      // Glass surfaces are translucent on purpose: the frosted backdrop is
      // painted by [LiquidGlass] / [showGlassDialog], so these theme colours
      // must not hide it behind an opaque Material.
      dialogTheme: DialogThemeData(
        backgroundColor: surface.withValues(alpha: 0.72),
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppDimens.radiusXxl),
          side: BorderSide(
            color: Colors.white.withValues(alpha: 0.22),
            width: 1,
          ),
        ),
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: Colors.transparent,
        modalBackgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
      ),
      // Both of these, because widgets reach for either one and only
      // colorScheme.primary used to stay sky-blue after the accent changed.
      colorScheme: base.colorScheme.copyWith(primary: accentColor),
      extensions: <ThemeExtension<dynamic>>[MusiXAccent(accentColor)],
    );
  }

  static ThemeData _buildImmersive(
    ThemeData base,
    Color accentColor, {
    required Brightness brightness,
  }) {
    final primaryText = ImmersiveTokens.primaryTextFor(brightness);
    final secondaryText = ImmersiveTokens.secondaryTextFor(brightness);

    return base.copyWith(
      primaryColor: accentColor,
      scaffoldBackgroundColor: Colors.transparent,
      appBarTheme: AppBarTheme(
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: true,
        titleTextStyle: _inter(
          color: primaryText,
          fontSize: ImmersiveTokens.titleSize,
          height: ImmersiveTokens.titleHeight,
          fontWeight: FontWeight.w700,
        ),
        iconTheme: IconThemeData(color: primaryText),
      ),
      textTheme: _immersiveTextTheme(brightness),
      dialogTheme: DialogThemeData(
        backgroundColor: ImmersiveTokens.raisedSurfaceFor(brightness),
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(ImmersiveTokens.cardRadius),
          side: BorderSide(
            color: ImmersiveTokens.subtleBorderFor(brightness),
            width: 1,
          ),
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: ImmersiveTokens.raisedSurfaceFor(brightness),
        modalBackgroundColor: ImmersiveTokens.raisedSurfaceFor(brightness),
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(
            top: Radius.circular(ImmersiveTokens.cardRadius),
          ),
          side: BorderSide(color: ImmersiveTokens.subtleBorderFor(brightness)),
        ),
      ),
      colorScheme: base.colorScheme.copyWith(
        primary: accentColor,
        surface: ImmersiveTokens.page,
        onSurface: primaryText,
        onSurfaceVariant: secondaryText,
      ),
      hintColor: secondaryText,
      dividerColor: ImmersiveTokens.subtleBorderFor(brightness),
      extensions: <ThemeExtension<dynamic>>[MusiXAccent(accentColor)],
    );
  }

  static TextStyle _inter({
    required Color color,
    required double fontSize,
    required double height,
    required FontWeight fontWeight,
  }) => GoogleFonts.inter(
    color: color,
    fontSize: fontSize,
    height: height,
    fontWeight: fontWeight,
  );

  static TextTheme _immersiveTextTheme(Brightness brightness) {
    final primary = ImmersiveTokens.primaryTextFor(brightness);
    final secondary = ImmersiveTokens.secondaryTextFor(brightness);

    return TextTheme(
      displayLarge: _inter(
        color: primary,
        fontSize: ImmersiveTokens.displaySize,
        height: 1.1,
        fontWeight: FontWeight.w800,
      ),
      headlineLarge: _inter(
        color: primary,
        fontSize: ImmersiveTokens.headlineSize,
        height: 1.15,
        fontWeight: FontWeight.w800,
      ),
      titleLarge: _inter(
        color: primary,
        fontSize: ImmersiveTokens.largeTitleSize,
        height: ImmersiveTokens.largeTitleHeight,
        fontWeight: FontWeight.w700,
      ),
      titleMedium: _inter(
        color: primary,
        fontSize: ImmersiveTokens.sectionTitleSize,
        height: ImmersiveTokens.sectionTitleHeight,
        fontWeight: FontWeight.w700,
      ),
      titleSmall: _inter(
        color: primary,
        fontSize: ImmersiveTokens.titleSize,
        height: ImmersiveTokens.titleHeight,
        fontWeight: FontWeight.w700,
      ),
      bodyLarge: _inter(
        color: primary,
        fontSize: ImmersiveTokens.bodySize,
        height: ImmersiveTokens.bodyHeight,
        fontWeight: FontWeight.w400,
      ),
      bodyMedium: _inter(
        color: secondary,
        fontSize: ImmersiveTokens.subheadSize,
        height: ImmersiveTokens.subheadHeight,
        fontWeight: FontWeight.w400,
      ),
      bodySmall: _inter(
        color: secondary,
        fontSize: ImmersiveTokens.captionSize,
        height: ImmersiveTokens.captionHeight,
        fontWeight: FontWeight.w400,
      ),
      labelLarge: _inter(
        color: primary,
        fontSize: ImmersiveTokens.titleSize,
        height: ImmersiveTokens.titleHeight,
        fontWeight: FontWeight.w600,
      ),
      labelMedium: _inter(
        color: primary,
        fontSize: ImmersiveTokens.subheadSize,
        height: ImmersiveTokens.subheadHeight,
        fontWeight: FontWeight.w600,
      ),
      labelSmall: _inter(
        color: secondary,
        fontSize: ImmersiveTokens.captionSize,
        height: ImmersiveTokens.captionHeight,
        fontWeight: FontWeight.w600,
      ),
    );
  }
}

class FadeForwardsPageTransitionsBuilder extends PageTransitionsBuilder {
  const FadeForwardsPageTransitionsBuilder();

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    return FadeTransition(opacity: animation, child: child);
  }
}
