import 'package:material_ui/material_ui.dart';

/// Emblem geometris busur tradisional Turkish untuk header aplikasi.
class KemanBowMark extends StatelessWidget {
  const KemanBowMark({super.key, this.size = 40});

  final double size;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(painter: _BowMarkPainter()),
    );
  }
}

class _BowMarkPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 36.0;
    final rect = Rect.fromLTWH(1 * s, 1 * s, 34 * s, 34 * s);
    final rrect = RRect.fromRectAndRadius(rect, Radius.circular(9 * s));

    final bgPaint = Paint()..color = const Color(0xFF1D1B17);
    final borderPaint = Paint()
      ..color = const Color(0x73D4A259)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2 * s;
    canvas.drawRRect(rrect, bgPaint);
    canvas.drawRRect(rrect, borderPaint);

    // String
    final stringPaint = Paint()
      ..color = const Color(0x8CECE8DF)
      ..strokeWidth = 1.2 * s;
    canvas.drawLine(Offset(12.5 * s, 8.5 * s), Offset(12.5 * s, 27.5 * s), stringPaint);

    // Bow arc
    final bowPath = Path()
      ..moveTo(12.5 * s, 8.5 * s)
      ..cubicTo(20.5 * s, 11.5 * s, 20.5 * s, 24.5 * s, 12.5 * s, 27.5 * s);
    final bowPaint = Paint()
      ..color = const Color(0xFFD4A259)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.2 * s
      ..strokeCap = StrokeCap.round;
    canvas.drawPath(bowPath, bowPaint);

    // Arrow shaft & tip
    final arrowPaint = Paint()
      ..color = const Color(0xFFECE8DF)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.7 * s
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    canvas.drawLine(Offset(9 * s, 18 * s), Offset(26.5 * s, 18 * s), arrowPaint);

    final tipPath = Path()
      ..moveTo(23.5 * s, 15 * s)
      ..lineTo(27 * s, 18 * s)
      ..lineTo(23.5 * s, 21 * s);
    canvas.drawPath(tipPath, arrowPaint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
