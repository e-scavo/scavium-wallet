import 'dart:convert';
import 'dart:io';

import 'package:cryptography/dart.dart';

Future<void> main(List<String> args) async {
  final options = BuildOptions.parse(args);

  logSection('SCAVIUM Wallet Build Automation');

  final pubspecFile = File('pubspec.yaml');
  if (!pubspecFile.existsSync()) {
    fail('pubspec.yaml not found in project root');
  }

  if (options.checkVersion) {
    validateExpectedTagAgainstPubspec(
      pubspecFile: pubspecFile,
      expectedTag: options.expectedTag,
    );

    logSection('DONE');
    success('Version validation completed successfully');
    return;
  }

  final versionInfo = resolveVersion(
    pubspecFile: pubspecFile,
    overrideVersion: options.version,
    noVersionBump: options.noVersionBump,
  );
  final expectedArtifacts = artifactExpectationsFor(options.platform);

  success('Using version ${versionInfo.fullVersion}');

  if (!options.skipClean) {
    await runCommand('flutter', ['clean']);
  } else {
    warn('Skipping flutter clean');
  }

  if (!options.skipPubGet) {
    await runCommand('flutter', ['pub', 'get']);
  } else {
    warn('Skipping flutter pub get');
  }

  switch (options.platform) {
    case BuildPlatform.androidApk:
      await buildAndroidApk(versionInfo);
      break;
    case BuildPlatform.androidBundle:
      await buildAndroidBundle(versionInfo);
      break;
    case BuildPlatform.web:
      await buildWeb(versionInfo);
      break;
    case BuildPlatform.windows:
      await buildWindows(versionInfo);
      break;
    case BuildPlatform.windowsMsix:
      await buildWindowsMsix(versionInfo);
      break;
    case BuildPlatform.all:
      await buildAndroidApk(versionInfo);
      await buildAndroidBundle(versionInfo);
      await buildWeb(versionInfo);
      await buildWindowsMsix(versionInfo);
      break;
  }

  final artifactReports = resolveArtifactReports(expectedArtifacts);
  final reportFile = writeReleaseReport(
    platform: options.platform,
    version: versionInfo,
    artifactReports: artifactReports,
  );
  showBuildSummary(
    platform: options.platform,
    version: versionInfo,
    artifactReports: artifactReports,
    reportFile: reportFile,
  );

  logSection('DONE');
  success('Build completed successfully: ${versionInfo.fullVersion}');
}

enum BuildPlatform { androidApk, androidBundle, web, windows, windowsMsix, all }

class BuildOptions {
  final BuildPlatform platform;
  final String? version;
  final bool noVersionBump;
  final bool skipClean;
  final bool skipPubGet;
  final bool checkVersion;
  final String? expectedTag;

  const BuildOptions({
    required this.platform,
    required this.version,
    required this.noVersionBump,
    required this.skipClean,
    required this.skipPubGet,
    required this.checkVersion,
    required this.expectedTag,
  });

  static BuildOptions parse(List<String> args) {
    BuildPlatform platform = BuildPlatform.all;
    String? version;
    bool noVersionBump = false;
    bool skipClean = false;
    bool skipPubGet = false;
    bool checkVersion = false;
    String? expectedTag;

    for (int i = 0; i < args.length; i++) {
      final arg = args[i];

      switch (arg) {
        case '--platform':
          if (i + 1 >= args.length) {
            fail('Missing value for --platform');
          }
          platform = parsePlatform(args[++i]);
          break;

        case '--version':
          if (i + 1 >= args.length) {
            fail('Missing value for --version');
          }
          version = args[++i].trim();
          break;

        case '--no-version-bump':
          noVersionBump = true;
          break;

        case '--skip-clean':
          skipClean = true;
          break;

        case '--skip-pub-get':
          skipPubGet = true;
          break;

        case '--check-version':
          checkVersion = true;
          break;

        case '--expected-tag':
          if (i + 1 >= args.length) {
            fail('Missing value for --expected-tag');
          }
          expectedTag = args[++i].trim();
          break;

        case '--help':
        case '-h':
          printUsage();
          exit(0);

        default:
          fail('Unknown argument: $arg');
      }
    }

    return BuildOptions(
      platform: platform,
      version: version,
      noVersionBump: noVersionBump,
      skipClean: skipClean,
      skipPubGet: skipPubGet,
      checkVersion: checkVersion,
      expectedTag: expectedTag,
    );
  }

