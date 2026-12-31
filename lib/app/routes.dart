import 'package:app/domain/local_date.dart';
import 'package:app/ui/children_screen.dart';
import 'package:app/ui/day_editor_screen.dart';
import 'package:app/ui/home_screen.dart';
import 'package:app/ui/month_calendar_screen.dart';
import 'package:app/ui/render_screen.dart';
import 'package:app/ui/settings_screen.dart';
import 'package:app/ui/start_screen.dart';
import 'package:app/ui/storage_screen.dart';
import 'package:app/ui/tour_screen.dart';
import 'package:material_ui/material_ui.dart';

/// Start: cleans up, then replaces itself with the home screen.
const String START_ROUTE = '/';

/// The months of all children; where the app opens.
const String HOME_ROUTE = '/home';
const String CHILDREN_ROUTE = '/children';
const String SETTINGS_ROUTE = '/settings';
const String STORAGE_ROUTE = '/settings/storage';

/// The first-use tour: on the first start it replaces the start screen, from Settings it is
/// pushed on top.
const String TOUR_ROUTE = '/tour';

String monthRoute(int monthId) => '/month/$monthId';

String dayEditorRoute(int monthId, LocalDate day) => '/month/$monthId/day/$day';

String renderRoute(int monthId) => '/month/$monthId/render';

/// Builds the page for a named route; null for unknown names.
Route<void>? generateRoute(RouteSettings settings) {
  final segments = Uri.parse(settings.name ?? START_ROUTE).pathSegments;
  final Widget? page = switch (segments) {
    [] => const StartScreen(),
    ['home'] => const HomeScreen(),
    ['children'] => const ChildrenScreen(),
    ['settings'] => const SettingsScreen(),
    ['settings', 'storage'] => const StorageScreen(),
    ['tour'] => const TourScreen(),
    ['month', final monthId] => _withId(monthId, (id) => MonthCalendarScreen(monthId: id)),
    ['month', final monthId, 'day', final day] => _dayEditor(monthId, day),
    ['month', final monthId, 'render'] => _withId(monthId, (id) => RenderScreen(monthId: id)),
    _ => null,
  };
  if (page == null) {
    return null;
  }
  return MaterialPageRoute<void>(settings: settings, builder: (_) => page);
}

Widget? _withId(String segment, Widget Function(int id) build) {
  final id = int.tryParse(segment);
  return id == null ? null : build(id);
}

Widget? _dayEditor(String monthSegment, String daySegment) {
  final date = DateTime.tryParse(daySegment);
  if (date == null) {
    return null;
  }
  final day = LocalDate(date.year, date.month, date.day);
  return _withId(monthSegment, (id) => DayEditorScreen(monthId: id, day: day));
}
