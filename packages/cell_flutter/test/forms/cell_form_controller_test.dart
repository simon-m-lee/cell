// Copyright (c) 2025-Present Lee Man Hoi Simon. See the AUTHORS file
// for details. Use of this source code is governed by a MIT or
// Apache-2.0 license that can be found in the LICENSE file.
//
// SPDX-License-Identifier: MIT OR Apache-2.0

// Deliverable 2.1 — CellFormController unit tests. These run without a
// widget tree: the controller is plain Dart over core cells (RFC-004).

import 'dart:async';

import 'package:cell_flutter/testing.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('CellFormController.validation', () {
    test('sync validators run in registration order', () async {
      final name = Cell.state<String>(initial: '');
      final email = Cell.state<String>(initial: 'a@b.c');
      final form = CellFormController()
        ..aggregate('name', name.cell,
            validator: (v) => (v?.isEmpty ?? true) ? 'Name required' : null)
        ..aggregate('email', email.cell,
            validator: (v) => (v?.contains('@') ?? false) ? null : 'Bad email');
      await pumpEventQueue();

      expect(form.isValid.value, isFalse);

      name.update('ada');
      await pumpEventQueue();
      expect(form.isValid.value, isTrue);
      expect(form.errorCellOf('name'), isNotNull);
    });

    test('async validation passes and fails', () async {
      final username = Cell.state<String>(initial: 'ada');
      final form = CellFormController()
        ..aggregate(
          'username',
          username.cell,
          asyncValidator: (v) async =>
              v == 'taken' ? 'Username taken' : null,
        );
      await pumpEventQueue();

      expect(form.isValid.value, isTrue);

      username.update('taken');
      await pumpEventQueue();
      expect(form.isValid.value, isFalse);
      final errors = await _submitErrors(form);
      expect(errors, {'username': 'Username taken'});
    });

    test('stale async results are discarded when the value changes '
        'mid-flight', () async {
      final completers = <String, Completer<String?>>{};
      final username = Cell.state<String>(initial: 'ada');
      // The initial validation starts on 'ada' at aggregate time.
      completers['ada'] = Completer<String?>();
      final form = CellFormController()
        ..aggregate(
          'username',
          username.cell,
          asyncValidator: (v) => completers[v]!.future,
        );
      await pumpEventQueue();
      expect(completers['ada']!.isCompleted, isFalse);

      // The value changes mid-flight; the new value's validation starts.
      completers['ada2'] = Completer<String?>();
      username.update('ada2');
      await pumpEventQueue();

      // The stale 'ada' result must be discarded.
      completers['ada']!.complete('stale error');
      await pumpEventQueue();
      expect(form.isValid.value, isTrue,
          reason: 'stale async failure must not invalidate the form');

      completers['ada2']!.complete(null);
      await pumpEventQueue();
      expect(form.isValid.value, isTrue);
    });

    test('validation failures emit error pulses on the error cell '
        '(unified taxonomy)', () async {
      final age = Cell.state<int>(initial: 17);
      final form = CellFormController()
        ..aggregate('age', age.cell,
            validator: (v) => (v ?? 0) < 18 ? 'Too young' : null);
      await pumpEventQueue();

      final recorder = form.errorCellOf('age').recordPulses();
      addTearDown(recorder.stop);
      await form.validate();

      final errors = recorder.recordErrorPulses();
      expect(errors, hasLength(1));
      expect(errors.single.payload, 'Too young');

      age.update(21);
      await pumpEventQueue();
      final last = recorder.pulses.last;
      expect(last.type, isNot('error'),
          reason: 'a pass emits a data pulse (null payload)');
      expect(last.payload, isNull);
    });
  });

  group('CellFormController.dirtyFields', () {
    test('tracks edits and clears on successful submit', () async {
      final a = Cell.state<String>(initial: '');
      final b = Cell.state<String>(initial: '');
      final form = CellFormController()
        ..aggregate('a', a.cell)
        ..aggregate('b', b.cell);
      await pumpEventQueue();
      expect(form.dirtyFields.value, isEmpty);

      a.update('x');
      await pumpEventQueue();
      expect(form.dirtyFields.value, {'a'});

      b.update('y');
      await pumpEventQueue();
      expect(form.dirtyFields.value, {'a', 'b'});

      final result = await form.submit();
      expect(result.isSuccess, isTrue);
      expect(form.dirtyFields.value, isEmpty);

      a.update('z');
      await pumpEventQueue();
      expect(form.dirtyFields.value, {'a'});
    });

    test('reset re-baselines and clears dirty flags', () async {
      final a = Cell.state<String>(initial: '');
      final form = CellFormController()..aggregate('a', a.cell);
      await pumpEventQueue();

      a.update('x');
      await pumpEventQueue();
      expect(form.dirtyFields.value, {'a'});

      form.reset();
      expect(form.dirtyFields.value, isEmpty);

      a.update('y');
      await pumpEventQueue();
      expect(form.dirtyFields.value, {'a'});
    });
  });

  group('CellFormController.submit', () {
    test('gates submission: onValid not called while invalid', () async {
      final name = Cell.state<String>(initial: '');
      final form = CellFormController()
        ..aggregate('name', name.cell,
            validator: (v) => (v?.isEmpty ?? true) ? 'Required' : null);
      await pumpEventQueue();

      var saved = false;
      final result = await form.submit(onValid: () async => saved = true);

      expect(result.isSuccess, isFalse);
      expect(result.status, CellFormSubmitStatus.invalid);
      expect(result.fieldErrors, {'name': 'Required'});
      expect(saved, isFalse);

      name.update('ada');
      await pumpEventQueue();
      final second = await form.submit(onValid: () async => saved = true);
      expect(second.isSuccess, isTrue);
      expect(saved, isTrue);
      expect(form.dirtyFields.value, isEmpty);
    });
  });

  group('CellFormController.values', () {
    test('aggregates every field value', () async {
      final a = Cell.state<String>(initial: 'one');
      final b = Cell.state<int>(initial: 2);
      final form = CellFormController()
        ..aggregate('a', a.cell)
        ..aggregate('b', b.cell);
      await pumpEventQueue();

      expect(form.values.value, {'a': 'one', 'b': 2});

      a.update('uno');
      await pumpEventQueue();
      expect(form.values.value, {'a': 'uno', 'b': 2});
    });

    test('re-aggregation merges validators instead of clobbering', () async {
      final name = Cell.state<String>(initial: '');
      final form = CellFormController()
        ..aggregate('name', name.cell,
            validator: (v) => (v?.isEmpty ?? true) ? 'Required' : null);
      await pumpEventQueue();

      // Widget-side registration (what CellFormField does): no validators
      // passed — the caller's validator must survive.
      form.aggregate('name', name.cell);
      await pumpEventQueue();
      expect(form.isValid.value, isFalse,
          reason: 'merge must keep the original validator');
    });
  });
}

Future<Map<String, String>> _submitErrors(CellFormController form) async {
  final result = await form.submit();
  return result.fieldErrors;
}
