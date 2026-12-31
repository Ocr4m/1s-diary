import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Play's limit for the "What's new in this version" text, per language.
const int WHATS_NEW_MAX_CHARS = 500;

/// The Play locales the release workflow sends release notes for.
const List<String> WHATS_NEW_LOCALES = ['en-US', 'de-DE'];

const String RELEASE_WORKFLOW = '.github/workflows/release.yml';

/// `version: 1.2.3+10203` from pubspec.yaml, split into its parts.
({int major, int minor, int patch, int code, String name}) pubspecVersion() {
  final line = File('pubspec.yaml').readAsLinesSync().firstWhere((l) => l.startsWith('version:'));
  final match = RegExp(r'^version:\s*(\d+)\.(\d+)\.(\d+)\+(\d+)\s*$').firstMatch(line);
  expect(match, isNotNull, reason: 'pubspec.yaml version must look like 1.2.3+10203: $line');
  final parts = [for (var i = 1; i <= 4; i++) int.parse(match!.group(i)!)];
  return (
    major: parts[0],
    minor: parts[1],
    patch: parts[2],
    code: parts[3],
    name: '${parts[0]}.${parts[1]}.${parts[2]}',
  );
}

void main() {
  test('pubspecVersionCodeFollowsTheVersionName', () {
    final version = pubspecVersion();

    // Play needs a higher version code for every upload; deriving it from the version name
    // keeps the two from drifting apart. Minor and patch get two digits each.
    expect(version.minor, lessThan(100));
    expect(version.patch, lessThan(100));
    expect(
      version.code,
      version.major * 10000 + version.minor * 100 + version.patch,
      reason: 'For ${version.name} the build number must be major * 10000 + minor * 100 + patch',
    );
  });

  test('changelogHasASectionForThePubspecVersion', () {
    final version = pubspecVersion();
    final changelog = File('CHANGELOG.md').readAsLinesSync();

    expect(
      changelog.where((l) => l.startsWith('## [${version.name}]')),
      hasLength(1),
      reason: 'The release workflow takes the GitHub release notes from this section',
    );
  });

  test('whatsNewTextsFitPlaysLimit', () {
    for (final locale in WHATS_NEW_LOCALES) {
      final file = File('docs/store/whatsnew/whatsnew-$locale');
      expect(file.existsSync(), isTrue, reason: '${file.path} is missing');

      final text = file.readAsStringSync().trim();
      expect(text, isNotEmpty, reason: '${file.path} is empty');
      expect(text.length, lessThanOrEqualTo(WHATS_NEW_MAX_CHARS), reason: file.path);
    }
  });

  test('releaseWorkflowKeepsItsSecretsAwayFromPullRequests', () {
    final workflow = File(RELEASE_WORKFLOW).readAsStringSync();

    // Signing secrets live in the protected "release" environment and only tags start it.
    expect(workflow, isNot(contains('pull_request')));
    expect(workflow, contains('environment: release'));
    expect(workflow, contains("tags: ['v*']"));
  });
}
