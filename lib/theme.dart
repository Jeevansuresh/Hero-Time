import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Graphite palette: near-black neutrals, one restrained lime accent taken from the
/// logo, and soft semantic colours. Glows are kept to a minimum.
class AppColors {
  static const bg = Color(0xFF09090B);
  static const card = Color(0xFF111114);
  static const cardHi = Color(0xFF18181C);
  static const border = Color(0xFF232328);
  static const empty = Color(0xFF1B1B20);
  static const text = Color(0xFFF4F4F5);
  static const muted = Color(0xFF9B9BA4);
  static const faint = Color(0xFF5F5F69);
  static const danger = Color(0xFFF26D6D);
  static const warn = Color(0xFFF2B35B);
  static const green = Color(0xFFC4EA5A); // accent, from the logo's lime
  static const watch = Color(0xFF7FD69A); // secondary green
  static const steel = Color(0xFF7E858B);
  static const ink = Color(0xFF0B0C08); // text on the accent
}

/// Habit colours. Later ones unlock as you level up.
const habitPalette = <int>[
  0xFFC0D72D, // lime
  0xFF4CBF45, // green
  0xFFFF6A1A, // orange
  0xFF3FA9FF, // blue
  0xFFFF4D4D, // red
  0xFF3BE3B8, // teal
  0xFFFF9F43, // amber
  0xFF5FB2D9, // sky
  0xFFCFC8FF, // lavender
  0xFFF2F6EF, // white
];
const paletteUnlockLevel = <int>[1, 1, 1, 1, 1, 3, 5, 8, 12, 16];

/// Display type: Inter Tight, tight tracking.
TextStyle heading(double size, {FontWeight weight = FontWeight.w600, Color color = AppColors.text}) =>
    GoogleFonts.interTight(fontSize: size, fontWeight: weight, color: color, letterSpacing: -0.02 * size, height: 1.15);

TextStyle ui(double size,
        {FontWeight weight = FontWeight.w500, Color color = AppColors.text, double? height, double? spacing}) =>
    GoogleFonts.inter(fontSize: size, fontWeight: weight, color: color, height: height, letterSpacing: spacing);

/// Small uppercase tracking label (the "eyebrow" above numbers and sections).
TextStyle eyebrow({Color color = AppColors.muted, double size = 10.5}) =>
    GoogleFonts.inter(fontSize: size, fontWeight: FontWeight.w600, color: color, letterSpacing: 1.1);

ThemeData buildTheme() {
  final base = ThemeData(brightness: Brightness.dark, useMaterial3: true);
  return ThemeData(
    useMaterial3: true,
    brightness: Brightness.dark,
    scaffoldBackgroundColor: AppColors.bg,
    colorScheme: const ColorScheme.dark(
      primary: AppColors.green,
      onPrimary: AppColors.ink,
      secondary: AppColors.watch,
      surface: AppColors.card,
      onSurface: AppColors.text,
      error: AppColors.danger,
    ),
    textTheme: GoogleFonts.interTextTheme(base.textTheme).apply(bodyColor: AppColors.text, displayColor: AppColors.text),
    splashFactory: InkRipple.splashFactory,
    iconTheme: const IconThemeData(color: AppColors.muted),
    dividerTheme: const DividerThemeData(color: AppColors.border, thickness: 1, space: 1),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? AppColors.ink : AppColors.muted),
      trackColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? AppColors.green : AppColors.empty),
      trackOutlineColor: WidgetStateProperty.all(AppColors.border),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: AppColors.cardHi,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(22),
        side: const BorderSide(color: AppColors.border),
      ),
    ),
    bottomSheetTheme: const BottomSheetThemeData(surfaceTintColor: Colors.transparent, dragHandleColor: AppColors.faint),
    timePickerTheme: TimePickerThemeData(
      backgroundColor: AppColors.cardHi,
      dialHandColor: AppColors.green,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(26)),
    ),
    pageTransitionsTheme: const PageTransitionsTheme(builders: {
      TargetPlatform.android: FadeForwardsPageTransitionsBuilder(),
      TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
    }),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: AppColors.cardHi,
      contentTextStyle: ui(14, weight: FontWeight.w600),
      actionTextColor: AppColors.green,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: const BorderSide(color: AppColors.border),
      ),
    ),
  );
}

AppBar flatAppBar(String title, {List<Widget>? actions, Widget? titleWidget}) => AppBar(
      backgroundColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      iconTheme: const IconThemeData(color: AppColors.text),
      titleSpacing: 4,
      title: titleWidget ?? Text(title, style: heading(18)),
      actions: actions,
    );

InputDecoration fieldDeco({String? hint}) => InputDecoration(
      hintText: hint,
      hintStyle: ui(15, color: AppColors.faint),
      filled: true,
      fillColor: AppColors.cardHi,
      counterText: '',
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: const BorderSide(color: AppColors.border)),
      enabledBorder:
          OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: const BorderSide(color: AppColors.border)),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide(color: AppColors.text.withValues(alpha: 0.35), width: 1.2),
      ),
    );

