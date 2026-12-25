import 'dart:math' as math;
import 'package:flutter/material.dart';

class BisonMark extends StatelessWidget {
  const BisonMark(this.size, {super.key});
  final double size;
  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    decoration: const BoxDecoration(
      shape: BoxShape.circle,
      color: Colors.white,
      boxShadow: [
        BoxShadow(
          color: Color(0x180050AA),
          blurRadius: 32,
          offset: Offset(0, 10),
        ),
      ],
    ),
    clipBehavior: Clip.antiAlias,
    child: Transform.scale(
      scale: 1.44,
      child: Image.asset(
        'assets/images/bisonstechs_logo.png',
        excludeFromSemantics: true,
        filterQuality: FilterQuality.high,
      ),
    ),
  );
}

/// Traces echo the connections around the bison in the brand mark.
class CircuitArt extends CustomPainter {
  const CircuitArt({this.progress = 1, this.dark = false});
  final double progress;
  final bool dark;
  @override
  void paint(Canvas canvas, Size size) {
    final color = dark ? const Color(0xFF55DDFF) : const Color(0xFF0078CB);
    final pen = Paint()
      ..color = color.withValues(alpha: dark ? 0.22 : .16)
      ..strokeWidth = 1.3
      ..style = PaintingStyle.stroke;
    final scale = math.min(size.width / 390, 1.5);
    for (final mirrored in [false, true]) {
      canvas.save();
      if (mirrored) {
        canvas.translate(size.width, size.height);
        canvas.rotate(math.pi);
      }
      canvas.scale(scale);
      for (int i = 0; i < 5; i++) {
        final y = 48.0 + i * 27;
        final x = [105.0, 78.0, 86.0, 36.0, 16.0][i];
        final path = Path()
          ..moveTo(0, y)
          ..lineTo(x, y)
          ..relativeLineTo(31, -31)
          ..relativeLineTo(i.isEven ? 43 : 12, 0);
        final segment = path.computeMetrics().first;
        final length = segment.length * ((progress * 1.4 - i * .1).clamp(0, 1));
        if (length <= 0) continue;
        canvas.drawPath(segment.extractPath(0, length), pen);
        final tip = segment.getTangentForOffset(length)!.position;
        canvas.drawCircle(
          tip,
          3,
          Paint()..color = color.withValues(alpha: progress < .95 ? 0.8 : .38),
        );
      }
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(CircuitArt old) =>
      old.progress != progress || old.dark != dark;
}

class MarkOrbit extends CustomPainter {
  const MarkOrbit(this.t);
  final double t;
  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final ring = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round;
    for (final side in [-1, 1]) {
      final radius = size.width / 2 - (side == 1 ? 4 : 13);
      final rect = Rect.fromCircle(center: center, radius: radius);
      canvas.drawCircle(center, radius, ring..color = const Color(0x19007AC9));
      final angle = side * (t * math.pi * 1.4 + .6);
      final color = side == 1
          ? const Color(0xFF00CDEB)
          : const Color(0xFF0063BE);
      canvas.drawArc(
        rect,
        angle - side * t * 1.6,
        side * t * 1.6,
        false,
        ring..color = color,
      );
      canvas.drawCircle(
        center + Offset.fromDirection(angle, radius),
        3.5,
        Paint()..color = color,
      );
    }
  }

  @override
  bool shouldRepaint(MarkOrbit old) => old.t != t;
}
