import 'dart:math' as math;

import 'package:flutter/material.dart';

///Otomatik kullanımı açık itemin çevresinde dönen altın ışık.
class AutoUseBorder extends StatefulWidget {
  const AutoUseBorder({super.key});

  @override
  State<AutoUseBorder> createState() => _AutoUseBorderState();
}

class _AutoUseBorderState extends State<AutoUseBorder> with SingleTickerProviderStateMixin {
  ///Işık 2 saniyede bir tur atar
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 2),
  )..repeat();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    //Her karede sadece çerçeve çizilir, envanterin geri kalanı çizilmez
    return RepaintBoundary(
      child: CustomPaint(painter: _AutoUseBorderPainter(_controller)),
    );
  }
}

class _AutoUseBorderPainter extends CustomPainter {
  _AutoUseBorderPainter(this.rotation) : super(repaint: rotation);

  ///0.0 = tur başı, 1.0 = tur sonu
  final Animation<double> rotation;

  static const double _width = 2;
  static const _darkGold = Color(0xFF9A6A00);
  static const _brightGold = Color(0xFFFFF3B0);

  final Paint _paint = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = _width;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    _paint.shader = SweepGradient(
      colors: const [_darkGold, _darkGold, Colors.amber, _brightGold, _darkGold],
      stops: const [0, 0.45, 0.75, 0.95, 1],
      transform: GradientRotation(rotation.value * 2 * math.pi),
    ).createShader(rect);
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect.deflate(_width / 2), const Radius.circular(4)),
      _paint,
    );
  }

  @override
  bool shouldRepaint(_AutoUseBorderPainter oldDelegate) => oldDelegate.rotation != rotation;
}
