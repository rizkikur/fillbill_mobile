import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

abstract final class FavoriteScreenStyle {
  static const primary = Color(0xFF0F766E);
  static const primaryTint = Color(0xFFD6F8F2);
  static const background = Color(0xFFF8FAFC);
  static const foreground = Color(0xFF0F172A);
  static const muted = Color(0xFF475569);
  static const border = Color(0xFFE2E8F0);
  static const inputBorder = Color(0xFFCBD5E1);

  static TextStyle text(
    double size, {
    FontWeight weight = FontWeight.w400,
    Color color = foreground,
  }) => GoogleFonts.inter(fontSize: size, fontWeight: weight, color: color);

  static TextStyle number(double size, {Color color = foreground}) =>
      GoogleFonts.jetBrainsMono(
        fontSize: size,
        fontWeight: FontWeight.w500,
        color: color,
      );

  static AppBar header(String title, {required VoidCallback? onBack}) {
    return AppBar(
      toolbarHeight: 76,
      foregroundColor: foreground,
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.transparent,
      scrolledUnderElevation: 0,
      titleSpacing: 12,
      centerTitle: false,
      leadingWidth: 64,
      shape: const Border(bottom: BorderSide(color: border)),
      leading: Padding(
        padding: const EdgeInsets.only(left: 16),
        child: Center(
          child: IconButton.outlined(
            tooltip: 'Kembali',
            onPressed: onBack,
            style: IconButton.styleFrom(
              fixedSize: const Size.square(48),
              side: const BorderSide(color: border),
              foregroundColor: foreground,
            ),
            icon: const Icon(Icons.arrow_back),
          ),
        ),
      ),
      title: Text(title, style: text(20, weight: FontWeight.w600)),
    );
  }

  static InputDecoration input({String? hint, Widget? prefix, Widget? suffix}) {
    final outline = OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: const BorderSide(color: inputBorder),
    );
    return InputDecoration(
      filled: true,
      fillColor: Colors.white,
      hintText: hint,
      hintStyle: text(16, color: muted),
      prefixIcon: prefix,
      suffixIcon: suffix,
      isDense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
      border: outline,
      enabledBorder: outline,
      focusedBorder: outline.copyWith(
        borderSide: const BorderSide(color: primary, width: 1.5),
      ),
    );
  }
}

class FavoriteActionBar extends StatelessWidget {
  const FavoriteActionBar({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(top: BorderSide(color: FavoriteScreenStyle.border)),
      ),
      child: SafeArea(
        top: false,
        minimum: const EdgeInsets.all(16),
        child: SizedBox(
          width: double.infinity,
          child: FilledButton(
            onPressed: onPressed,
            style: FilledButton.styleFrom(
              minimumSize: const Size(0, 48),
              backgroundColor: FavoriteScreenStyle.primary,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              textStyle: FavoriteScreenStyle.text(16, weight: FontWeight.w600),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (icon != null) ...[
                  Icon(icon, size: 20),
                  const SizedBox(width: 4),
                ],
                Flexible(child: Text(label, textAlign: TextAlign.center)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class FavoriteFilterChip extends StatelessWidget {
  const FavoriteFilterChip({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
    this.icon,
  });

  final String label;
  final bool selected;
  final VoidCallback? onTap;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final background = selected
        ? FavoriteScreenStyle.primaryTint
        : Colors.white;
    final foreground = selected
        ? const Color(0xFF00201D)
        : FavoriteScreenStyle.foreground;
    final borderColor = selected
        ? FavoriteScreenStyle.primary
        : FavoriteScreenStyle.border;

    return Semantics(
      selected: selected,
      child: OutlinedButton(
        onPressed: onTap,
        style: ButtonStyle(
          minimumSize: const WidgetStatePropertyAll(Size(0, 40)),
          padding: WidgetStatePropertyAll(
            EdgeInsets.symmetric(
              horizontal: icon == null ? 16 : 12,
              vertical: 8,
            ),
          ),
          visualDensity: VisualDensity.standard,
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          shape: const WidgetStatePropertyAll(StadiumBorder()),
          side: WidgetStateProperty.resolveWith(
            (states) => BorderSide(
              color: states.contains(WidgetState.focused)
                  ? FavoriteScreenStyle.primary
                  : borderColor,
            ),
          ),
          backgroundColor: WidgetStatePropertyAll(background),
          foregroundColor: WidgetStatePropertyAll(foreground),
          overlayColor: const WidgetStatePropertyAll(Colors.transparent),
          elevation: const WidgetStatePropertyAll(0),
          surfaceTintColor: const WidgetStatePropertyAll(Colors.transparent),
          shadowColor: const WidgetStatePropertyAll(Colors.transparent),
          splashFactory: NoSplash.splashFactory,
          textStyle: WidgetStatePropertyAll(
            FavoriteScreenStyle.text(
              14,
              weight: FontWeight.w500,
              color: foreground,
            ).copyWith(height: 18 / 14),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            if (icon != null) ...[
              Icon(
                icon,
                size: 16,
                color: selected
                    ? FavoriteScreenStyle.primary
                    : FavoriteScreenStyle.muted,
              ),
              const SizedBox(width: 4),
            ],
            Text(label),
          ],
        ),
      ),
    );
  }
}
