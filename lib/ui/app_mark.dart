import 'package:app/app/theme.dart';
import 'package:material_ui/material_ui.dart';

/// The launcher icon's background, `ic_launcher_background` in the Android resources.
const Color APP_MARK_BACKGROUND = Color(0xFFD96A3F);

/// The stopwatch's ring, stem, crown and side button, in SVG path notation on the adaptive
/// icon's 108 unit canvas. `ic_launcher_foreground.xml` and `docs/store/icon.svg` repeat these
/// paths, so the launcher, the store and the app show the same mark.
const List<String> STOPWATCH_LINES = <String>[
  'M54,39 C64.27,39 72.6,47.33 72.6,57.6 C72.6,67.87 64.27,76.2 54,76.2 '
      'C43.73,76.2 35.4,67.87 35.4,57.6 C35.4,47.33 43.73,39 54,39',
  'M54,39 L54,32.5',
  'M49,32.5 L59,32.5',
  'M68,42.8 L70.9,39.9',
  // The eyes: lines so short that their round ends make them dots.
  'M47.8,53.7 L47.8,54.3',
  'M60.2,53.7 L60.2,54.3',
];

/// The smile is a little thinner than the other lines.
const String STOPWATCH_SMILE = 'M46.4,61 C48.4,66.7 59.6,66.7 61.6,61';

/// The launcher icon drawn by the app: a smiling white stopwatch on the warm seed colour. A
/// picture only: the app's name is said by whatever stands beside it.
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
  static const double _LINE_STROKE = 4.4;
  static const double _SMILE_STROKE = 3.7;

  static final RegExp _command = RegExp('([MLC])([^MLC]+)');
  static final RegExp _separator = RegExp('[ ,]+');

  /// Reads the three absolute commands the mark uses: move, line and cubic curve.
  static Path _path(String data) {
    final path = Path();
    for (final command in _command.allMatches(data)) {
      final n = command[2]!.trim().split(_separator).map(double.parse).toList();
      switch (command[1]) {
        case 'M':
          path.moveTo(n[0], n[1]);
        case 'L':
          path.lineTo(n[0], n[1]);
        default:
          path.cubicTo(n[0], n[1], n[2], n[3], n[4], n[5]);
      }
    }
    return path;
  }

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
      ..strokeJoin = StrokeJoin.round
      ..strokeWidth = _LINE_STROKE;
    for (final line in STOPWATCH_LINES) {
      canvas.drawPath(_path(line), stroke);
    }
    canvas.drawPath(_path(STOPWATCH_SMILE), stroke..strokeWidth = _SMILE_STROKE);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_AppMarkPainter oldDelegate) => false;
}