  static BuildPlatform parsePlatform(String value) {
    switch (value.trim().toLowerCase()) {
      case 'android-apk':
        return BuildPlatform.androidApk;
      case 'android-bundle':
        return BuildPlatform.androidBundle;
      case 'web':
        return BuildPlatform.web;
      case 'windows':
        return BuildPlatform.windows;
      case 'windows-msix':
        return BuildPlatform.windowsMsix;
      case 'all':
        return BuildPlatform.all;
      default:
        fail(
          'Invalid platform: $value. Allowed: android-apk, android-bundle, web, windows, windows-msix, all',
        );
    }
  }
}

class VersionInfo {
  final String buildName;
  final int buildNumber;

  const VersionInfo({required this.buildName, required this.buildNumber});

  String get fullVersion => '$buildName+$buildNumber';
  String get msixVersion => '$buildName.$buildNumber';
}

class ArtifactExpectation {
  final String label;
  final List<String> paths;
  final bool releasePublished;
  final String? searchRoot;
  final String? latestExtension;

  const ArtifactExpectation({
    required this.label,
    required this.paths,
    required this.releasePublished,
    this.searchRoot,
    this.latestExtension,
  });
}

class ArtifactReport {
  final String label;
  final String path;
  final bool exists;
  final bool releasePublished;

  final int? sizeBytes;
  final String? sha256;

  const ArtifactReport({
    required this.label,
    required this.path,
    required this.exists,
    required this.releasePublished,
    this.sizeBytes,
    this.sha256,
  });

  Map<String, Object> toJson() {
    return {
      'label': label,
      'path': path,
      'exists': exists,
      'release_published': releasePublished,
      if (sizeBytes != null) 'size_bytes': sizeBytes!,
      if (sha256 != null) 'sha256': sha256!,
    };
  }
}

String platformLabel(BuildPlatform platform) {
  return switch (platform) {
    BuildPlatform.androidApk => 'android-apk',
    BuildPlatform.androidBundle => 'android-bundle',
    BuildPlatform.web => 'web',
    BuildPlatform.windows => 'windows',
    BuildPlatform.windowsMsix => 'windows-msix',
    BuildPlatform.all => 'all',
  };
}

void validateExpectedTagAgainstPubspec({
  required File pubspecFile,
  required String? expectedTag,
}) {
  if (expectedTag == null || expectedTag.isEmpty) {
    fail('Missing --expected-tag for version validation');
  }

  final versionInfo = readVersionInfo(pubspecFile);

  final normalizedTag = normalizeGitTag(expectedTag);
  if (normalizedTag == null) {
    fail(
      'Invalid expected tag format: $expectedTag. Expected forms like v0.2.1 or refs/tags/v0.2.1',
    );
  }

  if (normalizedTag != versionInfo.buildName) {
    fail(
      'Tag/pubspec mismatch. Tag=$normalizedTag, pubspec=${versionInfo.buildName}',
    );
  }

  success(
    'Tag matches pubspec version: $normalizedTag == ${versionInfo.buildName}',
  );
}

String? normalizeGitTag(String rawTag) {
  var value = rawTag.trim();

  if (value.startsWith('refs/tags/')) {
    value = value.substring('refs/tags/'.length);
  }

  if (!value.startsWith('v')) {
    return null;
  }

  final semantic = value.substring(1);
  final versionRegex = RegExp(r'^\d+\.\d+\.\d+$');

  if (!versionRegex.hasMatch(semantic)) {
    return null;
  }

  return semantic;
}

VersionInfo readVersionInfo(File pubspecFile) {
  final content = pubspecFile.readAsStringSync();

  final regex = RegExp(
    r'^version:\s*(\d+\.\d+\.\d+)\+(\d+)\s*$',
    multiLine: true,
  );

  final match = regex.firstMatch(content);
  if (match == null) {
    fail('Invalid pubspec version format. Expected: version: x.y.z+n');
  }

  final name = match.group(1);
  final build = match.group(2);

  if (name == null || build == null) {
    fail('Invalid pubspec version groups');
  }

  final buildNumber = int.tryParse(build);
  if (buildNumber == null) {
    fail('Invalid pubspec build number: $build');
  }

  return VersionInfo(buildName: name, buildNumber: buildNumber);
}

