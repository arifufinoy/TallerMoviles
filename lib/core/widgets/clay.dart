import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../theme/clay_theme.dart';

/// Aclara (t > 0) u oscurece (t < 0) un color.
Color _shade(Color c, double t) => t >= 0
    ? Color.lerp(c, Colors.white, t)!
    : Color.lerp(c, const Color(0xFF1B1640), -t)!;

/// Superficie de "plastilina".
///
/// Flutter no tiene sombras interiores (inset), así que se combinan:
///  1. Sombra exterior difusa del color de la superficie (profundidad).
///  2. Sombra blanca arriba-izquierda (luz).
///  3. Degradado de fondo: brillo arriba-izquierda → sombra abajo-derecha,
///     que da el efecto "inflado" (simula las sombras interiores).
class ClayContainer extends StatelessWidget {
  final Widget child;
  final Color color;
  final double radius;
  final EdgeInsetsGeometry padding;
  final double depth;

  /// Hundida (para campos de texto): sin sombra exterior grande.
  final bool inset;
  final double? width;
  final double? height;

  const ClayContainer({
    super.key,
    required this.child,
    this.color = ClayColors.surface,
    this.radius = 28,
    this.padding = const EdgeInsets.all(20),
    this.depth = 1,
    this.inset = false,
    this.width,
    this.height,
  });

  @override
  Widget build(BuildContext context) {
    final r = BorderRadius.circular(radius);
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        borderRadius: r,
        // El degradado (brillo arriba-izquierda → sombra abajo-derecha) va
        // en el fondo, debajo del contenido, para no lavar los textos.
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: inset
              ? [_shade(color, -0.07), color, _shade(color, 0.35)]
              : [_shade(color, 0.35), color, _shade(color, -0.06)],
          stops: const [0, 0.45, 1],
        ),
        boxShadow: inset
            ? [
                BoxShadow(
                  color: Colors.white.withValues(alpha: 0.9),
                  offset: const Offset(2, 3),
                  blurRadius: 4,
                ),
              ]
            : [
                BoxShadow(
                  color: _shade(color, -0.35).withValues(alpha: 0.28),
                  offset: Offset(10 * depth, 14 * depth),
                  blurRadius: 28 * depth,
                ),
                BoxShadow(
                  color: Colors.white.withValues(alpha: 0.9),
                  offset: Offset(-6 * depth, -6 * depth),
                  blurRadius: 16 * depth,
                ),
              ],
      ),
      padding: padding,
      child: child,
    );
  }
}

/// Botón clay con efecto de "aplastarse" al presionarlo.
class ClayButton extends StatefulWidget {
  final String label;
  final IconData? icon;
  final VoidCallback? onPressed;
  final Color color;
  final Color foreground;
  final bool expanded;
  final bool loading;
  final double height;

  const ClayButton({
    super.key,
    required this.label,
    this.icon,
    this.onPressed,
    this.color = ClayColors.primary,
    this.foreground = Colors.white,
    this.expanded = true,
    this.loading = false,
    this.height = 58,
  });

  @override
  State<ClayButton> createState() => _ClayButtonState();
}

class _ClayButtonState extends State<ClayButton> {
  bool _pressed = false;

  bool get _enabled => widget.onPressed != null && !widget.loading;

  void _set(bool v) {
    if (_enabled && _pressed != v) setState(() => _pressed = v);
  }