/// Scaffold with the app's backdrop: a faint neutral light from the top.
class AppScaffold extends StatelessWidget {
  const AppScaffold({super.key, this.appBar, this.body});
  final PreferredSizeWidget? appBar;
  final Widget? body;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.bg,
      appBar: appBar,
      extendBodyBehindAppBar: false,
      body: Stack(
        children: [
          const Positioned.fill(child: IgnorePointer(child: Backdrop())),
          if (body != null) Positioned.fill(child: body!),
        ],
      ),
    );
  }
}

class Backdrop extends StatelessWidget {
  const Backdrop({super.key});

  @override
  Widget build(BuildContext context) => const DecoratedBox(
        decoration: BoxDecoration(
          gradient: RadialGradient(
            center: Alignment(0, -1.2),
            radius: 1.2,
            colors: [Color(0x14FFFFFF), Color(0x05FFFFFF), Color(0x00000000)],
            stops: [0, 0.45, 1],
          ),
        ),
      );
}

/// Card surface: flat graphite, a hairline border that is a touch lighter at the
/// top, and a soft drop shadow. [glow] tints the border faintly.
class Panel extends StatelessWidget {
  const Panel({super.key, required this.child, this.padding = const EdgeInsets.all(18), this.onTap, this.glow, this.radius = 22});
  final Widget child;
  final EdgeInsets padding;
  final VoidCallback? onTap;
  final Color? glow;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final r = BorderRadius.circular(radius);
    return Container(
      decoration: BoxDecoration(
        borderRadius: r,
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            (glow ?? Colors.white).withValues(alpha: glow == null ? 0.09 : 0.22),
            Colors.white.withValues(alpha: 0.03),
          ],
        ),
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.35), blurRadius: 24, offset: const Offset(0, 10))],
      ),
      padding: const EdgeInsets.all(1),
      child: Material(
        clipBehavior: Clip.antiAlias,
        borderRadius: BorderRadius.circular(radius - 1),
        color: AppColors.card,
        child: InkWell(
          onTap: onTap,
          splashColor: Colors.white.withValues(alpha: 0.04),
          highlightColor: Colors.white.withValues(alpha: 0.02),
          child: Padding(padding: padding, child: child),
        ),
      ),
    );
  }
}

class SectionLabel extends StatelessWidget {
  const SectionLabel(this.text, {super.key, this.trailing});
  final String text;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 30, bottom: 12, left: 2, right: 2),
      child: Row(
        children: [
          Text(text, style: heading(17)),
          const Spacer(),
          if (trailing != null) trailing!,
        ],
      ),
    );
  }
}

/// Small rounded label, e.g. "LV 4" or a species name.
class Chip2 extends StatelessWidget {
  const Chip2(this.text, {super.key, this.color = AppColors.green, this.filled = false});
  final String text;
  final Color color;
  final bool filled;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
        decoration: BoxDecoration(
          color: filled ? color : color.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(30),
          border: Border.all(color: color.withValues(alpha: filled ? 1 : 0.25)),
        ),
        child: Text(text.toUpperCase(),
            style: eyebrow(size: 9.5, color: filled ? AppColors.ink : color).copyWith(fontWeight: FontWeight.w700)),
      );
}

class XpBar extends StatelessWidget {
  const XpBar({super.key, required this.value, required this.color, this.height = 8});
  final double value;
  final Color color;
  final double height;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: height,
      decoration: BoxDecoration(
        color: AppColors.empty,
        borderRadius: BorderRadius.circular(height),
      ),
      child: Align(
        alignment: Alignment.centerLeft,
        child: FractionallySizedBox(
          widthFactor: value.clamp(0.03, 1.0),
          heightFactor: 1,
          child: Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(height),
              gradient: LinearGradient(colors: [Color.lerp(color, Colors.black, 0.1)!, color]),
            ),
          ),
        ),
      ),
    );
  }
}

/// The Hero Time logo (the launcher icon), as a rounded tile.
class AppLogo extends StatelessWidget {
  const AppLogo({super.key, this.size = 36});
  final double size;

  @override
  Widget build(BuildContext context) => ClipRRect(
        borderRadius: BorderRadius.circular(size * 0.28),
        child: Image.asset('assets/icon/app_icon.png', width: size, height: size, filterQuality: FilterQuality.medium),
      );
}

Future<String?> promptText(BuildContext context,
    {required String title, String initial = '', String? hint, int maxLines = 1, String action = 'Save'}) {
  final c = TextEditingController(text: initial);
  return showDialog<String>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title, style: heading(19)),
      content: TextField(
        controller: c,
        autofocus: true,
        maxLines: maxLines,
        minLines: 1,
        style: ui(15),
        decoration: fieldDeco(hint: hint).copyWith(fillColor: AppColors.card),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx), child: Text('Cancel', style: ui(14, color: AppColors.muted))),
        TextButton(
            onPressed: () => Navigator.pop(ctx, c.text),
            child: Text(action, style: ui(14, weight: FontWeight.w700, color: AppColors.green))),
      ],
    ),
  );
}

Future<bool> confirm(BuildContext context, {required String title, required String body, String action = 'Delete'}) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title, style: heading(19)),
      content: Text(body, style: ui(14, color: AppColors.muted, height: 1.45)),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text('Cancel', style: ui(14, color: AppColors.muted))),
        TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(action, style: ui(14, weight: FontWeight.w700, color: AppColors.danger))),
      ],
    ),
  );
  return ok ?? false;
}