VersionInfo resolveVersion({
  required File pubspecFile,
  required String? overrideVersion,
  required bool noVersionBump,
}) {
  final current = readVersionInfo(pubspecFile);

  if (noVersionBump) {
    warn(
      '--no-version-bump set: leaving pubspec.yaml version unchanged at ${current.fullVersion}',
    );
    return current;
  }

  final content = pubspecFile.readAsStringSync();

  final regex = RegExp(
    r'^version:\s*(\d+\.\d+\.\d+)\+(\d+)\s*$',
    multiLine: true,
  );

  late final String newName;
  late final int newBuild;

  if (overrideVersion == null || overrideVersion.isEmpty) {
    newName = current.buildName;
    newBuild = current.buildNumber + 1;
    info(
      'Incrementing pubspec.yaml build number: ${current.fullVersion} -> $newName+$newBuild',
    );
  } else {
    final normalized = overrideVersion.trim();

    final versionRegex = RegExp(r'^\d+\.\d+\.\d+$');
    if (!versionRegex.hasMatch(normalized)) {
      fail('Invalid --version format. Use x.y.z');
    }

    if (normalized == current.buildName) {
      newName = normalized;
      newBuild = current.buildNumber + 1;
      info(
        'Version override matches pubspec.yaml; incrementing build number: ${current.fullVersion} -> $newName+$newBuild',
      );
    } else {
      newName = normalized;
      newBuild = 1;
      info(
        'Version override changes semantic version; resetting build number: ${current.fullVersion} -> $newName+$newBuild',
      );
    }
  }

  final newVersionLine = 'version: $newName+$newBuild';
  final updatedContent = content.replaceFirst(regex, newVersionLine);

  if (updatedContent == content) {
    fail('Failed to update pubspec.yaml version line');
  }

  pubspecFile.writeAsStringSync(updatedContent);
  success('Updated pubspec.yaml version to $newName+$newBuild');

  return VersionInfo(buildName: newName, buildNumber: newBuild);
}

Future<void> buildAndroidApk(VersionInfo version) async {
  logSection('Android APK');

  await runCommand('flutter', [
    'build',
    'apk',
    '--release',
    '--build-name=${version.buildName}',
    '--build-number=${version.buildNumber}',
  ]);

  success('Android APK built');
}

Future<void> buildAndroidBundle(VersionInfo version) async {
  logSection('Android App Bundle');

  await runCommand('flutter', [
    'build',
    'appbundle',
    '--release',
    '--build-name=${version.buildName}',
    '--build-number=${version.buildNumber}',
  ]);

  success('Android App Bundle built');
}

Future<void> buildWeb(VersionInfo version) async {
  logSection('Web');

  await runCommand('flutter', [
    'build',
    'web',
    '--release',
    '--build-name=${version.buildName}',
    '--build-number=${version.buildNumber}',
  ]);

  success('Web build created');
}

Future<void> buildWindows(VersionInfo version) async {
  logSection('Windows');

  await runCommand('flutter', [
    'build',
    'windows',
    '--release',
    '--build-name=${version.buildName}',
    '--build-number=${version.buildNumber}',
  ]);

  success('Windows build created');
}

void syncMsixVersion({
  required File pubspecFile,
  required VersionInfo version,
}) {
  var content = pubspecFile.readAsStringSync();
  final msixVersion = version.msixVersion;

  info(
    'Synchronizing msix_config.msix_version from resolved version ${version.fullVersion} as $msixVersion',
  );

  final hasMsixConfig = RegExp(
    r'^\s*msix_config\s*:\s*$',
    multiLine: true,
  ).hasMatch(content);

  if (!hasMsixConfig) {
    fail('msix_config section not found in pubspec.yaml');
  }

  final msixVersionRegex = RegExp(
    r'^(\s*msix_version\s*:\s*)(\d+\.\d+\.\d+\.\d+)\s*$',
    multiLine: true,
  );

  if (msixVersionRegex.hasMatch(content)) {
    content = content.replaceFirst(
      msixVersionRegex,
      '  msix_version: $msixVersion',
    );
  } else {
    final msixConfigLineRegex = RegExp(
      r'^(\s*msix_config\s*:\s*$)',
      multiLine: true,
    );

    content = content.replaceFirst(
      msixConfigLineRegex,
      'msix_config:\n  msix_version: $msixVersion',
    );
  }

  if (content == pubspecFile.readAsStringSync()) {
    success('msix_config.msix_version already synchronized at $msixVersion');
    return;
  }

  pubspecFile.writeAsStringSync(content);
  success('Synchronized msix_config.msix_version to $msixVersion');
}

