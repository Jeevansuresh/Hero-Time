import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Clay palette: cream paper, terracotta and olive. Olive means done or going
/// well, clay (terracotta) means missed or needs attention. See the design spec.
class AppColors {
  // Clay tokens.
  static const bg = Color(0xFFF5F0E1);
  static const surface = Color(0xFFFFFCF5);
  static const line = Color(0xFFE6DCC6);
  static const text = Color(0xFF2B2420); // "ink" in the spec
  static const muted = Color(0xFF6B5E52);
  static const clay = Color(0xFFA34B26);
  static const claySoft = Color(0xFFF1DCCB);
  static const clayDeep = Color(0xFF8A3D1C);
  static const olive = Color(0xFF4D5B26);
  static const oliveSoft = Color(0xFFE2E5CC);
  static const onAccent = Color(0xFFFFFCF5);

  // Older names, mapped onto the Clay tokens so every screen picks them up.
  static const card = surface;
  static const cardHi = surface;
  static const border = line;
  static const empty = Color(0xFFECE4D2);
  static const faint = Color(0xFF8C7F72); // decorative and large text only
  static const danger = clay;
  static const warn = Color(0xFF8F5E12);
  static const green = olive;
  static const watch = Color(0xFF6E8B6A);
  static const steel = Color(0xFF8C7F72);
  static const ink = onAccent; // text and icons on an olive or clay fill
}

/// Warm brown shadow used for the single elevation level.
const warmShadow = [
  BoxShadow(color: Color(0x0F502E14), blurRadius: 2, offset: Offset(0, 1)),
  BoxShadow(color: Color(0x0D502E14), blurRadius: 16, offset: Offset(0, 6)),
];

/// Habit colours, earthy so they sit on cream. Later ones unlock as you level up.
const habitPalette = <int>[
  0xFF4D5B26, // olive
  0xFFA34B26, // terracotta
  0xFFB7791F, // ochre
  0xFF4A6378, // slate blue
  0xFF7A4B63, // plum
  0xFF6E8B6A, // sage
  0xFF9C4221, // rust
  0xFF556B2F, // moss
  0xFFA08A5E, // sand
  0xFF3F3A36, // charcoal
];
const paletteUnlockLevel = <int>[1, 1, 1, 1, 1, 3, 5, 8, 12, 16];

/// The bright palette from before the Clay redesign, so stored habits can be moved
/// onto the matching earthy colour.
const legacyHabitPalette = <int>[
  0xFFC0D72D, 0xFF4CBF45, 0xFFFF6A1A, 0xFF3FA9FF, 0xFFFF4D4D,
  0xFF3BE3B8, 0xFFFF9F43, 0xFF5FB2D9, 0xFFCFC8FF, 0xFFF2F6EF,
];
int migrateHabitColor(int c) {
  final i = legacyHabitPalette.indexOf(c);
  return i < 0 ? c : habitPalette[i];
}

/// Display type: Playfair Display, the serif that carries the app's voice.
TextStyle heading(double size, {FontWeight weight = FontWeight.w600, Color color = AppColors.text, FontStyle? style}) =>
    GoogleFonts.playfairDisplay(fontSize: size, fontWeight: weight, color: color, height: 1.2, fontStyle: style);

TextStyle ui(double size,
        {FontWeight weight = FontWeight.w500, Color color = AppColors.text, double? height, double? spacing}) =>
    GoogleFonts.inter(fontSize: size, fontWeight: weight, color: color, height: height, letterSpacing: spacing);

/// Small uppercase tracking label (the "eyebrow" above numbers and sections).
TextStyle eyebrow({Color color = AppColors.muted, double size = 11}) =>
    GoogleFonts.inter(fontSize: size, fontWeight: FontWeight.w600, color: color, letterSpacing: 0.9);

