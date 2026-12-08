import 'dart:io';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';
import 'package:scavium_wallet/core/security/native_file_dialog_guard.dart';
import 'package:scavium_wallet/features/wallet/application/wallet_backup_controller.dart';
import 'package:scavium_wallet/features/wallet/data/wallet_repository_impl.dart';
import 'package:scavium_wallet/shared/widgets/feedback/app_snackbar.dart';
import 'package:scavium_wallet/shared/widgets/scavium_scaffold.dart';
import 'package:share_plus/share_plus.dart';

class ExportBackupScreen extends ConsumerStatefulWidget {
  const ExportBackupScreen({super.key});

  @override
  ConsumerState<ExportBackupScreen> createState() => _ExportBackupScreenState();
}

class _ExportBackupScreenState extends ConsumerState<ExportBackupScreen> {
  final _passwordController = TextEditingController();
  final _confirmController = TextEditingController();

  bool _loading = false;
  String? _error;

  @override
  void dispose() {
    _passwordController.dispose();
    _confirmController.dispose();
    super.dispose();
  }

  Future<void> _export() async {
    final password = _passwordController.text.trim();
    final confirm = _confirmController.text.trim();

    if (password.isEmpty) {
      setState(() => _error = 'Password is required');
      return;
    }

    if (password.length < 8) {
      setState(() => _error = 'Password must be at least 8 characters');
      return;
    }

    if (password != confirm) {
      setState(() => _error = 'Passwords do not match');
      return;
    }

    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final controller = ref.read(walletBackupControllerProvider);
      final repository = ref.read(walletRepositoryProvider);

      final profile = await repository.loadWalletProfile();
      if (profile == null) {
        throw Exception(safeBackupExportErrorMessage());
      }

      final backupJson = await controller.exportEncryptedBackup(
        password: password,
      );

      final fileName = controller.buildDefaultBackupFileName(
        address: profile.account.address,
        network: 'testnet', // ← ajustar si luego tenés config dinámica
      );
      if (_isDesktopPlatform) {
        final savePath = await _pickBackupSavePath(fileName);

        if (savePath == null || savePath.trim().isEmpty) {
          if (mounted) {
            AppSnackbar.showInfo(context, 'Backup export cancelled');
          }
          return;
        }

        final file = File(savePath);
        await file.writeAsString(backupJson);

        if (mounted) {
          AppSnackbar.showInfo(context, 'Encrypted backup saved successfully');
        }
        return;
      }

      final dir = await getTemporaryDirectory();
      final file = File('${dir.path}/$fileName');
      await file.writeAsString(backupJson);

      await SharePlus.instance.share(
        ShareParams(
          files: [XFile(file.path)],
          text: 'SCAVIUM Wallet encrypted backup',
        ),
      );

      if (mounted) {
        AppSnackbar.showInfo(
          context,
          'Encrypted backup generated successfully',
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() => _error = safeBackupExportErrorMessage(e));
      }
    } finally {
      if (mounted) {
        setState(() => _loading = false);
      }
    }
  }

  Future<String?> _pickBackupSavePath(String suggestedName) async {
    if (!_isDesktopPlatform) {
      return null;
    }

    final location = await ref
        .read(nativeFileDialogGuardProvider)
        .runDialog(
          () => getSaveLocation(
            suggestedName: suggestedName,
            acceptedTypeGroups: const [
              XTypeGroup(label: 'SCAVIUM Wallet Backup', extensions: ['scwb']),
            ],
          ),
        );

    return location?.path;
  }

  bool get _isDesktopPlatform {
    if (kIsWeb) {
      return false;
    }

    return Platform.isWindows || Platform.isLinux || Platform.isMacOS;
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return ScaviumScaffold(
      appBar: AppBar(title: const Text('Export Backup')),
      child: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          const Text(
            'Create a password-protected backup file of your wallet.',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 12),
          const Text(
            'Important:',
            style: TextStyle(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          const Text(
            '- Anyone with this backup file and its password can restore and access your wallet.',
          ),
          const SizedBox(height: 4),
          const Text(
            '- SCAVIUM cannot recover a lost backup password or decrypt the file for you.',
          ),
          const SizedBox(height: 4),
          const Text(
            '- Do not store the password in the same place as the backup file.',
          ),
          const SizedBox(height: 4),
          const Text(
            '- Keep the exported file private. It contains encrypted wallet recovery material.',
          ),
          const SizedBox(height: 24),
          TextField(
            controller: _passwordController,
            obscureText: true,
            decoration: const InputDecoration(labelText: 'Backup password'),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _confirmController,
            obscureText: true,
            decoration: const InputDecoration(
              labelText: 'Confirm backup password',
            ),
          ),
          const SizedBox(height: 20),
          if (_error != null) ...[
            Text(_error!, style: TextStyle(color: colorScheme.error)),
            const SizedBox(height: 12),
          ],
          ElevatedButton(
            onPressed: _loading ? null : _export,
            child:
                _loading
                    ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                    : const Text('Export encrypted backup'),
          ),
        ],
      ),
    );
  }
}