// Keep CI signing overrides out of pubspec.yaml and out of build logs.
List<String> msixCreateArguments(Map<String, String> environment) {
  final arguments = ['run', 'msix:create'];
  const overrides = {
    'SCAVIUM_MSIX_LOGO_PATH': 'logo-path',
    'SCAVIUM_MSIX_CERT_PATH': 'certificate-path',
    'SCAVIUM_MSIX_CERT_PASSWORD': 'certificate-password',
  };
  for (final entry in overrides.entries) {
    final value = environment[entry.key];
    if (value != null && value.trim().isNotEmpty) {
      // One argument per option preserves spaces and special characters.
      arguments.add('--${entry.value}=$value');
    }
  }
  return arguments;
}

Future<void> buildWindowsMsix(VersionInfo version) async {
  logSection('Windows MSIX');

  final pubspecFile = File('pubspec.yaml');
  if (!pubspecFile.existsSync()) {
    fail('pubspec.yaml not found in project root');
  }

  syncMsixVersion(pubspecFile: pubspecFile, version: version);

  await buildWindows(version);

  final pubspecText = pubspecFile.readAsStringSync();

  final hasMsixConfig = RegExp(
    r'^\s*msix_config\s*:',
    multiLine: true,
  ).hasMatch(pubspecText);

  if (!hasMsixConfig) {
    fail('msix_config section not found in pubspec.yaml');
  }

  await runPrivateCommand(
    Platform.resolvedExecutable,
    msixCreateArguments(Platform.environment),
    'MSIX packaging',
  );

  final isCi = isRunningInCi();

  if (isCi) {
    warn(
      'CI environment detected: skipping extra signtool signing and verification',
    );
    success('Windows MSIX created successfully in CI');
    return;
  }

  await trySignMsix();
  await verifyMsixSignature();

  success('Windows MSIX created and verified');
}

bool isRunningInCi() {
  final ci = Platform.environment['CI'];
  if (ci == null) {
    return false;
  }

  return ci.toLowerCase() == 'true';
}

Future<void> verifyMsixSignature() async {
  final msixFile = findLatestMsixFile();

  if (msixFile == null || !msixFile.existsSync()) {
    fail('MSIX file not found for signature verification');
  }

  info('Verifying MSIX signature: ${msixFile.path}');

  final result = await Process.run('signtool', [
    'verify',
    '/pa',
    '/v',
    msixFile.path,
  ], runInShell: true);

  final stdoutText = (result.stdout ?? '').toString().trim();
  final stderrText = (result.stderr ?? '').toString().trim();

  if (stdoutText.isNotEmpty) {
    stdout.writeln(stdoutText);
  }
  if (stderrText.isNotEmpty) {
    stderr.writeln(stderrText);
  }

  if (result.exitCode != 0) {
    fail('MSIX signature verification failed');
  }

  success('MSIX signature verified successfully');
}

File? findLatestMsixFile() {
  return findLatestFile(searchRoot: 'build/windows', extension: '.msix');
}

File? findLatestFile({required String searchRoot, required String extension}) {
  final buildDir = Directory(searchRoot);

  if (!buildDir.existsSync()) {
    return null;
  }

  final matches =
      buildDir
          .listSync(recursive: true)
          .whereType<File>()
          .where((f) => f.path.toLowerCase().endsWith(extension.toLowerCase()))
          .toList();

  if (matches.isEmpty) {
    return null;
  }

  matches.sort((a, b) {
    final aModified = a.statSync().modified;
    final bModified = b.statSync().modified;
    return bModified.compareTo(aModified);
  });

  return matches.first;
}

Future<void> trySignMsix() async {
  final certPath =
      Platform.environment['SCAVIUM_CERT_PATH'] ??
      Platform.environment['SCAVIUM_MSIX_CERT_PATH'];
  final certPassword =
      Platform.environment['SCAVIUM_CERT_PASSWORD'] ??
      Platform.environment['SCAVIUM_MSIX_CERT_PASSWORD'];

  if (certPath == null || certPassword == null) {
    info('Skipping extra signtool signing (env certificate not configured)');
    return;
  }

  final msixFile = findLatestMsixFile();

  if (msixFile == null || !msixFile.existsSync()) {
    warn('MSIX file not found for signing');
    return;
  }

  info('Signing MSIX with signtool: ${msixFile.path}');

  await runPrivateCommand('signtool', [
    'sign',
    '/fd',
    'SHA256',
    '/f',
    certPath,
    '/p',
    certPassword,
    msixFile.path,
  ], 'MSIX signing');

  success('MSIX signed successfully with signtool');
}

