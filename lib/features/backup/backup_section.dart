import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/widgets/buttons.dart';
import '../../core/widgets/cards.dart';
import '../../core/widgets/dialogs.dart';
import '../calculator/services/dates.dart';
import 'backup_service.dart';
import 'passphrase_dialog.dart';

/// "Backup and restore" in Settings.
class BackupSection extends ConsumerStatefulWidget {
  const BackupSection({super.key});

  @override
  ConsumerState<BackupSection> createState() => _BackupSectionState();
}

class _BackupSectionState extends ConsumerState<BackupSection> {
  bool _busy = false;

  /// Runs one file action at a time and reports the outcome. The messenger is held up front because a restore can
  /// move the person to another screen.
  Future<void> _run(Future<String?> Function() action, String failure) async {
    if (_busy) return;
    setState(() => _busy = true);
    final messenger = ScaffoldMessenger.of(context);
    String? message;
    try {
      message = await action();
    } on BackupException catch (e) {
      message = e.message;
    } on PlatformException {
      message = failure;
    } on MissingPluginException {
      message = failure;
    }
    if (message != null) {
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(message), behavior: SnackBarBehavior.floating));
    }
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _export() => _run(() async {
        final now = DateTime.now();
        final service = ref.read(backupServiceProvider);
        // Prepared first, so a problem such as an unreadable photo is reported before a passphrase is asked for.
        final plain = await service.prepare(now: now);
        if (!mounted) return null;
        final passphrase = await askNewPassphrase(context);
        if (passphrase == null) return 'Backup not saved.';
        final text = await service.seal(plain, passphrase);
        final saved = await ref.read(backupFilesProvider).save('CitizenshipNZ-backup-${dateToIso(now)}.json', text);
        return saved ? 'Backup saved.' : 'Backup not saved.';
      }, 'The backup could not be saved.');

  Future<void> _import() => _run(() async {
        final text = await ref.read(backupFilesProvider).open();
        if (text == null) return null;
        final file = readBackupFile(text);
        final service = ref.read(backupServiceProvider);
        Backup? backup = file is Backup ? file : null; // a version 1 file needs no passphrase
        var wrong = false;
        while (backup == null) {
          if (!mounted) return null;
          final passphrase = await askPassphrase(context, wrong: wrong);
          if (passphrase == null) return 'Nothing was changed.';
          backup = await service.unlock(file as EncryptedBackup, passphrase);
          wrong = true;
        }
        if (!mounted) return null;
        final restoring = backup;
        final made = formatLong(dateToIso(restoring.createdAt.toLocal()));
        final ok = await confirmAction(
          context,
          title: 'Replace the data on this iPhone?',
          message: 'Backup from $made: ${restoring.summary.description}.\n\n'
              '${service.hasData ? 'This iPhone now has: ${service.current().description}. All of it will be replaced.' : 'This iPhone has no saved data.'}',
          confirmLabel: 'Replace',
          destructive: true,
        );
        if (!ok) return 'Nothing was changed.';
        await service.restore(restoring);
        return 'Backup restored.';
      }, 'That file could not be opened.');

  @override
  Widget build(BuildContext context) {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const SectionHeader('Backup and restore',
          subtitle: 'The file holds your name, email and travel dates. It is encrypted with a passphrase you choose.'),
      const SizedBox(height: 12),
      AppButton(label: 'Save a backup file', kind: ButtonKind.secondary, icon: Icons.save_alt_rounded, onPressed: _export),
      const SizedBox(height: 8),
      AppButton(label: 'Restore from a backup file', kind: ButtonKind.secondary, icon: Icons.restore_rounded, onPressed: _import),
    ]);
  }
}
