import 'package:flutter/material.dart';

/// A widget that pops (scales up and subtly elevates) when the cursor hovers over it.
/// Perfect for desktop, web, tablets, and cursor-driven interfaces.
class HoverPop extends StatefulWidget {
  const HoverPop({
    super.key,
    required this.child,
    this.scale = 1.15,
    this.duration = const Duration(milliseconds: 180),
    this.curve = Curves.easeOutBack,
    this.onTap,
    this.tooltip,
    this.enableShadow = false,
    this.shadowColor,
    this.padding,
    this.borderRadius,
  });

  final Widget child;
  final double scale;
  final Duration duration;
  final Curve curve;
  final VoidCallback? onTap;
  final String? tooltip;
  final bool enableShadow;
  final Color? shadowColor;
  final EdgeInsetsGeometry? padding;
  final BorderRadius? borderRadius;

  @override
  State<HoverPop> createState() => _HoverPopState();
}

class _HoverPopState extends State<HoverPop> {
  bool _isHovered = false;
  bool _isPressed = false;

  @override
  Widget build(BuildContext context) {
    final effectiveScale = _isPressed
        ? 0.95
        : _isHovered
            ? widget.scale
            : 1.0;

    Widget result = MouseRegion(
      cursor: widget.onTap != null
          ? SystemMouseCursors.click
          : SystemMouseCursors.basic,
      onEnter: (_) => setState(() => _isHovered = true),
      onExit: (_) => setState(() {
        _isHovered = false;
        _isPressed = false;
      }),
      child: GestureDetector(
        onTapDown: widget.onTap != null
            ? (_) => setState(() => _isPressed = true)
            : null,
        onTapUp: widget.onTap != null
            ? (_) => setState(() => _isPressed = false)
            : null,
        onTapCancel: widget.onTap != null
            ? () => setState(() => _isPressed = false)
            : null,
        onTap: widget.onTap,
        child: AnimatedScale(
          scale: effectiveScale,
          duration: widget.duration,
          curve: widget.curve,
          child: AnimatedContainer(
            duration: widget.duration,
            curve: widget.curve,
            padding: widget.padding,
            decoration: widget.enableShadow && _isHovered
                ? BoxDecoration(
                    borderRadius: widget.borderRadius ?? BorderRadius.circular(16),
                    boxShadow: [
                      BoxShadow(
                        color: widget.shadowColor ??
                            Colors.black.withValues(alpha: 0.12),
                        blurRadius: 18,
                        offset: const Offset(0, 6),
                      ),
                    ],
                  )
                : null,
            child: widget.child,
          ),
        ),
      ),
    );

    if (widget.tooltip != null && widget.tooltip!.isNotEmpty) {
      result = Tooltip(
        message: widget.tooltip!,
        child: result,
      );
    }

    return result;
  }
}

/// A circular or rounded icon button that pops smoothly on hover.
class HoverPopIconButton extends StatelessWidget {
  const HoverPopIconButton({
    super.key,
    required this.icon,
    required this.onPressed,
    this.tooltip,
    this.size = 44,
    this.iconSize = 22,
    this.backgroundColor = Colors.white,
    this.iconColor,
    this.elevation = 3,
    this.border,
    this.keyName,
  });

  final Widget icon;
  final VoidCallback? onPressed;
  final String? tooltip;
  final double size;
  final double iconSize;
  final Color backgroundColor;
  final Color? iconColor;
  final double elevation;
  final BoxBorder? border;
  final Key? keyName;

  @override
  Widget build(BuildContext context) {
    return HoverPop(
      scale: 1.14,
      tooltip: tooltip,
      onTap: onPressed,
      child: Container(
        key: keyName,
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: backgroundColor,
          shape: BoxShape.circle,
          border: border,
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.06),
              blurRadius: 10,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Center(
          child: IconTheme(
            data: IconThemeData(
              size: iconSize,
              color: iconColor ?? Theme.of(context).colorScheme.onSurface,
            ),
            child: icon,
          ),
        ),
      ),
    );
  }
}

/// Macro nutrient pill icon with hover pop and labeled values (Carbs, Fats, Protein).
class HoverMacroPill extends StatelessWidget {
  const HoverMacroPill({
    super.key,
    required this.icon,
    required this.label,
    required this.value,
    required this.color,
  });

  final Widget icon;
  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return HoverPop(
      scale: 1.12,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(18),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.04),
              blurRadius: 12,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            icon,
            const SizedBox(height: 6),
            Text(
              value,
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w800,
                color: Color(0xFF1C1E1A),
              ),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              style: const TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: Color(0xFF7E8178),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
