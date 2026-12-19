// Standalone Dart test, no Flutter/plugin/network or real signing required.
import 'dart:io';
import 'build.dart' as build;

const sentinel = 'synthetic-only-private-value';

Future<void> main(List<String> args) async {
  final dart = Platform.resolvedExecutable;
  final script = Platform.script.toFilePath();
  if (args.isNotEmpty && args.first == 'child') {
    // Simulate a signer which echoes sensitive arguments on both streams.
    stdout.writeln(sentinel);
    stderr.writeln(sentinel);
    exit(args[1] == 'ok' ? 0 : 7);
  }
  if (args.isNotEmpty && args.first == 'probe') {
    await build.runPrivateCommand(dart, [
      '--disable-dart-dev',
      script,
      'child',
      args[1],
      sentinel,
    ], 'synthetic signer');
    return;
  }
  for (final mode in ['ok', 'fail']) {
    final result = await Process.run(dart, [
      '--disable-dart-dev',
      script,
      'probe',
      mode,
    ], runInShell: false);
    final output = '${result.stdout}\n${result.stderr}';
    if (output.contains(sentinel) ||
        result.exitCode != (mode == 'ok' ? 0 : 1)) {
      throw StateError('Private command regression: $mode');
    }
    if (!output.contains('synthetic signer')) {
      throw StateError('Missing safe diagnostic');
    }
    stdout.writeln('PASS: private command $mode, no sensitive child output');
  }
}
