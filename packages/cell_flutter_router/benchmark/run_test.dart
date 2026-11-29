// Copyright (c) 2025-Present Lee Man Hoi Simon. See the AUTHORS file
// for details. Use of this source code is governed by a MIT or
// Apache-2.0 license that can be found in the LICENSE file.
//
// SPDX-License-Identifier: MIT OR Apache-2.0

// Flutter-test entry for benchmark/run.dart: this package's public barrel
// imports Flutter, so the benchmark runner executes under the Flutter test
// harness instead of the standalone Dart VM.
//
//   flutter test benchmark/run_test.dart

import 'package:flutter_test/flutter_test.dart';

import 'run.dart' as runner;

void main() {
  test('regression budgets are recorded or within allowance', runner.main);
}
