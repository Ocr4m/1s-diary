import 'dart:async';
import 'dart:io';

import 'package:app/app/app_channel.dart';
import 'package:app/app/background_work.dart';
import 'package:app/app/providers.dart';
import 'package:app/app/theme.dart';
import 'package:app/app/undo_window.dart';
import 'package:app/data/month_repository.dart';
import 'package:app/domain/local_date.dart';
import 'package:app/domain/month_plan.dart';
import 'package:app/domain/month_progress.dart';
import 'package:app/export/month_exporter.dart';
import 'package:app/l10n/app_localizations.dart';
import 'package:app/render/render_request.dart';
import 'package:app/render/render_service.dart';
import 'package:app/ui/clip_player.dart';
import 'package:app/ui/finish_month.dart';
import 'package:app/ui/formatting.dart';
import 'package:app/ui/motion.dart';
import 'package:app/ui/render_controls.dart';
import 'package:app/ui/states.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:path/path.dart' as p;

/// What [busyWorkProvider] names while a render runs.
const String RENDERING_WORK = 'rendering';

const Key RENDER_PREVIEW_KEY = Key('render-preview');

/// The preview plays the finished video with its sound, as it will be shared.
const double RENDER_PREVIEW_VOLUME = 1;

/// How long "ready" is celebrated over a render that just finished.
const Duration READY_MOMENT = Duration(seconds: 2);

const int _PERCENT = 100;
const double _PAGE_PADDING = SPACE_M;
const double _GAP = SPACE_M;
const double _STATE_ICON_SIZE = SPACE_XL * 2;

enum _Phase { loading, unavailable, done, rendering, failed, ready }

/// Renders a month into its video, previews it, and gets it out by share sheet or gallery save.
class RenderScreen extends ConsumerStatefulWidget {
  const RenderScreen({super.key, required this.monthId});

  final int monthId;

  @override
  ConsumerState<RenderScreen> createState() => _RenderScreenState();
}

class _RenderScreenState extends ConsumerState<RenderScreen> {
  _Phase _phase = _Phase.loading;
  double _progress = 0;

  /// Why the screen is [_Phase.unavailable] or [_Phase.failed]; worded when it is set, from the
  /// localizations of the screen at that moment.
  String _message = '';
  bool _canRetry = false;

  /// Loading the month failed; trying again may work, unlike a month that no longer exists.
  bool _loadFailed = false;
  Child? _child;
  MonthSummary? _summary;

  /// The month's newest render file, which the next render replaces.
  String? _outputPath;
  ClipPlayer? _player;
  bool _playerReady = false;
  bool _playerFailed = false;
  bool _exporting = false;

  /// Finish is asking or marking the month done; the month's video and media are about to go,
  /// and a second finish would fail on a month that is done by then.
  bool _finishing = false;
  bool _muted = false;

  /// Only a render that ran on this screen is celebrated, not one that was already there.
  bool _showReady = false;

  /// Read once in [initState], so [dispose] can still release the screen.
  late final AppChannel _appChannel;

  /// Whether this screen asked for the screen to stay on and hasn't released it yet.
  bool _holdsScreenOn = false;

  String get _locale => Localizations.localeOf(context).toLanguageTag();

  @override
  void initState() {
    super.initState();
    _appChannel = ref.read(appChannelProvider);
    unawaited(_load());
  }

  @override
  void dispose() {
    if (_holdsScreenOn) {
      unawaited(_appChannel.setKeepScreenOn(false, owner: SCREEN_OWNER_RENDER_PREVIEW));
    }
    unawaited(_closePlayer());
    super.dispose();
  }

  /// Every input of [_wantsScreenOn] (phase, preview, export) changes through here, so the
  /// screen hold follows them without each change having to remember it.
  @override
  void setState(VoidCallback fn) {
    super.setState(fn);
    _syncScreenOn();
  }

  /// The parent is watching while the month renders and while its preview loads and plays, and a
  /// share or save is being handed over while [_exporting]; the screen locking during any of them
  /// would stop the app.
  bool get _wantsScreenOn {
    final previewing = _phase == _Phase.ready && _player != null && !_playerFailed;
    return _phase == _Phase.rendering || previewing || _exporting;
  }

