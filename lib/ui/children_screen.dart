import 'package:app/app/providers.dart';
import 'package:app/app/theme.dart';
import 'package:app/data/month_repository.dart';
import 'package:app/l10n/app_localizations.dart';
import 'package:app/ui/states.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Long enough for any first name, short enough for titles and exported file names.
const int CHILD_NAME_MAX_LENGTH = 40;

/// Asks for a new child's name and adds the child; true when one was added.
Future<bool> addChildInteractively(BuildContext context, WidgetRef ref) async {
  final repository = ref.read(monthRepositoryProvider);
  final name = await showDialog<String>(
    context: context,
    builder: (_) => ChildNameDialog(
      title: AppLocalizations.of(context).childrenAdd,
      action: AppLocalizations.of(context).commonAdd,
    ),
  );
  if (name == null) {
    return false;
  }
  await repository.addChild(name);
  if (context.mounted) {
    ref.invalidate(childrenProvider);
  }
  return true;
}

/// The children with a diary: adding one is free, and a tap renames one.
class ChildrenScreen extends ConsumerWidget {
  const ChildrenScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final children = ref.watch(childrenProvider);
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.childrenTitle)),
      body: children.when(
        data: (value) => value.isEmpty
            ? CenteredScroll(
                child: EmptyState(
                  icon: Icons.child_care,
                  title: l10n.childrenEmptyTitle,
                  message: l10n.childrenEmptyMessage,
                ),
              )
            : ListView(
                padding: const EdgeInsets.symmetric(vertical: SPACE_S),
                children: <Widget>[
                  for (final child in value)
                    _ChildTile(
                      child: child,
                      onTap: () => runReportingFailure(
                        context,
                        'Renaming child ${child.id}',
                        () => _rename(context, ref, child),
                      ),
                    ),
                ],
              ),
        error: (error, _) => ErrorState(
          message: l10n.childrenLoadError,
          onRetry: () => ref.invalidate(childrenProvider),
        ),
        loading: () => const Center(child: CircularProgressIndicator()),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => runReportingFailure(
          context,
          'Adding a child',
          () => addChildInteractively(context, ref),
        ),
        icon: const Icon(Icons.person_add),
        label: Text(l10n.childrenAdd),
      ),
    );
  }

  Future<void> _rename(BuildContext context, WidgetRef ref, Child child) async {
    final repository = ref.read(monthRepositoryProvider);
    final l10n = AppLocalizations.of(context);
    final name = await showDialog<String>(
      context: context,
      builder: (_) => ChildNameDialog(
        title: l10n.childrenRename,
        action: l10n.commonSave,
        initialName: child.name,
      ),
    );
    if (name == null || name == child.name) {
      return;
    }
    await repository.renameChild(child.id, name);
    if (context.mounted) {
      ref.invalidate(childrenProvider);
    }
  }
}

class _ChildTile extends StatelessWidget {
  const _ChildTile({required this.child, required this.onTap});

  final Child child;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return ListTile(
      leading: CircleAvatar(
        backgroundColor: colors.secondaryContainer,
        foregroundColor: colors.onSecondaryContainer,
        child: Text(child.name.characters.first.toUpperCase()),
      ),
      title: Text(child.name),
      trailing: const Icon(Icons.edit_outlined),
      onTap: onTap,
    );
  }
}

/// Asks for a child's name; pops with the trimmed name.
class ChildNameDialog extends StatefulWidget {
  const ChildNameDialog({
    super.key,
    required this.title,
    required this.action,
    this.initialName = '',
  });

  final String title;
  final String action;
  final String initialName;

  @override
  State<ChildNameDialog> createState() => _ChildNameDialogState();
}

class _ChildNameDialogState extends State<ChildNameDialog> {
  late final TextEditingController _name = TextEditingController(text: widget.initialName);

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  void _submit() {
    final name = _name.text.trim();
    if (name.isNotEmpty) {
      Navigator.of(context).pop(name);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return AlertDialog(
      title: Text(widget.title),
      content: TextField(
        controller: _name,
        autofocus: true,
        maxLength: CHILD_NAME_MAX_LENGTH,
        textCapitalization: TextCapitalization.words,
        decoration: InputDecoration(labelText: l10n.commonName),
        onSubmitted: (_) => _submit(),
      ),
      actions: <Widget>[
        TextButton(onPressed: () => Navigator.of(context).pop(), child: Text(l10n.commonCancel)),
        FilledButton(onPressed: _submit, child: Text(widget.action)),
      ],
    );
  }
}