  @override
  Widget build(BuildContext context) {
    final color = _enabled ? widget.color : _shade(widget.color, 0.45);
    final content = Row(
      mainAxisSize: MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (widget.loading)
          SizedBox(
            width: 20,
            height: 20,
            child: CircularProgressIndicator(
              strokeWidth: 2.5,
              color: widget.foreground,
            ),
          )
        else if (widget.icon != null)
          Icon(widget.icon, color: widget.foreground, size: 22),
        if (widget.icon != null || widget.loading) const SizedBox(width: 10),
        Flexible(
          child: Text(
            widget.label,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: widget.foreground,
              fontWeight: FontWeight.w800,
              fontSize: 16,
            ),
          ),
        ),
      ],
    );

    return Semantics(
      button: true,
      enabled: _enabled,
      label: widget.label,
      child: GestureDetector(
        onTapDown: (_) => _set(true),
        onTapUp: (_) => _set(false),
        onTapCancel: () => _set(false),
        onTap: _enabled
            ? () {
                HapticFeedback.lightImpact();
                widget.onPressed!();
              }
            : null,
        child: AnimatedScale(
          scale: _pressed ? 0.96 : 1,
          duration: const Duration(milliseconds: 110),
          child: SizedBox(
            width: widget.expanded ? double.infinity : null,
            height: widget.height,
            child: ClayContainer(
              color: color,
              radius: widget.height / 2,
              depth: _pressed ? 0.35 : 0.8,
              padding: const EdgeInsets.symmetric(horizontal: 22),
              child: Center(child: content),
            ),
          ),
        ),
      ),
    );
  }
}

/// Botón redondo con icono (atrás, ajustes...).
class ClayIconButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback? onPressed;
  final Color color;
  final Color iconColor;
  final String? tooltip;
  final double size;

  const ClayIconButton({
    super.key,
    required this.icon,
    this.onPressed,
    this.color = ClayColors.surface,
    this.iconColor = ClayColors.ink,
    this.tooltip,
    this.size = 48,
  });

  @override
  Widget build(BuildContext context) {
    final button = GestureDetector(
      onTap: onPressed,
      child: ClayContainer(
        color: color,
        radius: size / 2,
        depth: 0.5,
        width: size,
        height: size,
        padding: EdgeInsets.zero,
        child: Icon(icon, color: iconColor, size: size * 0.48),
      ),
    );
    return tooltip == null ? button : Tooltip(message: tooltip!, child: button);
  }
}

/// Círculo clay con un icono de color (decoración de tarjetas).
class ClayIconBadge extends StatelessWidget {
  final IconData icon;
  final Color color;
  final Color iconColor;
  final double size;

  const ClayIconBadge({
    super.key,
    required this.icon,
    required this.color,
    required this.iconColor,
    this.size = 52,
  });

  @override
  Widget build(BuildContext context) {
    return ClayContainer(
      color: color,
      radius: size / 2,
      depth: 0.4,
      width: size,
      height: size,
      padding: EdgeInsets.zero,
      child: Icon(icon, color: iconColor, size: size * 0.5),
    );
  }
}

/// Chip seleccionable (tipo de actividad, filtros).
class ClayChoiceChip extends StatelessWidget {
  final String label;
  final IconData? icon;
  final bool selected;
  final VoidCallback onTap;
  final Color selectedColor;

  const ClayChoiceChip({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
    this.icon,
    this.selectedColor = ClayColors.primary,
  });

  @override
  Widget build(BuildContext context) {
    final fg = selected ? Colors.white : ClayColors.ink;
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        child: ClayContainer(
          color: selected ? selectedColor : ClayColors.surface,
          radius: 22,
          depth: selected ? 0.55 : 0.3,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[
                Icon(icon, size: 18, color: fg),
                const SizedBox(width: 6),
              ],
              Text(
                label,
                style: TextStyle(color: fg, fontWeight: FontWeight.w700),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Campo de texto hundido en la plastilina.
class ClayTextField extends StatelessWidget {
  final TextEditingController controller;
  final String label;
  final String? hint;
  final IconData? icon;
  final TextInputType? keyboardType;
  final String? Function(String?)? validator;
  final int maxLines;
  final int? maxLength;
  final String? suffix;
  final List<TextInputFormatter>? inputFormatters;

  const ClayTextField({
    super.key,
    required this.controller,
    required this.label,
    this.hint,
    this.icon,
    this.keyboardType,
    this.validator,
    this.maxLines = 1,
    this.maxLength,
    this.suffix,
    this.inputFormatters,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 8, bottom: 8),
          child: Text(
            label,
            style: const TextStyle(
              fontWeight: FontWeight.w700,
              color: ClayColors.ink,
            ),
          ),
        ),
        ClayContainer(
          inset: true,
          color: const Color(0xFFE6E8F6),
          radius: 20,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
          child: TextFormField(
            controller: controller,
            keyboardType: keyboardType,
            validator: validator,
            maxLines: maxLines,
            maxLength: maxLength,
            inputFormatters: inputFormatters,
            style: const TextStyle(
              fontWeight: FontWeight.w600,
              color: ClayColors.ink,
            ),
            decoration: InputDecoration(
              border: InputBorder.none,
              hintText: hint,
              counterText: '',
              suffixText: suffix,
              icon: icon == null
                  ? null
                  : Icon(icon, color: ClayColors.inkSoft, size: 20),
              errorStyle: const TextStyle(color: ClayColors.red),
            ),
          ),
        ),
      ],
    );
  }
}

/// Pantalla base: fondo pastel con "burbujas" decorativas y cabecera clay.
class ClayScaffold extends StatelessWidget {
  final String title;
  final String? subtitle;
  final Widget body;
  final List<Widget> actions;
  final Widget? floatingActionButton;
  final bool showBack;

