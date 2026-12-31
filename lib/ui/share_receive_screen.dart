import 'dart:async';

import 'package:app/app/app_channel.dart';
import 'package:app/app/background_work.dart';
import 'package:app/app/providers.dart';
import 'package:app/app/routes.dart';
import 'package:app/app/theme.dart';
import 'package:app/app/undo_window.dart';
import 'package:app/data/month_repository.dart';
import 'package:app/domain/local_date.dart';
import 'package:app/import/media_analyzer.dart';
import 'package:app/l10n/app_localizations.dart';
import 'package:app/share/share_importer.dart';
import 'package:app/share/share_source.dart';
import 'package:app/ui/children_screen.dart';
import 'package:app/ui/formatting.dart';
import 'package:app/ui/share_flow.dart';
import 'package:app/ui/tip_bubble.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

/// Copying needs room for the items and some left over for the system and the month's renders.
const int FREE_SPACE_MARGIN_BYTES = 500 * BYTES_PER_MB;

const double _PAGE_PADDING = SPACE_M;
const double _GAP = SPACE_M;
const double _STATE_ICON_SIZE = SPACE_XL * 2;

enum _Phase { preparing, choosing, importing, summary, failed }

/// Asks which child the shared items are for, imports them with progress, sorts them into
/// months and shows what happened.
class ShareReceiveScreen extends ConsumerStatefulWidget {
  const ShareReceiveScreen({super.key, required this.uris});

  final List<Uri> uris;

  @override
  ConsumerState<ShareReceiveScreen> createState() => _ShareReceiveScreenState();
}

class _ShareReceiveScreenState extends ConsumerState<ShareReceiveScreen> {
  final TextEditingController _name = TextEditingController();
  _Phase _phase = _Phase.preparing;

  /// Set synchronously by the first tap: a second tap or Enter while the child is being added
  /// or the import has begun must not start another one.
  bool _adding = false;
  bool _importStarted = false;

  /// Why the screen failed, worded when it failed; empty until then.
  String _failure = '';
  List<Child> _children = const <Child>[];
  Child? _child;
  ImportProgress? _progress;
  ShareResult? _result;

  bool get _locked => _adding || _importStarted;

  String get _locale => Localizations.localeOf(context).toLanguageTag();