  void _syncScreenOn() {
    final wanted = _wantsScreenOn;
    if (wanted != _holdsScreenOn) {
      _holdsScreenOn = wanted;
      unawaited(_appChannel.setKeepScreenOn(wanted, owner: SCREEN_OWNER_RENDER_PREVIEW));
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      // The native renderer can't be cancelled, and leaving would orphan its result.
      canPop: _phase != _Phase.rendering,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) {
          _showMessage((l10n) => l10n.renderWait);
        }
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(_title()),
          actions: <Widget>[
            // An icon, not a text button: at large font sizes a label here left the title
            // only room for "Tom · No…".
            if (_phase == _Phase.ready)
              IconButton(
                onPressed: _exporting || _finishing ? null : () => unawaited(_render()),
                tooltip: AppLocalizations.of(context).renderAgain,
                icon: const Icon(Icons.refresh),
              ),
          ],
        ),
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(_PAGE_PADDING),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: CONTENT_MAX_WIDTH),
                child: _body(),
              ),
            ),
          ),
        ),
      ),
    );
  }

  String _title() {
    final child = _child;
    final summary = _summary;
    if (child == null || summary == null) {
      return AppLocalizations.of(context).renderTitle;
    }
    return '${child.name} · ${formatMonth(summary.year, summary.month, locale: _locale)}';
  }

  Widget _body() {
    final l10n = AppLocalizations.of(context);
    return switch (_phase) {
      _Phase.loading => const CircularProgressIndicator(),
      _Phase.unavailable =>
        _loadFailed
            ? ErrorState(message: _message, onRetry: _retryLoad)
            : Text(_message, textAlign: TextAlign.center),
      _Phase.done => SingleChildScrollView(
        child: EmptyState(
          icon: Icons.check_circle_outline,
          title: l10n.monthDoneTitle,
          message: l10n.renderDoneMessage,
        ),
      ),
      _Phase.rendering => _renderingBody(),
      _Phase.failed => _failedBody(),
      _Phase.ready => _readyBody(),
    };
  }

  Widget _renderingBody() {
    final l10n = AppLocalizations.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Icon(
          Icons.movie_creation_outlined,
          size: _STATE_ICON_SIZE,
          color: Theme.of(context).colorScheme.primary,
        ),
        const SizedBox(height: _GAP),
        Text(l10n.renderRendering, style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: _GAP),
        ClipRRect(
          borderRadius: BorderRadius.circular(SPACE_XS),
          child: LinearProgressIndicator(value: _progress, minHeight: SPACE_S),
        ),
        const SizedBox(height: _GAP),
        Text('${(_progress * _PERCENT).round()}%'),
        const SizedBox(height: _GAP),
        Text(l10n.otherAppsMeanwhile, textAlign: TextAlign.center),
      ],
    );
  }

  Widget _failedBody() {
    final l10n = AppLocalizations.of(context);
    final oldVideo = _outputPath;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Icon(
          Icons.error_outline,
          size: _STATE_ICON_SIZE,
          color: Theme.of(context).colorScheme.error,
        ),
        const SizedBox(height: _GAP),
        Text(_message, textAlign: TextAlign.center),
        const SizedBox(height: _GAP),
        if (oldVideo != null) ...<Widget>[
          Text(l10n.renderOldVideoKept, textAlign: TextAlign.center),
          const SizedBox(height: _GAP),
        ],
        if (_canRetry)
          FilledButton(onPressed: () => unawaited(_render()), child: Text(l10n.commonRetry)),
        if (oldVideo != null)
          TextButton(
            onPressed: () => _showPreview(oldVideo),
            child: Text(l10n.renderWatchOldVideo),
          ),
        TextButton(onPressed: _backToEdit, child: Text(l10n.renderBackToEdit)),
      ],
    );
  }

  Widget _readyBody() {
    final l10n = AppLocalizations.of(context);
    final enabled = !_exporting && !_finishing;
    final summary = _summary;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Expanded(
          child: Center(
            child: AspectRatio(
              key: RENDER_PREVIEW_KEY,
              aspectRatio: OUTPUT_WIDTH / OUTPUT_HEIGHT,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(RADIUS_L),
                child: ColoredBox(color: Colors.black, child: _previewWithReady()),
              ),
            ),
          ),
        ),
        if (summary != null && summary.status == MonthStatus.exported) ...<Widget>[
          const SizedBox(height: _GAP),
          Text(
            _exportLabel(summary),
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodyMedium,
          ),
        ],
        const SizedBox(height: _GAP),
        FilledButton.icon(
          onPressed: enabled ? () => unawaited(_share()) : null,
          icon: const Icon(Icons.share),
          label: Text(l10n.renderShare),
        ),
        const SizedBox(height: _GAP),
        OutlinedButton.icon(
          onPressed: enabled ? () => unawaited(_saveToPhone()) : null,
          icon: const Icon(Icons.download),
          label: Text(l10n.renderSaveToPhone),
        ),
        if (summary != null && summary.status == MonthStatus.exported) ...<Widget>[
          const SizedBox(height: _GAP),
          FilledButton.tonal(
            onPressed: enabled ? () => unawaited(_finish(summary)) : null,
            child: Text(
              l10n.renderFinish(
                formatMonth(summary.year, summary.month, locale: _locale),
                formatStorage(summary.storageBytes, locale: _locale),
              ),
            ),
          ),
        ],
        const SizedBox(height: _GAP),
        TextButton(onPressed: enabled ? _backToEdit : null, child: Text(l10n.renderBackToEdit)),
      ],
    );
  }

  /// When and how the video last left the app; exports from before the date was kept say only
  /// that it was shared.
  String _exportLabel(MonthSummary summary) {
    final l10n = AppLocalizations.of(context);
    final at = summary.lastExportAt;
    if (at == null) {
      return l10n.renderSharedNoDate;
    }
    final date = DateFormat.MMMd(_locale).format(at.toLocal());
    return summary.lastExportKind == ExportKind.save
        ? l10n.renderSavedOn(date)
        : l10n.renderSharedOn(date);
  }

  /// Marks the month done, then goes home: the month is closed, so the screens of it are too. A
  /// failure is reported and the parent stays on the video.
  Future<void> _finish(MonthSummary summary) async {
    if (_finishing) {
      return;
    }
    setState(() => _finishing = true);
    var done = false;
    try {
      await runReportingFailure(context, 'Finishing month ${widget.monthId}', () async {
        done = await confirmAndMarkDone(context, ref, summary);
      });
    } finally {
      if (mounted) {
        setState(() => _finishing = false);
      }
    }
    if (done && mounted) {
      // The first route is home: the start screen replaces itself with it.
      Navigator.of(context).popUntil((route) => route.isFirst);
    }
  }

  Widget _previewWithReady() {
    final picture = _previewPicture();
    final player = _player;
    if (_playerFailed || player == null || !_playerReady) {
      return picture;
    }
    final summary = _summary;
    return Stack(
      fit: StackFit.expand,
      children: <Widget>[
        RenderControls(player: player, muted: _muted, onToggleMute: _toggleMute, picture: picture),
        if (_showReady && summary != null)
          ReadyMoment(
            message: _readyMessage(summary),
            duration: READY_MOMENT,
            onDone: () => setState(() => _showReady = false),
          ),
      ],
    );
  }

  /// A month that is still going on has only a preview; "November is ready" on the 10th would
  /// sound as if the month were finished.
  String _readyMessage(MonthSummary summary) {
    final l10n = AppLocalizations.of(context);
    final now = ref.read(clockProvider)().toLocal();
    if (!isMonthOver(summary.year, summary.month, LocalDate(now.year, now.month, now.day))) {
      return l10n.renderPreviewReady;
    }
    return l10n.renderReady(formatMonth(summary.year, summary.month, locale: _locale));
  }

  void _toggleMute() {
    final player = _player;
    setState(() => _muted = !_muted);
    if (player != null) {
      unawaited(player.setVolume(_muted ? 0 : RENDER_PREVIEW_VOLUME));
    }
  }

  Widget _previewPicture() {
    final player = _player;
    if (_playerFailed) {
      return Center(
        child: Text(
          AppLocalizations.of(context).renderPreviewFailed,
          textAlign: TextAlign.center,
          style: const TextStyle(color: Colors.white),
        ),
      );
    }
    if (player == null || !_playerReady) {
      return const Center(child: CircularProgressIndicator());
    }
    return player.view();
  }

  Future<void> _load() async {
    final MonthContext monthContext;
    try {
      monthContext = await _loadMonthContext();
    } on Exception catch (error) {
      // Broad on purpose, at this UI boundary only: drift reports a failed read in several
      // exception types, and each must end the spinner with a message.
      debugPrint('Loading month ${widget.monthId} for rendering failed: $error');
      _loadFailed = true;
      _setUnavailable((l10n) => l10n.monthLoadError);
      return;
    }
    if (!mounted) {
      return;
    }
    final child = monthContext.child;
    final summary = monthContext.summary;
    if (child == null || summary == null) {
      _setUnavailable((l10n) => l10n.renderMonthGone);
      return;
    }
    _child = child;
    _summary = summary;
    if (summary.status == MonthStatus.done) {
      _setPhase(_Phase.done);
      return;
    }
    final previous = summary.outputPath;
    final isRendered =
        summary.status == MonthStatus.rendered || summary.status == MonthStatus.exported;
    if (isRendered && previous != null && await ref.read(renderFilesProvider).exists(previous)) {
      _outputPath = previous;
      _showPreview(previous);
    } else {
      await _render();
    }
  }

  void _retryLoad() {
    setState(() {
      _phase = _Phase.loading;
      _loadFailed = false;
    });
    unawaited(_load());
  }

  /// Read from the repository, not `monthContextProvider`: that one awaits the month lists'
  /// futures, which stay pending while a failing list retries, so an error would never show.
  /// A direct read is also fresh, which matters for the render status.
  Future<MonthContext> _loadMonthContext() async {
    final repository = ref.read(monthRepositoryProvider);
    for (final child in await repository.children()) {
      final months = await repository.months(child.id);
      final summary = months.where((month) => month.id == widget.monthId).firstOrNull;
      if (summary != null) {
        return MonthContext(child: child, summary: summary);
      }
    }
    return const MonthContext();
  }

  /// Renders the month afresh, replacing its earlier render file.
  Future<void> _render() async {
    final child = _child;
    final summary = _summary;
    if (!mounted || child == null || summary == null || _phase == _Phase.rendering) {
      return;
    }
    final locale = _locale;
    final outputPath = ref
        .read(renderFilesProvider)
        .pathFor(widget.monthId, videoFileName(child.name, summary.year, summary.month, locale));
    setState(() {
      _phase = _Phase.rendering;
      _progress = 0;
      _showReady = false;
    });
    // The player holds the old file open, and the new video will replace that file.
    await _closePlayer();
    if (!mounted) {
      return;
    }
    await askForNotificationsOnce(ref.read(appSettingsProvider), _appChannel);
    if (!mounted) {
      return;
    }
    final notice = _noticeFor(AppLocalizations.of(context), summary);
    // Taken before the render so it can be released even after this screen is gone.
    final busy = ref.read(busyWorkProvider.notifier)..start(RENDERING_WORK);
    var succeeded = false;
    try {
      await _appChannel.startBackgroundWork(WorkKind.render, notice);
      // An undo after the render would put back the month without its new video.
      await ref.read(undoWindowProvider.notifier).settle();
      succeeded = await _renderTo(outputPath, locale);
    } finally {
      busy.finish();
      _hideWaitNote();
      await _appChannel.finishBackgroundWork(succeeded: succeeded);
    }
  }

  /// Writes the video under a partial name and records it only once it is complete, so neither
  /// the database nor the file name ever presents a truncated render as finished. True when the
  /// video is ready.
  Future<bool> _renderTo(String outputPath, String locale) async {
    final files = ref.read(renderFilesProvider);
    final repository = ref.read(monthRepositoryProvider);
    final String? previous;
    try {
      final plan = await repository.loadPlan(widget.monthId);
      if (plan.filledCount == 0) {
        _setFailed((l10n) => l10n.renderNothing, canRetry: false);
        return false;
      }
      final request = _requestFor(plan, locale, files.partPathFor(outputPath));
      if (request == null) {
        return false;
      }
      // The old video stays the month's own until the new one is recorded: a render that fails
      // or is killed loses nothing.
      previous = await repository.renderOfOpenMonth(widget.monthId);
      await files.prepare(outputPath);
      await ref.read(renderServiceProvider).render(request, onProgress: _onProgress);
      await files.publish(outputPath);
      await repository.markRendered(widget.monthId, outputPath);
    } on RenderFailedException catch (error) {
      debugPrint('Rendering month ${widget.monthId} failed: ${error.message}');
      _setFailed((l10n) => l10n.renderFailed, canRetry: true);
      return false;
    } on MonthIsDoneException {
      _setPhase(_Phase.done);
      return false;
    } on FileSystemException catch (error) {
      debugPrint('Preparing the render file of month ${widget.monthId} failed: $error');
      _setFailed((l10n) => l10n.renderNoRoom, canRetry: true);
      return false;
    } on Exception catch (error) {
      // Broad on purpose, at this UI boundary only: loading the plan or recording the render can
      // fail in several drift exception types, and each must leave a retry, not a stuck spinner.
      debugPrint('Rendering month ${widget.monthId} failed: $error');
      _setFailed((l10n) => l10n.renderFailed, canRetry: true);
      return false;
    }
    if (previous != null && previous != outputPath) {
      try {
        await files.deleteReplaced(previous);
      } on FileSystemException catch (error) {
        // The new video is ready; the next app start sweeps the leftover away.
        debugPrint('Deleting the old video $previous failed: ${error.message}');
      }
    }
    _outputPath = outputPath;
    _refreshMonthLists();
    // A new render is not exported yet; the label and Finish must not claim the old share.
    await _reloadSummary();
    if (mounted) {
      _showReady = true;
      hapticSuccess();
    }
    _showPreview(outputPath);
    return true;
  }

  /// What the notification says about this render, in the app's language.
  WorkNotice _noticeFor(AppLocalizations l10n, MonthSummary summary) {
    return WorkNotice(
      progressChannelName: l10n.workProgressChannel,
      resultChannelName: l10n.workResultChannel,
      title: _title(),
      progressText: l10n.renderRendering,
      doneTitle: l10n.renderReady(formatMonth(summary.year, summary.month, locale: _locale)),
      doneText: l10n.renderNotificationDone,
      failedText: l10n.renderNotificationFailed,
    );
  }

  /// Null, with the reason shown, when the plan itself can't be rendered; retrying can't fix it.
  RenderRequest? _requestFor(MonthPlan plan, String locale, String outputPath) {
    try {
      return buildRenderRequest(
        plan,
        locale: locale,
        outputPath: outputPath,
        offsetAt: deviceOffsetAt,
      );
    } on RenderPlanException catch (error) {
      debugPrint('Month ${widget.monthId} cannot be rendered: ${error.message}');
      _setFailed((l10n) => l10n.renderUnrenderable, canRetry: false);
      return null;
    }
  }

  /// The "please wait" note from a blocked back press is stale once the render has ended.
  void _hideWaitNote() {
    if (mounted) {
      ScaffoldMessenger.of(context).hideCurrentSnackBar();
    }
  }

  void _onProgress(double progress) {
    unawaited(_appChannel.reportBackgroundProgress(progress));
    if (mounted && _phase == _Phase.rendering) {
      setState(() => _progress = progress.clamp(0, 1));
    }
  }

  void _showPreview(String outputPath) {
    if (!mounted) {
      return;
    }
    final player = ref.read(clipPlayerFactoryProvider)(outputPath);
    setState(() {
      _phase = _Phase.ready;
      _player = player;
      _playerReady = false;
      _playerFailed = player == null;
    });
    if (player != null) {
      unawaited(_startPlayer(player));
    }
  }

  Future<void> _startPlayer(ClipPlayer player) async {
    try {
      await player.initialize();
      await player.setVolume(_muted ? 0 : RENDER_PREVIEW_VOLUME);
      await player.setLooping(true);
      await player.play();
    } on PlatformException catch (error) {
      debugPrint('Playing the render preview failed: ${error.message}');
      if (mounted && identical(_player, player)) {
        setState(() => _playerFailed = true);
      }
      return;
    }
    if (mounted && identical(_player, player)) {
      setState(() => _playerReady = true);
    }
  }

  Future<void> _closePlayer() async {
    final player = _player;
    _player = null;
    _playerReady = false;
    await player?.dispose();
  }

  Future<void> _share() async {
    final outputPath = _outputPath;
    if (outputPath == null) {
      return;
    }
    await _export(
      successMessage: (l10n) => l10n.renderShared,
      failureMessage: (l10n) => l10n.renderShareFailed,
      () async {
        final outcome = await ref
            .read(monthExporterProvider)
            .share(
              monthId: widget.monthId,
              video: File(outputPath),
              fileName: p.basename(outputPath),
            );
        final shared = outcome == ShareOutcome.shared;
        if (shared) {
          hapticSuccess();
        }
        return shared;
      },
    );
  }

  Future<void> _saveToPhone() async {
    final outputPath = _outputPath;
    if (outputPath == null) {
      return;
    }
    await _export(
      successMessage: (l10n) => l10n.renderSaved(GALLERY_ALBUM),
      failureMessage: (l10n) => l10n.renderSaveFailed,
      () async {
        await ref
            .read(monthExporterProvider)
            .saveToPhone(monthId: widget.monthId, video: File(outputPath));
        return true;
      },
    );
  }

  /// Runs one export at a time; a double tap would open the share sheet twice. [export] answers
  /// whether to announce [successMessage]: a dismissed share sheet needs no message. A failure
  /// shows [failureMessage]; the platform's details only go to the log.
  Future<void> _export(
    Future<bool> Function() export, {
    required String Function(AppLocalizations l10n) successMessage,
    required String Function(AppLocalizations l10n) failureMessage,
  }) async {
    if (_exporting) {
      return;
    }
    setState(() => _exporting = true);
    try {
      // An undo after the export would put back the month without it.
      await ref.read(undoWindowProvider.notifier).settle();
      if (await export()) {
        _showMessage(successMessage);
      }
      _refreshMonthLists();
      await _reloadSummary();
    } on ExportFailedException catch (error) {
      debugPrint('Exporting month ${widget.monthId} failed: ${error.message}');
      _showMessage(failureMessage);
    } on MonthIsDoneException {
      await _closePlayer();
      _setPhase(_Phase.done);
    } on Exception catch (error) {
      // Broad on purpose, at this UI boundary only: the share or save itself fails only with
      // ExportFailedException, so this is recording the export in the database (drift reports
      // that in several types). The video did get out; the month just stays "rendered".
      debugPrint('Recording the export of month ${widget.monthId} failed: $error');
      _showMessage(successMessage);
    } finally {
      if (mounted) {
        setState(() => _exporting = false);
      }
    }
  }

  /// The export label and finish button follow the month's status, which an export changes.
  Future<void> _reloadSummary() async {
    try {
      final summary = (await _loadMonthContext()).summary;
      if (mounted && summary != null) {
        setState(() => _summary = summary);
      }
    } on Exception catch (error) {
      // Broad on purpose: the label is cosmetic, and the export itself already succeeded.
      debugPrint('Reloading month ${widget.monthId} after the export failed: $error');
    }
  }

  /// The month list and calendar show the status, which rendering and exporting change.
  void _refreshMonthLists() {
    final child = _child;
    if (mounted && child != null) {
      ref.invalidate(monthsProvider(child.id));
    }
  }

  void _backToEdit() {
    unawaited(Navigator.of(context).maybePop());
  }

  void _setPhase(_Phase phase) {
    if (mounted) {
      setState(() => _phase = phase);
    }
  }

  void _setUnavailable(String Function(AppLocalizations l10n) message) {
    if (mounted) {
      final text = message(AppLocalizations.of(context));
      setState(() {
        _phase = _Phase.unavailable;
        _message = text;
      });
    }
  }

  void _setFailed(String Function(AppLocalizations l10n) message, {required bool canRetry}) {
    if (mounted) {
      final text = message(AppLocalizations.of(context));
      setState(() {
        _phase = _Phase.failed;
        _message = text;
        _canRetry = canRetry;
      });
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
