import 'package:flutter/material.dart';

import '../brand/app_brand.dart';

/// Vector mark shared with the adaptive Android launcher icon.
class InjectorMark extends StatelessWidget {
  const InjectorMark({super.key, this.size = 44});

  final double size;

  @override
  Widget build(BuildContext context) => Semantics(
        label: AppBrand.name,
        image: true,
        child: Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            color: const Color(0xFF0D1115),
            borderRadius: BorderRadius.circular(size * .27),
            border: Border.all(color: const Color(0xFF303A32)),
          ),
          child: CustomPaint(painter: _MarkPainter()),
        ),
      );
}

class _MarkPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 108, size.height / 108);
    final path = Path()
      ..moveTo(38, 28)
      ..lineTo(77, 28)
      ..lineTo(77, 42)
      ..lineTo(44, 42)
      ..lineTo(39, 47)
      ..lineTo(64, 47)
      ..lineTo(80, 63)
      ..lineTo(80, 70)
      ..lineTo(66, 84)
      ..lineTo(27, 84)
      ..lineTo(27, 70)
      ..lineTo(60, 70)
      ..lineTo(65, 65)
      ..lineTo(40, 65)
      ..lineTo(24, 49)
      ..lineTo(24, 42)
      ..close();
    canvas.drawPath(path, Paint()..color = const Color(0xFFC1F36B));
  }

  @override
  bool shouldRepaint(covariant _MarkPainter oldDelegate) => false;
}