ThemeData buildTheme() {
  final base = ThemeData(brightness: Brightness.light, useMaterial3: true);
  return ThemeData(
    useMaterial3: true,
    brightness: Brightness.light,
    scaffoldBackgroundColor: AppColors.bg,
    colorScheme: const ColorScheme.light(
      primary: AppColors.olive,
      onPrimary: AppColors.onAccent,
      secondary: AppColors.clay,
      onSecondary: AppColors.onAccent,
      surface: AppColors.surface,
      onSurface: AppColors.text,
      onSurfaceVariant: AppColors.muted,
      outline: AppColors.line,
      error: AppColors.clay,
    ),
    textTheme: GoogleFonts.interTextTheme(base.textTheme).apply(bodyColor: AppColors.text, displayColor: AppColors.text),
    splashFactory: InkRipple.splashFactory,
    iconTheme: const IconThemeData(color: AppColors.muted),
    dividerTheme: const DividerThemeData(color: AppColors.border, thickness: 1, space: 1),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? AppColors.onAccent : AppColors.muted),
      trackColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? AppColors.olive : AppColors.empty),
      trackOutlineColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? AppColors.olive : AppColors.line),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: AppColors.surface,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
    ),
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: AppColors.surface,
      surfaceTintColor: Colors.transparent,
      dragHandleColor: AppColors.line,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
    ),
    datePickerTheme: DatePickerThemeData(
      backgroundColor: AppColors.surface,
      surfaceTintColor: Colors.transparent,
      headerBackgroundColor: AppColors.bg,
      headerForegroundColor: AppColors.text,
      rangeSelectionBackgroundColor: AppColors.oliveSoft,
      rangePickerBackgroundColor: AppColors.bg,
      rangePickerSurfaceTintColor: Colors.transparent,
      rangePickerHeaderBackgroundColor: AppColors.bg,
      rangePickerHeaderForegroundColor: AppColors.text,
    ),
    progressIndicatorTheme: const ProgressIndicatorThemeData(color: AppColors.clay),
    textSelectionTheme: const TextSelectionThemeData(cursorColor: AppColors.clay, selectionHandleColor: AppColors.clay),
    timePickerTheme: TimePickerThemeData(
      backgroundColor: AppColors.surface,
      dialHandColor: AppColors.clay,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(26)),
    ),
    pageTransitionsTheme: const PageTransitionsTheme(builders: {
      TargetPlatform.android: FadeForwardsPageTransitionsBuilder(),
      TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
    }),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: AppColors.text,
      contentTextStyle: ui(14, weight: FontWeight.w600, color: AppColors.bg),
      actionTextColor: AppColors.claySoft,
      elevation: 0,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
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
      fillColor: AppColors.surface,
      counterText: '',
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: const BorderSide(color: AppColors.border)),
      enabledBorder:
          OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: const BorderSide(color: AppColors.border)),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(color: AppColors.clay, width: 1.4),
      ),
    );

/// Scaffold on the cream paper background.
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
  Widget build(BuildContext context) => const SizedBox.shrink(); // flat paper, no glow
}

/// Card surface: flat warm paper with the single soft shadow. [glow] fills the
/// card with a soft tint instead (oliveSoft for wins, claySoft for warnings).
class Panel extends StatelessWidget {
  const Panel({super.key, required this.child, this.padding = const EdgeInsets.all(18), this.onTap, this.glow, this.radius = 20});
  final Widget child;
  final EdgeInsets padding;
  final VoidCallback? onTap;
  final Color? glow;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final r = BorderRadius.circular(radius);
    return Container(
      decoration: BoxDecoration(borderRadius: r, boxShadow: glow == null ? warmShadow : null),
      child: Material(
        clipBehavior: Clip.antiAlias,
        borderRadius: r,
        color: glow ?? AppColors.surface,
        child: InkWell(
          onTap: onTap,
          splashColor: AppColors.clay.withValues(alpha: 0.06),
          highlightColor: AppColors.clay.withValues(alpha: 0.03),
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
      padding: const EdgeInsets.only(top: 28, bottom: 12, left: 4, right: 4),
      child: Row(
        children: [
          Text(text, style: heading(19)),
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
          color: filled ? color : color.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(30),
        ),
        child: Text(text,
            style: ui(11.5, weight: FontWeight.w600, color: filled ? AppColors.onAccent : Color.lerp(color, Colors.black, 0.15)!)),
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
              color: color,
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
        borderRadius: BorderRadius.circular(size / 2),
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
        decoration: fieldDeco(hint: hint).copyWith(fillColor: AppColors.bg),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx), child: Text('Cancel', style: ui(14, color: AppColors.muted))),
        TextButton(
            onPressed: () => Navigator.pop(ctx, c.text),
            child: Text(action, style: ui(14, weight: FontWeight.w700, color: AppColors.olive))),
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