/// The child may itself echo signing credentials, so never inherit or print
/// its output or exception details. Arguments remain visible to privileged
/// local process inspection; run signing only in a controlled environment.
Future<void> runPrivateCommand(
  String executable,
  List<String> arguments,
  String operation,
) async {
  info('Running: $operation (private arguments and output suppressed)');
  ProcessResult result;
  try {
    result = await Process.run(executable, arguments, runInShell: false);
  } catch (_) {
    fail('$operation could not start');
  }
  if (result.exitCode != 0) {
    fail('$operation failed with exit code ${result.exitCode}');
  }
}

Future<void> runCommand(String command, List<String> arguments) async {
  info('Running: $command ${arguments.join(' ')}');

  final process = await Process.start(
    command,
    arguments,
    runInShell: true,
    mode: ProcessStartMode.inheritStdio,
  );

  final exitCode = await process.exitCode;
  if (exitCode != 0) {
    fail(
      'Command failed with exit code $exitCode: $command ${arguments.join(' ')}',
    );
  }
}

List<ArtifactExpectation> artifactExpectationsFor(BuildPlatform platform) {
  final androidApk = ArtifactExpectation(
    label: 'Android APK',
    paths: const ['build/app/outputs/flutter-apk/app-release.apk'],
    releasePublished: true,
  );
  final androidBundle = ArtifactExpectation(
    label: 'Android App Bundle',
    paths: const ['build/app/outputs/bundle/release/app-release.aab'],
    releasePublished: true,
  );
  final web = ArtifactExpectation(
    label: 'Web',
    paths: const ['build/web'],
    releasePublished: false,
  );
  final windows = ArtifactExpectation(
    label: 'Windows runner',
    paths: const [
      'build/windows/x64/runner/Release',
      'build/windows/runner/Release',
    ],
    releasePublished: false,
  );
  final windowsMsix = ArtifactExpectation(
    label: 'Windows MSIX',
    paths: const ['build/windows/**/*.msix'],
    releasePublished: true,
    searchRoot: 'build/windows',
    latestExtension: '.msix',
  );

  return switch (platform) {
    BuildPlatform.androidApk => [androidApk],
    BuildPlatform.androidBundle => [androidBundle],
    BuildPlatform.web => [web],
    BuildPlatform.windows => [windows],
    BuildPlatform.windowsMsix => [windows, windowsMsix],
    BuildPlatform.all => [androidApk, androidBundle, web, windows, windowsMsix],
  };
}

List<ArtifactReport> resolveArtifactReports(
  List<ArtifactExpectation> expectations,
) {
  return expectations.map(resolveArtifactReport).toList(growable: false);
}

// Hash the actual file after building/signing, before any CI copy or rename.
ArtifactReport reportFileArtifact(ArtifactExpectation expectation, File file) {
  if (!expectation.releasePublished) {
    return ArtifactReport(
      label: expectation.label,
      path: file.path,
      exists: true,
      releasePublished: false,
    );
  }
  if (FileSystemEntity.typeSync(file.path, followLinks: false) !=
      FileSystemEntityType.file) {
    throw StateError('Expected regular release artifact');
  }
  final sink = const DartSha256().newHashSink();
  final input = file.openSync();
  var size = 0;
  try {
    while (true) {
      final chunk = input.readSync(1024 * 1024);
      if (chunk.isEmpty) break;
      size += chunk.length;
      sink.add(chunk);
    }
    if (size == 0 || input.lengthSync() != size) {
      throw StateError('Empty or changing release artifact');
    }
    sink.close();
    final digest =
        sink
            .hashSync()
            .bytes
            .map((byte) => byte.toRadixString(16).padLeft(2, '0'))
            .join();
    return ArtifactReport(
      label: expectation.label,
      path: file.path,
      exists: true,
      releasePublished: true,
      sizeBytes: size,
      sha256: digest,
    );
  } finally {
    input.closeSync();
  }
}