  @override
  void initState() {
    super.initState();
    unawaited(_prepare());
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      // Leaving mid-import would orphan the copied files and skip saving them.
      canPop: _phase != _Phase.importing,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) {
          _showMessage((l10n) => l10n.receiveWait);
        }
      },
      child: Scaffold(
        appBar: AppBar(title: Text(AppLocalizations.of(context).receiveTitle)),
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(_PAGE_PADDING),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: CONTENT_MAX_WIDTH),
                child: SingleChildScrollView(child: _body()),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _body() {
    return switch (_phase) {
      _Phase.preparing => const Center(child: CircularProgressIndicator()),
      _Phase.choosing => _choosingBody(),
      _Phase.importing => _importingBody(),
      _Phase.summary => _summaryBody(),
      _Phase.failed => _failedBody(),
    };
  }

  Widget _choosingBody() {
    final l10n = AppLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Text(
          l10n.receiveChoose(widget.uris.length),
          style: Theme.of(context).textTheme.headlineSmall,
        ),
        const SizedBox(height: _GAP),
        if (_children.isEmpty) ..._newChildForm(),
        if (_children.isNotEmpty)
          TipBubble(
            tipId: TipIds.RECEIVE,
            message: l10n.tipReceive,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                for (final child in _children) ...<Widget>[
                  FilledButton.tonal(
                    onPressed: _locked ? null : () => unawaited(_import(child)),
                    child: Text(child.name),
                  ),
                  const SizedBox(height: SPACE_S),
                ],
              ],
            ),
          ),
      ],
    );
  }

  List<Widget> _newChildForm() {
    final l10n = AppLocalizations.of(context);
    return <Widget>[
      Text(l10n.receiveWhoseDiary),
      const SizedBox(height: _GAP),
      TextField(
        controller: _name,
        maxLength: CHILD_NAME_MAX_LENGTH,
        textCapitalization: TextCapitalization.words,
        decoration: InputDecoration(labelText: l10n.commonName),
        onSubmitted: (_) => unawaited(_addChild()),
      ),
      const SizedBox(height: SPACE_S),
      FilledButton(
        onPressed: _locked ? null : () => unawaited(_addChild()),
        child: Text(l10n.commonAdd),
      ),
    ];
  }

  Widget _importingBody() {
    final progress = _progress;
    final total = widget.uris.length;
    final done = progress?.done ?? 0;
    final l10n = AppLocalizations.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Icon(
          Icons.photo_library_outlined,
          size: _STATE_ICON_SIZE,
          color: Theme.of(context).colorScheme.primary,
        ),
        const SizedBox(height: _GAP),
        Text(l10n.receiveAdding(done, total), style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: _GAP),
        ClipRRect(
          borderRadius: BorderRadius.circular(SPACE_XS),
          child: LinearProgressIndicator(
            value: total == 0 ? null : done / total,
            minHeight: SPACE_S,
          ),
        ),
        const SizedBox(height: _GAP),
        Text(l10n.otherAppsMeanwhile, textAlign: TextAlign.center),
      ],
    );
  }

  Widget _failedBody() {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Icon(
          Icons.error_outline,
          size: _STATE_ICON_SIZE,
          color: Theme.of(context).colorScheme.error,
        ),
        const SizedBox(height: _GAP),
        Text(_failure, textAlign: TextAlign.center),
        const SizedBox(height: _GAP),
        TextButton(onPressed: _done, child: Text(AppLocalizations.of(context).commonDone)),
      ],
    );
  }

  Widget _summaryBody() {
    final l10n = AppLocalizations.of(context);
    final result = _result;
    final progress = _progress;
    final failed = progress?.failed ?? const <ImportFailure>[];
    final noDate = failed
        .where((failure) => failure.reason == ImportFailureReason.noCaptureDate)
        .toList();
    final others = failed
        .where((failure) => failure.reason != ImportFailureReason.noCaptureDate)
        .toList();
    final mostAdded = result?.mostAdded;
    final lines = <Widget>[
      if (result != null)
        for (final entry in result.added.entries)
          Text(l10n.receiveAddedTo(entry.value, _monthAndYear(entry.key))),
      if (result != null)
        for (final month in result.reopened) Text(l10n.receiveReopened(_monthName(month))),
      if (result != null)
        for (final entry in result.skippedDone.entries)
          Text(l10n.receiveSkippedDone(entry.value, _monthName(entry.key))),
      if (noDate.isNotEmpty) ...<Widget>[
        Text(l10n.receiveSkippedNoDate(noDate.length)),
        for (final failure in noDate) _fileLine(failure.filename),
      ],
      if (others.isNotEmpty) ...<Widget>[
        Text(l10n.receiveCouldNotAdd(others.length)),
        for (final failure in others)
          _fileLine('${failure.filename}: ${_reasonText(l10n, failure.reason)}'),
      ],
      if (result != null && result.added.isEmpty && failed.isEmpty && result.skippedDone.isEmpty)
        Text(l10n.receiveNothingNew),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Icon(
          Icons.check_circle_outline,
          size: _STATE_ICON_SIZE,
          color: Theme.of(context).colorScheme.primary,
        ),
        const SizedBox(height: _GAP),
        for (final line in lines) ...<Widget>[line, const SizedBox(height: SPACE_S)],
        const SizedBox(height: _GAP),
        if (mostAdded != null) ...<Widget>[
          FilledButton(
            onPressed: () => unawaited(_openMonth(mostAdded)),
            child: Text(l10n.receiveOpenMonth(_monthName(mostAdded))),
          ),
          const SizedBox(height: SPACE_S),
          TextButton(onPressed: _done, child: Text(l10n.commonDone)),
        ] else
          FilledButton(onPressed: _done, child: Text(l10n.commonDone)),
      ],
    );
  }

  String _reasonText(AppLocalizations l10n, ImportFailureReason reason) {
    return switch (reason) {
      ImportFailureReason.unreadable => l10n.failureUnreadable,
      ImportFailureReason.unanalyzable => l10n.failureUnanalyzable,
      ImportFailureReason.unsavable => l10n.failureUnsavable,
      ImportFailureReason.unsupported => l10n.failureUnsupported,
      ImportFailureReason.noCaptureDate => l10n.failureNoCaptureDate,
    };
  }

  Widget _fileLine(String text) {
    return Padding(
      padding: const EdgeInsets.only(left: SPACE_M),
      child: Text(text, style: Theme.of(context).textTheme.bodySmall),
    );
  }

  String _monthAndYear(YearMonth month) {
    return formatMonth(month.year, month.month, locale: _locale);
  }

  String _monthName(YearMonth month) {
    return DateFormat.MMMM(_locale).format(DateTime(month.year, month.month));
  }

  /// Describes every item first, so a possible lack of space is said before anything is copied.
  Future<void> _prepare() async {
    try {
      if (!await _hasRoom() && !await _continueDespiteLowSpace()) {
        _done();
        return;
      }
      final children = await ref.read(monthRepositoryProvider).children();
      if (!mounted) {
        return;
      }
      setState(() {
        _children = children;
        _phase = _Phase.choosing;
      });
    } on Exception catch (error) {
      // Broad on purpose, at this UI boundary only: drift reports a failed read in several
      // exception types, and each must end the spinner with a message.
      debugPrint('Preparing the share failed: $error');
      _fail((l10n) => l10n.receiveLoadChildrenFailed);
    }
  }

  Future<bool> _hasRoom() async {
    final source = ref.read(shareSourceProvider);
    var needed = FREE_SPACE_MARGIN_BYTES;
    for (final uri in widget.uris) {
      try {
        needed += (await source.describe(uri)).sizeBytes ?? 0;
      } on ShareCopyException catch (error) {
        // The import reports the item as failed; it takes no space.
        debugPrint('Describing a shared item failed: ${error.message}');
      }
    }
    try {
      return needed <= await ref.read(mediaAnalyzerProvider).freeBytes();
    } on MediaAnalysisException catch (error) {
      // Not knowing the free space must not block the import.
      debugPrint('Reading free space failed: ${error.message}');
      return true;
    }
  }

  Future<bool> _continueDespiteLowSpace() async {
    if (!mounted) {
      return false;
    }
    final goOn = await showDialog<bool>(
      context: context,
      builder: (context) {
        final l10n = AppLocalizations.of(context);
        return AlertDialog(
          title: Text(l10n.lowStorageTitle),
          content: Text(l10n.lowStorageMessage),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: Text(l10n.commonCancel),
            ),
            TextButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: Text(l10n.lowStorageContinue),
            ),
          ],
        );
      },
    );
    return goOn ?? false;
  }

  Future<void> _addChild() async {
    final name = _name.text.trim();
    if (name.isEmpty || _locked) {
      return;
    }
    _adding = true;
    setState(() {});
    final repository = ref.read(monthRepositoryProvider);
    final Child child;
    try {
      child = await repository.addChild(name);
    } on Exception catch (error) {
      // Broad on purpose, at this UI boundary only: drift reports a failed write in several
      // exception types.
      debugPrint('Adding a child failed: $error');
      _adding = false;
      if (mounted) {
        setState(() {});
      }
      _showMessage((l10n) => l10n.actionFailed);
      return;
    }
    if (!mounted) {
      return;
    }
    ref.invalidate(childrenProvider);
    await _import(child);
  }

  Future<void> _import(Child child) async {
    if (_importStarted) {
      return;
    }
    _importStarted = true;
    final busy = ref.read(busyWorkProvider.notifier);
    final appChannel = ref.read(appChannelProvider);
    final importer = ref.read(shareImporterProvider);
    final repository = ref.read(monthRepositoryProvider);
    setState(() {
      _child = child;
      _phase = _Phase.importing;
    });
    var succeeded = false;
    try {
      busy.start(IMPORTING_WORK);
      await askForNotificationsOnce(ref.read(appSettingsProvider), appChannel);
      if (!mounted) {
        return;
      }
      await appChannel.startBackgroundWork(
        WorkKind.import,
        _noticeFor(AppLocalizations.of(context), child),
      );
      // Before the copy: a release afterwards could delete a file the share brings back, and an
      // undo afterwards would put back the months without the shared items.
      await ref.read(undoWindowProvider.notifier).settle();
      // A long copy with the screen locked would pause the import.
      await appChannel.setKeepScreenOn(true, owner: SCREEN_OWNER_SHARE_RECEIVE);
      ImportProgress? last;
      await for (final progress in importer.import(widget.uris)) {
        last = progress;
        if (progress.total > 0) {
          unawaited(appChannel.reportBackgroundProgress(progress.done / progress.total));
        }
        if (mounted) {
          setState(() => _progress = progress);
        }
      }
      final imported = last?.imported ?? const [];
      final result = imported.isEmpty
          ? const ShareResult(
              added: <YearMonth, int>{},
              reopened: <YearMonth>[],
              skippedDone: <YearMonth, int>{},
              mostAdded: null,
            )
          : await saveShare(repository, child.id, imported, deviceOffsetAt);
      _refreshMonthLists(child);
      succeeded = true;
      if (mounted) {
        setState(() {
          _result = result;
          _phase = _Phase.summary;
        });
      }
    } on Exception catch (error) {
      // Broad on purpose, at this UI boundary only: copying, analysing and saving fail in many
      // exception types, and each must end the spinner with a message.
      debugPrint('Importing the share failed: $error');
      _refreshMonthLists(child);
      _fail((l10n) => l10n.receiveShareFailed);
    } on Object catch (error, stackTrace) {
      // An Error here is a bug, but left to escape it would keep the importing phase, whose
      // PopScope blocks Back, on screen for good.
      debugPrint('Importing the share crashed: $error\n$stackTrace');
      _refreshMonthLists(child);
      _fail((l10n) => l10n.receiveShareFailed);
    } finally {
      // First, so a failing window call can't keep the app busy.
      busy.finish();
      await appChannel.setKeepScreenOn(false, owner: SCREEN_OWNER_SHARE_RECEIVE);
      await appChannel.finishBackgroundWork(succeeded: succeeded);
    }
  }

  /// What the notification says about this import, in the app's language.
  WorkNotice _noticeFor(AppLocalizations l10n, Child child) {
    return WorkNotice(
      progressChannelName: l10n.workProgressChannel,
      resultChannelName: l10n.workResultChannel,
      title: l10n.importNotificationTitle(widget.uris.length, child.name),
      progressText: l10n.importNotificationProgress,
      doneTitle: l10n.importNotificationDone,
      doneText: l10n.importNotificationDoneText,
      failedText: l10n.receiveShareFailed,
    );
  }

  /// Home and the calendar show the new items and statuses.
  void _refreshMonthLists(Child child) {
    if (!mounted) {
      return;
    }
    ref.invalidate(monthsProvider(child.id));
    ref.invalidate(monthPlanProvider);
    ref.invalidate(monthContextProvider);
    ref.invalidate(monthOverviewsProvider);
  }

  Future<void> _openMonth(YearMonth month) async {
    final child = _child;
    if (child == null) {
      return;
    }
    final navigator = Navigator.of(context);
    try {
      final monthId = await ref
          .read(monthRepositoryProvider)
          .openMonth(child.id, month.year, month.month);
      unawaited(navigator.pushReplacementNamed(monthRoute(monthId)));
    } on Exception catch (error) {
      // Broad on purpose, at this UI boundary only: drift reports a failed read in several types.
      debugPrint('Opening the month failed: $error');
      _showMessage((l10n) => l10n.actionFailed);
    }
  }

  void _fail(String Function(AppLocalizations l10n) message) {
    if (mounted) {
      final text = message(AppLocalizations.of(context));
      setState(() {
        _failure = text;
        _phase = _Phase.failed;
      });
    }
  }

  void _done() {
    if (mounted) {
      Navigator.of(context).pop();
    }
  }

  void _showMessage(String Function(AppLocalizations l10n) message) {
    if (!mounted) {
      return;
    }
    final text = message(AppLocalizations.of(context));
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text)));
  }
}
