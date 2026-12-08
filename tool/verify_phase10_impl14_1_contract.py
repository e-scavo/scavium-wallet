#!/usr/bin/env python3
"""Offline structural regression checks for impl14.1 native picker focus guard.

This is not a Flutter analyzer or a runtime Windows test.
"""
from pathlib import Path
import re
import sys

ROOT = Path(__file__).resolve().parents[1]

def source(relative):
    return (ROOT / relative).read_text(encoding='utf-8')


def native_picker_is_scoped(text: str, picker: str) -> bool:
    """Check a single picker call is the direct callback of the scoped guard.

    This is deliberately whitespace-tolerant (Dart formatter may break `ref`
    and chained invocations across lines). Require the actual picker call to
    occur exactly once, so an unguarded duplicate cannot slip through.
    This is an offline structural check, not a Dart parser or runtime proof.
    """
    calls = {
        'file': r'\bFilePicker\s*\.\s*platform\s*\.\s*pickFiles\s*\(',
        'save': r'\bgetSaveLocation\s*\(',
    }
    if picker not in calls:
        raise ValueError(f'Unsupported picker: {picker}')
    call = calls[picker]
    guarded = (
        r'\bref\s*\.\s*read\s*\(\s*nativeFileDialogGuardProvider\s*\)'
        r'\s*\.\s*runDialog\s*\(\s*\(\s*\)\s*=>\s*' + call
    )
    return len(re.findall(call, text)) == 1 and re.search(guarded, text) is not None


def verify():
    lease = source('lib/core/security/native_file_dialog_guard.dart')
    lifecycle = source('lib/core/security/app_lifecycle_guard.dart')
    deploy = source('lib/features/contracts/presentation/contract_deploy_screen.dart')
    restore = source('lib/features/wallet/presentation/restore_backup_screen.dart')
    export = source('lib/features/settings/presentation/export_backup_screen.dart')
    tests = source('test/native_file_dialog_lifecycle_test.dart')
    checks = {
        'inactive-scoped-exemption': 'state == AppLifecycleState.inactive' in lifecycle and 'permitsInactiveFocusLoss' in lifecycle,
        # impl15 adds a bounded Windows/non-secret transient-focus grace for
        # screenshots; ordinary focus loss still locks after the deadline,
        # and a hidden/paused/detached event still locks immediately.
        'normal-inactive-locks': (
            ('if (!ref.read(nativeFileDialogGuardProvider).permitsInactiveFocusLoss)' in lifecycle and '.lock()' in lifecycle)
            or (
                'if (_permitsGrace && !ref.read(appLockStateControllerProvider))' in lifecycle
                and 'Timer(focusGrace' in lifecycle
                and 'if (_isInactive &&' in lifecycle
                and 'ref.read(appLockStateControllerProvider.notifier).lock();' in lifecycle
                and 'TransientFocusPolicy.permitsShortFocusLoss' in lifecycle
                and 'TargetPlatform.windows' in lifecycle
                and '_cancelGrace();' in lifecycle
            )
        ),
        'background-locks': all(f'AppLifecycleState.{s}' in lifecycle for s in ('hidden','paused','detached')),
        'background-revokes-lease': 'nativeFileDialogGuardProvider).revoke()' in lifecycle,
        'picker-expiry-locks': 'Timer(_maximumFocusExemption' in lease and 'onTimeout:' in lease and 'appLockStateControllerProvider.notifier).lock()' in lease,
        'picker-release-finally': 'finally {' in lease and '_activeToken == token' in lease and 'revoke()' in lease,
        'picker-not-reentrant': "throw StateError('A native file dialog is already in progress.')" in lease,
        'artifact-dialog-scoped': native_picker_is_scoped(deploy, 'file'),
        'restore-dialog-scoped': native_picker_is_scoped(restore, 'file'),
        'export-dialog-scoped': native_picker_is_scoped(export, 'save'),
        'artifact-mount-guard': 'if (!mounted || files == null) return;' in deploy,
        'restore-mount-guard': 'if (!mounted || result == null' in restore,
        'offline-regressions': all(text in tests for text in ('ordinary focus loss', 'hidden', 'timeout', 'cancel', 'failure', 'inactive')),
        'no-wallet-key-edits': 'windows_secure_storage_guard' not in lease and 'wallet_repository_impl' not in lease,
        'handoff': (ROOT/'docs/phase10_impl14_1_native_picker_focus.md').is_file(),
    }
    for name, ok in checks.items():
        print(f'{"PASS" if ok else "FAIL"}: {name}')
    print(f'impl14.1 checks: {sum(checks.values())}/{len(checks)} PASS')
    return 0 if all(checks.values()) else 1

if __name__ == '__main__':
    sys.exit(verify())