ArtifactReport resolveArtifactReport(ArtifactExpectation expectation) {
  final searchRoot = expectation.searchRoot;
  final latestExtension = expectation.latestExtension;

  if (searchRoot != null && latestExtension != null) {
    final latest = findLatestFile(
      searchRoot: searchRoot,
      extension: latestExtension,
    );

    if (latest != null) return reportFileArtifact(expectation, latest);
    return ArtifactReport(
      label: expectation.label,
      path: expectation.paths.join(' | '),
      exists: false,
      releasePublished: expectation.releasePublished,
    );
  }

  for (final path in expectation.paths) {
    final file = File(path);
    if (file.existsSync()) {
      return reportFileArtifact(expectation, file);
    }

    final dir = Directory(path);
    if (!expectation.releasePublished && dir.existsSync()) {
      return ArtifactReport(
        label: expectation.label,
        path: path,
        exists: true,
        releasePublished: expectation.releasePublished,
      );
    }
  }

  return ArtifactReport(
    label: expectation.label,
    path: expectation.paths.join(' | '),
    exists: false,
    releasePublished: expectation.releasePublished,
  );
}

void showBuildSummary({
  required BuildPlatform platform,
  required VersionInfo version,
  required List<ArtifactReport> artifactReports,
  required File reportFile,
}) {
  logSection('Build Summary');
  info('Platform: ${platformLabel(platform)}');
  info('Version: ${version.fullVersion}');
  info('Release report: ${reportFile.path}');

  logSection('Artifacts');

  for (final report in artifactReports) {
    final releaseState =
        report.releasePublished ? 'release asset' : 'local support';
    if (report.exists) {
      success('${report.label} [$releaseState]: ${report.path}');
    } else {
      warn(
        '${report.label} [$releaseState]: missing expected output (${report.path})',
      );
    }
  }

  final missing = artifactReports.where((report) => !report.exists).toList();
  if (missing.isNotEmpty) {
    final labels = missing.map((report) => report.label).join(', ');
    fail('Missing expected build artifacts: $labels');
  }
}

File writeReleaseReport({
  required BuildPlatform platform,
  required VersionInfo version,
  required List<ArtifactReport> artifactReports,
}) {
  final reportDir = Directory('build/release');
  reportDir.createSync(recursive: true);

  final reportFile = File(
    '${reportDir.path}/release-report-${platformLabel(platform)}.json',
  );
  final missing = artifactReports.where((report) => !report.exists).toList();
  final payload = <String, Object>{
    'tool': 'scavium_wallet_build',
    'generated_at': DateTime.now().toUtc().toIso8601String(),
    'platform': platformLabel(platform),
    'version': {
      'name': version.buildName,
      'build_number': version.buildNumber,
      'full': version.fullVersion,
    },
    'artifacts': artifactReports.map((report) => report.toJson()).toList(),
    'missing_artifacts': missing.map((report) => report.label).toList(),
    'release_published_platforms':
        artifactReports
            .where((report) => report.releasePublished)
            .map((report) => report.label)
            .toList(),
    'local_supported_only_platforms':
        artifactReports
            .where((report) => !report.releasePublished)
            .map((report) => report.label)
            .toList(),
    'checksum_boundary':
        'Release file digests are computed before staging; SHA256SUMS.txt is generated over staged assets.',
    'sensitive_data_policy':
        'Report excludes secrets, signing passwords, private keys, mnemonic data, wallet addresses, signatures, and backup payload data.',
  };

  const encoder = JsonEncoder.withIndent('  ');
  reportFile.writeAsStringSync('${encoder.convert(payload)}\n');
  return reportFile;
}

void printUsage() {
  stdout.writeln('''
SCAVIUM Wallet build tool

Usage:
  dart run tool/build.dart [options]

Options:
  --platform <value>       android-apk | android-bundle | web | windows | windows-msix | all
  --version <x.y.z>        Override base version. If changed, build number resets to 1
  --no-version-bump        Do not modify pubspec.yaml version
  --skip-clean             Skip flutter clean
  --skip-pub-get           Skip flutter pub get
  --check-version          Validate expected tag against pubspec.yaml semantic version
  --expected-tag <tag>     Expected Git tag, for example v0.2.1
  --help, -h               Show this help

Examples:
  dart run tool/build.dart --platform all
  dart run tool/build.dart --platform android-bundle
  dart run tool/build.dart --platform all --version 0.2.2
  dart run tool/build.dart --platform windows-msix --no-version-bump
  dart run tool/build.dart --check-version --expected-tag v0.2.1
''');
}

void logSection(String text) {
  stdout.writeln('');
  stdout.writeln('========================================');
  stdout.writeln(text);
  stdout.writeln('========================================');
}

void info(String text) {
  stdout.writeln('[INFO] $text');
}

void success(String text) {
  stdout.writeln('[OK] $text');
}

void warn(String text) {
  stdout.writeln('[WARN] $text');
}

Never fail(String text) {
  stderr.writeln('[ERROR] $text');
  exit(1);
}
