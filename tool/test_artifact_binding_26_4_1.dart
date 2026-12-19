// Standalone local regression: no build, signing tool or network.
import 'dart:io';
import 'build.dart' as build;

void check(bool value, String test) {
  if (!value) throw StateError(test);
  stdout.writeln('PASS: $test');
}

void main() {
  final dir = Directory.systemTemp.createTempSync('wallet-artifact-test-');
  try {
    final file = File('${dir.path}/test.apk')..writeAsStringSync('abc');
    final expectation = build.ArtifactExpectation(
      label: 'Android APK',
      paths: [file.path],
      releasePublished: true,
    );
    final report = build.resolveArtifactReport(expectation).toJson();
    check(
      report['size_bytes'] == 3 &&
          report['sha256'] ==
              'ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad',
      'known digest and size',
    );
    // Cross multiple read chunks, including a partial final chunk.
    file.writeAsBytesSync(List<int>.filled(1048577, 97));
    final large = build.resolveArtifactReport(expectation).toJson();
    check(
      large['size_bytes'] == 1048577 &&
          large['sha256'] ==
              '4a3f0c0c213adea174f9a3d4c13177315b588bdb2e9c1012d3d0bf0453ca0f6a',
      'streamed digest and exact size',
    );
    file.writeAsStringSync('');
    var rejected = false;
    try {
      build.resolveArtifactReport(expectation);
    } on StateError {
      rejected = true;
    }
    check(rejected, 'empty artifact rejected');
    file.deleteSync();
    check(
      !build.resolveArtifactReport(expectation).exists,
      'missing file rejected',
    );
    final local = build.resolveArtifactReport(
      build.ArtifactExpectation(
        label: 'Web',
        paths: [dir.path],
        releasePublished: false,
      ),
    );
    check(
      local.exists && !local.toJson().containsKey('sha256'),
      'local directory is not a published file',
    );
  } finally {
    dir.deleteSync(recursive: true);
  }
}
