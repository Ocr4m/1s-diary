import 'package:app/app/theme.dart';
import 'package:material_ui/material_ui.dart';

/// The launcher icon's background, `ic_launcher_background` in the Android resources.
const Color APP_MARK_BACKGROUND = Color(0xFFD96A3F);

/// The launcher icon drawn by the app: the white "1s" on the warm seed colour. It repeats the
/// paths of `ic_launcher_foreground.xml`, so the two stay the same mark. A picture only: the
/// app's name is said by whatever stands beside it.
class AppMark extends StatelessWidget {
  const AppMark({super.key, this.size = SPACE_XL * 3});

  final double size;

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: SizedBox.square(
        dimension: size,
        child: const CustomPaint(painter: _AppMarkPainter()),
      ),
    );
  }
}

class _AppMarkPainter extends CustomPainter {
  const _AppMarkPainter();

  /// The adaptive icon's canvas is 108 units; a launcher shows its middle 72.
  static const double _SHOWN = 72;
  static const double _OFFSET = 18;

  /// Rounded like a launcher's squircle mask, as a share of the side.
  static const double _CORNER = 0.28;
  static const double _ONE_STROKE = 7;
  static const double _S_STROKE = 6.5;

  @override
  void paint(Canvas canvas, Size size) {
    final side = size.shortestSide;
    canvas.drawRRect(
      RRect.fromRectAndRadius(Offset.zero & Size.square(side), Radius.circular(side * _CORNER)),
      Paint()..color = APP_MARK_BACKGROUND,
    );
    canvas.save();
    canvas.scale(side / _SHOWN);
    canvas.translate(-_OFFSET, -_OFFSET);
    final stroke = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final one = Path()
      ..moveTo(37, 42)
      ..lineTo(44, 36)
      ..lineTo(44, 72);
    canvas.drawPath(one, stroke..strokeWidth = _ONE_STROKE);
    final s = Path()
      ..moveTo(71, 51)
      ..cubicTo(69, 48.3, 65.8, 47, 62.5, 47)
      ..cubicTo(58, 47, 54.5, 49.5, 54.5, 53.2)
      ..cubicTo(54.5, 57, 58.3, 58.3, 62.8, 59.5)
      ..cubicTo(67.5, 60.8, 71.5, 62.3, 71.5, 66.3)
      ..cubicTo(71.5, 70, 68, 72, 63, 72)
      ..cubicTo(59, 72, 55.6, 70.6, 53.5, 67.6);
    canvas.drawPath(s, stroke..strokeWidth = _S_STROKE);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_AppMarkPainter oldDelegate) => false;
}
