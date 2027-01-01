import 'package:app/app/theme.dart';
import 'package:app/l10n/app_localizations.dart';
import 'package:app/ui/app_mark.dart';
import 'package:material_ui/material_ui.dart';

const double _PICTURE_SIZE = 48;
const double _TILE_GAP = 3;
const double _CHECK_SIZE = 14;

/// How items get in, as three pictured steps: select, share, pick this app. Sharing happens in
/// another app, which parents don't expect, so every place that asks for items shows it.
class ShareSteps extends StatelessWidget {
  const ShareSteps({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        _Step(number: 1, text: l10n.shareStepSelect, picture: const _SelectedItems()),
        const SizedBox(height: SPACE_M),
        _Step(number: 2, text: l10n.shareStepShare, picture: const _ShareSymbol()),
        const SizedBox(height: SPACE_M),
        _Step(
          number: 3,
          text: l10n.shareStepPickApp,
          picture: const AppMark(size: _PICTURE_SIZE),
        ),
      ],
    );
  }
}

class _Step extends StatelessWidget {
  const _Step({required this.number, required this.text, required this.picture});

  final int number;
  final String text;
  final Widget picture;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: <Widget>[
        ExcludeSemantics(
          child: SizedBox.square(dimension: _PICTURE_SIZE, child: picture),
        ),
        const SizedBox(width: SPACE_M),
        Expanded(child: Text('$number. $text', style: Theme.of(context).textTheme.titleMedium)),
      ],
    );
  }
}

/// A corner of any gallery: four pictures, two of them ticked.
class _SelectedItems extends StatelessWidget {
  const _SelectedItems();

  @override
  Widget build(BuildContext context) {
    return const Column(
      children: <Widget>[
        Expanded(
          child: Row(
            children: <Widget>[
              Expanded(child: _Item(selected: true)),
              SizedBox(width: _TILE_GAP),
              Expanded(child: _Item(selected: false)),
            ],
          ),
        ),
        SizedBox(height: _TILE_GAP),
        Expanded(
          child: Row(
            children: <Widget>[
              Expanded(child: _Item(selected: false)),
              SizedBox(width: _TILE_GAP),
              Expanded(child: _Item(selected: true)),
            ],
          ),
        ),
      ],
    );
  }
}

class _Item extends StatelessWidget {
  const _Item({required this.selected});

  final bool selected;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: selected ? colors.primary : colors.outlineVariant,
        borderRadius: BorderRadius.circular(RADIUS_S / 2),
      ),
      child: selected
          ? Center(
              child: Icon(Icons.check, size: _CHECK_SIZE, color: colors.onPrimary),
            )
          : const SizedBox.expand(),
    );
  }
}

class _ShareSymbol extends StatelessWidget {
  const _ShareSymbol();

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return DecoratedBox(
      decoration: BoxDecoration(color: colors.primaryContainer, shape: BoxShape.circle),
      child: Icon(Icons.share, color: colors.onPrimaryContainer),
    );
  }
}
