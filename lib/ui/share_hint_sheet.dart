import 'package:app/app/providers.dart';
import 'package:app/app/theme.dart';
import 'package:app/l10n/app_localizations.dart';
import 'package:app/ui/motion.dart';
import 'package:app/ui/share_steps.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Shows the hint sheet: items only arrive by sharing from the Gallery, Google Photos or
/// WhatsApp, as the app can't browse other apps' photos itself. The button opens Google Photos,
/// the one source the app can bring to the front.
Future<void> showShareHint(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    // As high as the steps need: by default a sheet stops at about half the screen.
    isScrollControlled: true,
    sheetAnimationStyle: sheetAnimation(context),
    builder: (_) => const _ShareHintSheet(),
  );
}

class _ShareHintSheet extends StatelessWidget {
  const _ShareHintSheet();

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(SPACE_L),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Text(
              AppLocalizations.of(context).shareHint,
              style: Theme.of(context).textTheme.bodyLarge,
            ),
            const SizedBox(height: SPACE_L),
            const ShareSteps(),
            const SizedBox(height: SPACE_L),
            OpenGooglePhotosButton(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              onOpened: () => Navigator.of(context).pop(),
            ),
          ],
        ),
      ),
    );
  }
}

/// Brings Google Photos to the front, where sharing starts; says so in place when it isn't
/// installed.
class OpenGooglePhotosButton extends ConsumerStatefulWidget {
  const OpenGooglePhotosButton({
    super.key,
    this.onOpened,
    this.crossAxisAlignment = CrossAxisAlignment.center,
  });

  /// Called once Google Photos was started, e.g. to close the sheet the button is on.
  final VoidCallback? onOpened;
  final CrossAxisAlignment crossAxisAlignment;

  @override
  ConsumerState<OpenGooglePhotosButton> createState() => _OpenGooglePhotosButtonState();
}

class _OpenGooglePhotosButtonState extends ConsumerState<OpenGooglePhotosButton> {
  bool _missing = false;

  Future<void> _open() async {
    final opened = await ref.read(appChannelProvider).openGooglePhotos();
    if (!mounted) {
      return;
    }
    if (opened) {
      widget.onOpened?.call();
    } else {
      setState(() => _missing = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: widget.crossAxisAlignment,
      children: <Widget>[
        if (_missing) ...<Widget>[
          Text(
            l10n.googlePhotosMissing,
            style: TextStyle(color: Theme.of(context).colorScheme.error),
          ),
          const SizedBox(height: SPACE_M),
        ],
        FilledButton.icon(
          onPressed: _open,
          icon: const Icon(Icons.photo_library_outlined),
          label: Text(l10n.openGooglePhotos),
        ),
      ],
    );
  }
}
