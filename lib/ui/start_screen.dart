import 'dart:async';

import 'package:app/app/providers.dart';
import 'package:app/app/routes.dart';
import 'package:app/data/month_repository.dart';
import 'package:app/ui/app_mark.dart';
import 'package:app/ui/share_flow.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Shown while the app starts: removes unused media, then replaces itself with the first-use
/// tour or the home screen, and only once that is on screen takes a share that started the app.
/// The tour comes first and the share waits until it is closed, so neither hides the other.
class StartScreen extends ConsumerStatefulWidget {
  const StartScreen({super.key});

  @override
  ConsumerState<StartScreen> createState() => _StartScreenState();
}

class _StartScreenState extends ConsumerState<StartScreen> {
  @override
  void initState() {
    super.initState();
    unawaited(_startUp());
  }

  Future<void> _startUp() async {
    try {
      await ref.read(orphanCleanupProvider.future);
    } on Object catch (error) {
      // Broad on purpose, even for an Error: leftover files only cost space; the app must open.
      debugPrint('Start-up cleanup failed: $error');
    }
    if (!mounted) {
      return;
    }
    final showTour = await _shouldShowTour();
    if (!mounted) {
      return;
    }
    // The widget is gone once home has replaced it, but the share is handled after that.
    final container = ProviderScope.containerOf(context);
    final navigator = Navigator.of(context);
    if (showTour) {
      // Completes when the tour makes way for home.
      await navigator.pushReplacementNamed(TOUR_ROUTE);
    } else {
      unawaited(navigator.pushReplacementNamed(HOME_ROUTE));
    }
    try {
      await handlePendingShare(container);
    } on Object catch (error, stackTrace) {
      // Broad on purpose: nothing awaits this, so an error would escape unhandled; home stays.
      debugPrint('Taking the shared items failed: $error\n$stackTrace');
    }
  }

  /// True on a fresh install. An install that already has children was upgraded from a version
  /// without the tour: the parent knows the app, so the tour counts as seen.
  Future<bool> _shouldShowTour() async {
    final settings = ref.read(appSettingsProvider);
    if (settings.tourSeen) {
      return false;
    }
    final List<Child> children;
    try {
      children = await ref.read(childrenProvider.future);
    } on Exception catch (error) {
      // Broad on purpose: drift fails in several exception types. Home shows the failure with
      // Retry; the tour waits for the next start rather than greet a parent who has children.
      debugPrint('Loading the children for the tour failed: $error');
      return false;
    }
    if (children.isNotEmpty) {
      await settings.setTourSeen();
      return false;
    }
    return true;
  }

  @override
  Widget build(BuildContext context) {
    return const Scaffold(body: Center(child: AppMark()));
  }
}
