import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/clay_theme.dart';
import '../../domain/entities/location_point.dart';

/// Dibuja la ruta GPS escalada al espacio disponible (sin mapa externo).
class RoutePainter extends CustomPainter {
  final List<LocationPoint> points;

  RoutePainter(this.points);

  @override
  void paint(Canvas canvas, Size size) {
    if (points.length < 2) return;

    // Cuadrícula suave de fondo
    final grid = Paint()
      ..color = ClayColors.lilac.withValues(alpha: 0.6)
      ..strokeWidth = 1;
    for (double x = 0; x < size.width; x += 28) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), grid);
    }
    for (double y = 0; y < size.height; y += 28) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), grid);
    }

    // Proyección equirectangular local: corrige la longitud por cos(lat)
    // para que la ruta no salga "estirada".
    final lat0 = points.first.latitude * math.pi / 180;
    final kx = math.cos(lat0);
    final xs = points.map((p) => p.longitude * kx).toList();
    final ys = points.map((p) => p.latitude).toList();
    final minX = xs.reduce(math.min), maxX = xs.reduce(math.max);
    final minY = ys.reduce(math.min), maxY = ys.reduce(math.max);
    final spanX = math.max(maxX - minX, 1e-6);
    final spanY = math.max(maxY - minY, 1e-6);

    const pad = 24.0;
    final w = size.width - pad * 2, h = size.height - pad * 2;
    final scale = math.min(w / spanX, h / spanY);
    final offX = pad + (w - spanX * scale) / 2;
    final offY = pad + (h - spanY * scale) / 2;

    Offset map(int i) => Offset(
      offX + (xs[i] - minX) * scale,
      offY + (maxY - ys[i]) * scale, // latitud crece hacia arriba
    );

    final path = Path()..moveTo(map(0).dx, map(0).dy);
    for (var i = 1; i < points.length; i++) {
      path.lineTo(map(i).dx, map(i).dy);
    }

    // Sombra "clay" bajo la línea
    canvas.drawPath(
      path.shift(const Offset(2, 4)),
      Paint()
        ..color = ClayColors.primaryDeep.withValues(alpha: 0.18)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 9
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4),
    );
    canvas.drawPath(
      path,
      Paint()
        ..shader = const LinearGradient(
          colors: [ClayColors.blue, ClayColors.primary],
        ).createShader(Offset.zero & size)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 7
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );

    _dot(canvas, map(0), ClayColors.green);
    _dot(canvas, map(points.length - 1), ClayColors.red);
  }

  void _dot(Canvas canvas, Offset c, Color color) {
    canvas.drawCircle(
      c + const Offset(1, 2),
      10,
      Paint()..color = color.withValues(alpha: 0.25),
    );
    canvas.drawCircle(c, 10, Paint()..color = Colors.white);
    canvas.drawCircle(c, 6.5, Paint()..color = color);
  }

  @override
  bool shouldRepaint(RoutePainter old) => old.points != points;
}
