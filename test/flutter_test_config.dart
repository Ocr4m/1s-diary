import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

/// Runs every test under `test/` with [debugPrint] silenced.
///
/// The app logs what went wrong (a failed render, an unremovable file) with [debugPrint]; tests
/// that provoke those failures would otherwise bury real problems in expected noise. Tests that
/// assert a log line still capture it by swapping [debugPrint] themselves. A widget test's
/// failure report also goes through [debugPrint], so it is let through.
Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  _QuietTestBinding();
  final reportFailure = reportTestException;
  reportTestException = (details, testDescription) {
    _QuietTestBinding.loudly(() => reportFailure(details, testDescription));
  };
  await testMain();
}

/// The binding sets [debugPrint] to [debugPrintOverride] and checks after each widget test that
/// it is still that; overriding it here is what keeps a silenced [debugPrint] legal.
class _QuietTestBinding extends AutomatedTestWidgetsFlutterBinding {
  static bool _loud = false;

  static void loudly(VoidCallback report) {
    _loud = true;
    try {
      report();
    } finally {
      _loud = false;
    }
  }

  static void _quietPrint(String? message, {int? wrapWidth}) {
    if (_loud) {
      debugPrintSynchronously(message, wrapWidth: wrapWidth);
    }
  }

  @override
  DebugPrintCallback get debugPrintOverride => _quietPrint;
}
