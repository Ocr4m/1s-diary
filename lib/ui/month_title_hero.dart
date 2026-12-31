import 'package:material_ui/material_ui.dart';

/// Links a month's title on the home card with the calendar's large title; per calendar month,
/// so it matches whichever child's calendar opens.
Object monthHeroTag(int year, int month) => 'month-$year-$month';

/// A month title that flies between the home card and the calendar's app bar.
///
/// Skipped under reduced motion. Inside a medium or large [SliverAppBar] the title is built
/// twice, and a second [Hero] with the same tag would assert, so only the expanded copy flies;
/// the collapsed copy is the one the app bar fades with an [AnimatedOpacity].
class MonthTitleHero extends StatelessWidget {
  const MonthTitleHero({super.key, required this.tag, required this.child});

  final Object tag;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final isCollapsedCopy = context.findAncestorWidgetOfExactType<AnimatedOpacity>() != null;
    if (isCollapsedCopy) {
      return child;
    }
    return HeroMode(
      enabled: !MediaQuery.disableAnimationsOf(context),
      child: Hero(tag: tag, flightShuttleBuilder: _shuttle, child: child),
    );
  }

  /// The overlay has neither a [Material] nor the app bar's text style, so without this the
  /// title would flash with a yellow underline and the wrong size mid-flight.
  static Widget _shuttle(
    BuildContext flightContext,
    Animation<double> animation,
    HeroFlightDirection direction,
    BuildContext fromHeroContext,
    BuildContext toHeroContext,
  ) {
    final calendarContext = direction == HeroFlightDirection.push ? toHeroContext : fromHeroContext;
    return DefaultTextStyle(
      style: DefaultTextStyle.of(calendarContext).style,
      child: Material(
        type: MaterialType.transparency,
        child: (calendarContext.widget as Hero).child,
      ),
    );
  }
}
