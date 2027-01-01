import 'dart:io';

import 'package:app/app/theme.dart';
import 'package:app/domain/local_date.dart';
import 'package:app/domain/media_item.dart';
import 'package:app/domain/month_plan.dart';
import 'package:app/l10n/app_localizations.dart';
import 'package:app/ui/formatting.dart';
import 'package:app/ui/motion.dart';
import 'package:material_ui/material_ui.dart';

const double THUMBNAIL_SIZE = 56;

/// Thumbnails are decoded small: a borrow list may hold hundreds of them.
/// By height, high enough that an upright still is also wide enough for the square.
const int THUMBNAIL_DECODE_HEIGHT = 300;
const double USED_OPACITY = 0.4;
const double _THUMBNAIL_RADIUS = RADIUS_S;
const double _KIND_ICON_SIZE = 18;
const double _SHEET_INITIAL_SIZE = 0.6;
const double _SHEET_MAX_SIZE = 0.9;
const double _PADDING = SPACE_M;

/// Lists the month's items from other days, nearest first; resolves to the chosen item's key.
/// Items already used on a day are dimmed and can't be chosen.
class BorrowSheet extends StatelessWidget {
  const BorrowSheet({super.key, required this.day, required this.candidates});

  final LocalDate day;
  final List<BorrowCandidate> candidates;

  static Future<String?> show(
    BuildContext context, {
    required LocalDate day,
    required List<BorrowCandidate> candidates,
  }) {
    return showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      sheetAnimationStyle: sheetAnimation(context),
      builder: (_) => BorrowSheet(day: day, candidates: candidates),
    );
  }

  @override
  Widget build(BuildContext context) {
    final locale = Localizations.localeOf(context).toLanguageTag();
    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: _SHEET_INITIAL_SIZE,
      maxChildSize: _SHEET_MAX_SIZE,
      builder: (context, controller) => ListView.builder(
        controller: controller,
        itemCount: candidates.length + 1,
        itemBuilder: (context, index) {
          if (index == 0) {
            return _header(context, locale);
          }
          return _row(context, candidates[index - 1], locale);
        },
      ),
    );
  }

  Widget _header(BuildContext context, String locale) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(_PADDING, 0, _PADDING, _PADDING),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            l10n.borrowTitle(formatDayTitle(day, locale: locale)),
            style: theme.textTheme.titleMedium,
          ),
          Text(
            candidates.isEmpty ? l10n.borrowNone : l10n.borrowNearest,
            style: theme.textTheme.bodySmall,
          ),
        ],
      ),
    );
  }

  Widget _row(BuildContext context, BorrowCandidate candidate, String locale) {
    final usedOn = candidate.usedOn;
    final l10n = AppLocalizations.of(context);
    return ListTile(
      key: Key('candidate-${candidate.item.key}'),
      enabled: !candidate.isUsed,
      leading: ItemThumbnail(item: candidate.item, dimmed: candidate.isUsed),
      title: Text(
        '${formatDayTitle(candidate.captureDay, locale: locale)} · '
        '${kindLabel(l10n, candidate.item.kind)}',
      ),
      subtitle: Text(
        usedOn != null
            ? l10n.borrowUsedOn(formatShortDay(usedOn, locale: locale))
            : l10n.borrowDaysAway(candidate.distanceDays),
      ),
      onTap: candidate.isUsed ? null : () => Navigator.of(context).pop(candidate.item.key),
    );
  }
}

/// A small still of an item; moving items carry a kind icon.
class ItemThumbnail extends StatelessWidget {
  const ItemThumbnail({super.key, required this.item, this.dimmed = false});

  final MediaItem item;
  final bool dimmed;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final kindIcon = switch (item.kind) {
      MediaKind.video => Icons.play_circle_outline,
      MediaKind.motionPhoto => Icons.motion_photos_on_outlined,
      MediaKind.photo => null,
    };
    return Opacity(
      opacity: dimmed ? USED_OPACITY : 1,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(_THUMBNAIL_RADIUS),
        child: SizedBox.square(
          dimension: THUMBNAIL_SIZE,
          child: Stack(
            fit: StackFit.expand,
            children: <Widget>[
              Image(
                image: ResizeImage(
                  FileImage(File(item.stillPath)),
                  height: THUMBNAIL_DECODE_HEIGHT,
                ),
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => ColoredBox(
                  color: colors.surfaceContainerHighest,
                  child: Icon(Icons.image_not_supported_outlined, color: colors.onSurfaceVariant),
                ),
              ),
              if (kindIcon != null)
                Align(
                  alignment: Alignment.bottomLeft,
                  child: Icon(
                    kindIcon,
                    size: _KIND_ICON_SIZE,
                    color: Colors.white,
                    shadows: const <Shadow>[Shadow(blurRadius: 2)],
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