  const ClayScaffold({
    super.key,
    required this.title,
    required this.body,
    this.subtitle,
    this.actions = const [],
    this.floatingActionButton,
    this.showBack = true,
  });

  @override
  Widget build(BuildContext context) {
    final canPop = showBack && Navigator.of(context).canPop();
    return Scaffold(
      backgroundColor: ClayColors.background,
      floatingActionButton: floatingActionButton,
      body: Stack(
        children: [
          const _Bubble(
            top: -60,
            right: -40,
            size: 200,
            color: ClayColors.lilac,
          ),
          const _Bubble(
            top: 260,
            left: -70,
            size: 160,
            color: ClayColors.peach,
          ),
          const _Bubble(
            bottom: -50,
            right: -30,
            size: 180,
            color: ClayColors.mint,
          ),
          SafeArea(
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 8),
                  child: Row(
                    children: [
                      if (canPop) ...[
                        ClayIconButton(
                          icon: Icons.arrow_back_rounded,
                          tooltip: 'Atrás',
                          onPressed: () => Navigator.of(context).maybePop(),
                        ),
                        const SizedBox(width: 14),
                      ],
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              title,
                              style: Theme.of(context).textTheme.titleLarge,
                            ),
                            if (subtitle != null)
                              Text(
                                subtitle!,
                                style: Theme.of(context).textTheme.bodyMedium,
                              ),
                          ],
                        ),
                      ),
                      for (final a in actions) ...[
                        const SizedBox(width: 10),
                        a,
                      ],
                    ],
                  ),
                ),
                Expanded(child: body),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Bubble extends StatelessWidget {
  final double? top, left, right, bottom;
  final double size;
  final Color color;

  const _Bubble({
    this.top,
    this.left,
    this.right,
    this.bottom,
    required this.size,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Positioned(
      top: top,
      left: left,
      right: right,
      bottom: bottom,
      child: IgnorePointer(
        child: Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: RadialGradient(
              center: const Alignment(-0.3, -0.3),
              colors: [_shade(color, 0.4), color.withValues(alpha: 0.7)],
            ),
          ),
        ),
      ),
    );
  }
}

/// Dato grande con su etiqueta (pasos, km, min...).
class ClayStat extends StatelessWidget {
  final String value;
  final String label;
  final Color color;
  final IconData? icon;

  const ClayStat({
    super.key,
    required this.value,
    required this.label,
    this.color = ClayColors.ink,
    this.icon,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (icon != null) Icon(icon, color: color, size: 22),
        Text(
          value,
          style: TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.w800,
            color: color,
          ),
        ),
        Text(
          label,
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 12, color: ClayColors.inkSoft),
        ),
      ],
    );
  }
}

/// Muestra un SnackBar con estilo clay.
void showClaySnack(
  BuildContext context,
  String message, {
  bool error = false,
  SnackBarAction? action,
}) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text(
          message,
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
        backgroundColor: error ? ClayColors.red : ClayColors.ink,
        action: action,
      ),
    );
}
