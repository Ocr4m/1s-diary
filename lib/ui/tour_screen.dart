import 'dart:async';

import 'package:app/app/providers.dart';
import 'package:app/app/routes.dart';
import 'package:app/app/theme.dart';
import 'package:app/l10n/app_localizations.dart';
import 'package:app/ui/app_mark.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

const int _PAGE_COUNT = 3;
const double _ART_HEIGHT = 200;
const double _ART_ICON_SIZE = 72;

/// The children's figures fill little of their glyph, so the welcome page draws them larger.
const double _WELCOME_ICON_SIZE = _ART_ICON_SIZE * 1.5;
const double _ART_MARK_SIZE = 64;
const double _DOT_SIZE = SPACE_S;
const Duration _PAGE_TURN = Duration(milliseconds: 300);

/// Three swipeable pages that say what the app does and how items get in. Shown once: on the
/// first start, where it replaces the start screen and makes way for home, and from Settings'
/// "Show hints again", where closing it goes back.
class TourScreen extends ConsumerStatefulWidget {
  const TourScreen({super.key});

  @override
  ConsumerState<TourScreen> createState() => _TourScreenState();
}

class _TourScreenState extends ConsumerState<TourScreen> {
  final PageController _pages = PageController();
  int _page = 0;

  /// Set by the first tap on Skip or the last button, so a double tap can't navigate twice.
  bool _closing = false;

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  bool get _isLastPage => _page == _PAGE_COUNT - 1;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final noChildren = ref.watch(childrenProvider).value?.isEmpty ?? false;
    final pages = <Widget>[
      _TourPage(art: const _WelcomeArt(), title: l10n.tourWelcomeTitle, body: l10n.tourWelcomeBody),
      _TourPage(art: const _ShareArt(), title: l10n.tourShareTitle, body: l10n.tourShareBody),
      _TourPage(art: const _ChildArt(), title: l10n.tourChildTitle, body: l10n.tourChildBody),
    ];
    final String action;
    if (!_isLastPage) {
      action = l10n.tourNext;
    } else if (noChildren) {
      action = l10n.tourAddMyChildren;
    } else {
      action = l10n.tourLetsGo;
    }
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: <Widget>[
            Align(
              alignment: AlignmentDirectional.centerEnd,
              child: Padding(
                padding: const EdgeInsets.all(SPACE_S),
                child: TextButton(
                  onPressed: () => unawaited(_close(addChildren: false)),
                  child: Text(l10n.tourSkip),
                ),
              ),
            ),
            Expanded(
              child: PageView(
                controller: _pages,
                onPageChanged: (page) => setState(() => _page = page),
                children: pages,
              ),
            ),
            _Dots(page: _page, label: l10n.tourPage(_page + 1, _PAGE_COUNT)),
            Padding(
              padding: const EdgeInsets.all(SPACE_L),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: CONTENT_MAX_WIDTH),
                child: SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: () => unawaited(_onAction(addChildren: noChildren)),
                    child: Text(action),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _onAction({required bool addChildren}) async {
    if (!_isLastPage) {
      await _pages.nextPage(duration: _PAGE_TURN, curve: Curves.easeOut);
      return;
    }
    await _close(addChildren: addChildren);
  }

  /// Remembers the tour as seen and leaves it: back to where it was opened from, or on the first
  /// start to home, which the start screen waits for before it takes a pending share.
  Future<void> _close({required bool addChildren}) async {
    if (_closing) {
      return;
    }
    _closing = true;
    final navigator = Navigator.of(context);
    await ref.read(appSettingsProvider).setTourSeen();
    if (navigator.canPop()) {
      if (addChildren) {
        unawaited(navigator.pushReplacementNamed(CHILDREN_ROUTE));
      } else {
        navigator.pop();
      }
      return;
    }
    unawaited(navigator.pushReplacementNamed(HOME_ROUTE));
    if (addChildren) {
      unawaited(navigator.pushNamed(CHILDREN_ROUTE));
    }
  }
}

class _TourPage extends StatelessWidget {
  const _TourPage({required this.art, required this.title, required this.body});

  final Widget art;
  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return _CenteredPage(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Container(
            height: _ART_HEIGHT,
            decoration: BoxDecoration(
              color: theme.colorScheme.surfaceContainerHigh,
              borderRadius: BorderRadius.circular(RADIUS_L),
            ),
            alignment: Alignment.center,
            child: ExcludeSemantics(child: art),
          ),
          const SizedBox(height: SPACE_L),
          Text(title, style: theme.textTheme.headlineSmall),
          const SizedBox(height: SPACE_S),
          Text(
            body,
            style: theme.textTheme.bodyLarge?.copyWith(color: theme.colorScheme.onSurfaceVariant),
          ),
        ],
      ),
    );
  }
}

/// Centres a tour page's content at a readable width, scrolling on short screens.
class _CenteredPage extends StatelessWidget {
  const _CenteredPage({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: SPACE_L),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: CONTENT_MAX_WIDTH),
          child: child,
        ),
      ),
    );
  }
}

/// A girl and a boy: a diary for each child.
class _WelcomeArt extends StatelessWidget {
  const _WelcomeArt();

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: <Widget>[
        Icon(Icons.girl, size: _WELCOME_ICON_SIZE, color: colors.primary),
        Icon(Icons.boy, size: _WELCOME_ICON_SIZE, color: colors.tertiary),
      ],
    );
  }
}

/// Photos travel into the app's mark: sharing is how items get in.
class _ShareArt extends StatelessWidget {
  const _ShareArt();

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: <Widget>[
        Icon(Icons.photo_library_outlined, size: _ART_ICON_SIZE, color: colors.primary),
        const SizedBox(width: SPACE_M),
        Icon(Icons.arrow_forward, size: _ART_ICON_SIZE / 2, color: colors.onSurfaceVariant),
        const SizedBox(width: SPACE_M),
        const AppMark(size: _ART_MARK_SIZE),
      ],
    );
  }
}

/// Two children to pick from, and the calendar their days land in.
class _ChildArt extends StatelessWidget {
  const _ChildArt();

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: <Widget>[
        CircleAvatar(
          radius: _ART_MARK_SIZE / 2,
          backgroundColor: colors.primary,
          foregroundColor: colors.onPrimary,
          child: const Icon(Icons.girl, size: _ART_MARK_SIZE * 0.75),
        ),
        const SizedBox(width: SPACE_S),
        CircleAvatar(
          radius: _ART_MARK_SIZE / 2,
          backgroundColor: colors.secondaryContainer,
          foregroundColor: colors.onSecondaryContainer,
          child: const Icon(Icons.boy, size: _ART_MARK_SIZE * 0.75),
        ),
        const SizedBox(width: SPACE_M),
        Icon(Icons.calendar_month_outlined, size: _ART_ICON_SIZE, color: colors.onSurfaceVariant),
      ],
    );
  }
}

/// Which page is shown, as dots; read out as "Page 1 of 3".
class _Dots extends StatelessWidget {
  const _Dots({required this.page, required this.label});

  final int page;
  final String label;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Semantics(
      label: label,
      child: ExcludeSemantics(
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: <Widget>[
            for (var index = 0; index < _PAGE_COUNT; index++)
              AnimatedContainer(
                duration: _PAGE_TURN,
                margin: const EdgeInsets.symmetric(horizontal: SPACE_XS),
                width: index == page ? _DOT_SIZE * 3 : _DOT_SIZE,
                height: _DOT_SIZE,
                decoration: BoxDecoration(
                  color: index == page ? colors.primary : colors.outlineVariant,
                  borderRadius: BorderRadius.circular(_DOT_SIZE),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
