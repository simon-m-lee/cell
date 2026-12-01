// Copyright (c) 2025-Present Lee Man Hoi Simon. See the AUTHORS file
// for details. Use of this source code is governed by a MIT or
// Apache-2.0 license that can be found in the LICENSE file.
//
// SPDX-License-Identifier: MIT OR Apache-2.0

// Deliverable 2.1d — the three runnable CellForm examples from RFC-004:
// a simple form, an async-validation form, and a nested-CellScope form.
// Each example is pumped here and asserted end-to-end.

import 'dart:async';

import 'package:cell_flutter/cell_flutter.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// Example 1 — a simple form (name + email, sync validation).
class _SimpleForm extends StatefulWidget {
  const _SimpleForm();

  @override
  State<_SimpleForm> createState() => _SimpleFormState();
}

class _SimpleFormState extends State<_SimpleForm> {
  final name = Cell.state<String>(initial: '');
  final email = Cell.state<String>(initial: '');
  late final form = CellFormController()
    ..aggregate('name', name.cell,
        validator: (v) => (v?.isEmpty ?? true) ? 'Name required' : null)
    ..aggregate('email', email.cell,
        validator: (v) => (v?.contains('@') ?? false) ? null : 'Bad email');

  String status = 'idle';

  @override
  void dispose() {
    form.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        CellTextField(cell: name.cell, decoration: const InputDecoration(
          labelText: 'Name',
        )),
        CellTextField(cell: email.cell, decoration: const InputDecoration(
          labelText: 'Email',
        )),
        CellValueBuilder<bool>(
          cell: form.isValid,
          builder: (_, valid) => Text('valid:${valid ?? false}'),
        ),
        TextButton(
          onPressed: () async {
            final result = await form.submit(onValid: () async {
              setState(() => status = 'saved');
            });
            if (!result.isSuccess) {
              setState(() => status = result.fieldErrors.toString());
            }
          },
          child: Text(status),
        ),
      ],
    );
  }
}

/// Example 2 — an async-validation form (username availability).
class _AsyncForm extends StatefulWidget {
  const _AsyncForm({required this.isTaken});

  final Future<bool> Function(String username) isTaken;

  @override
  State<_AsyncForm> createState() => _AsyncFormState();
}

class _AsyncFormState extends State<_AsyncForm> {
  final username = Cell.state<String>(initial: '');
  late final form = CellFormController()
    ..aggregate(
      'username',
      username.cell,
      asyncValidator: (v) async {
        final value = v ?? '';
        if (value.isEmpty) return 'Username required';
        if (await widget.isTaken(value)) return 'Username taken';
        return null;
      },
    );

  String status = 'idle';

  @override
  void dispose() {
    form.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        CellTextField(cell: username.cell),
        CellValueBuilder<bool>(
          cell: form.isValid,
          builder: (_, valid) => Text('valid:${valid ?? false}'),
        ),
        TextButton(
          onPressed: () async {
            final result = await form.submit(
              onValid: () async => setState(() => status = 'saved'),
            );
            if (!result.isSuccess) {
              setState(() => status = result.fieldErrors.toString());
            }
          },
          child: Text(status),
        ),
      ],
    );
  }
}

/// Example 3 — a nested CellScope form: two scopes, two controllers, no
/// cross-talk.
class _NestedForm extends StatelessWidget {
  const _NestedForm();

  @override
  Widget build(BuildContext context) {
    final outerName = Cell.state<String>(initial: '');
    final innerName = Cell.state<String>(initial: '');
    final outerForm = CellFormController()
      ..aggregate('outer', outerName.cell,
          validator: (v) => (v?.isEmpty ?? true) ? 'Outer required' : null);
    final innerForm = CellFormController()
      ..aggregate('inner', innerName.cell,
          validator: (v) => (v?.isEmpty ?? true) ? 'Inner required' : null);

    return CellScope(
      cells: {
        #outerName: outerName.cell,
        #outerForm: outerForm.values,
      },
      child: CellScope(
        cells: {
          #innerName: innerName.cell,
          #innerForm: innerForm.values,
        },
        child: Column(
          children: [
            CellTextField(cell: outerName.cell),
            CellTextField(cell: innerName.cell),
            CellValueBuilder<bool>(
              cell: outerForm.isValid,
              builder: (_, valid) => Text('outer:${valid ?? false}'),
            ),
            CellValueBuilder<bool>(
              cell: innerForm.isValid,
              builder: (_, valid) => Text('inner:${valid ?? false}'),
            ),
          ],
        ),
      ),
    );
  }
}

Widget _wrap(Widget child) => MaterialApp(home: Scaffold(body: child));

void main() {
  testWidgets('example 1: simple form validates and submits', (tester) async {
    await tester.pumpWidget(_wrap(const _SimpleForm()));
    await tester.pump(); // the controller's initial validation settles
    expect(find.text('valid:false'), findsOneWidget);

    await tester.enterText(find.byType(TextField).at(0), 'ada');
    await tester.enterText(find.byType(TextField).at(1), 'ada@example.com');
    await tester.pump();
    expect(find.text('valid:true'), findsOneWidget);

    await tester.tap(find.text('idle'));
    await tester.pump();
    expect(find.text('saved'), findsOneWidget);
  });

  testWidgets('example 1: submit gated while invalid', (tester) async {
    await tester.pumpWidget(_wrap(const _SimpleForm()));
    await tester.tap(find.text('idle'));
    await tester.pump();
    expect(find.text('{name: Name required, email: Bad email}'), findsOneWidget);
  });

  testWidgets('example 2: async availability check passes and fails', (
    tester,
  ) async {
    await tester.pumpWidget(
      _wrap(_AsyncForm(isTaken: (u) async => u == 'taken')),
    );

    await tester.enterText(find.byType(TextField), 'ada');
    await tester.pumpAndSettle();
    expect(find.text('valid:true'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'taken');
    await tester.pumpAndSettle();
    await tester.pump(); // the controller's initial validation settles
    expect(find.text('valid:false'), findsOneWidget);

    await tester.tap(find.text('idle'));
    await tester.pumpAndSettle();
    expect(find.text('{username: Username taken}'), findsOneWidget);
  });

  testWidgets('example 2: stale async result is discarded mid-flight', (
    tester,
  ) async {
    final completers = <String, Completer<bool>>{};
    await tester.pumpWidget(
      _wrap(
        _AsyncForm(
          isTaken: (u) {
            completers[u] = Completer<bool>();
            return completers[u]!.future;
          },
        ),
      ),
    );

    // Start a slow availability check for 'ada'…
    await tester.enterText(find.byType(TextField), 'ada');
    await tester.pump();
    expect(completers['ada'], isNotNull);

    // …then change the value mid-flight.
    await tester.enterText(find.byType(TextField), 'ada2');
    await tester.pump();
    expect(completers['ada2'], isNotNull);

    // The stale 'ada' failure must be discarded.
    completers['ada']!.complete(true);
    await tester.pump();
    expect(find.text('valid:false'), findsNothing,
        reason: 'stale async result must not invalidate the form');

    completers['ada2']!.complete(false);
    await tester.pumpAndSettle();
    expect(find.text('valid:true'), findsOneWidget);
  });

  testWidgets('example 3: nested CellScope forms stay isolated', (
    tester,
  ) async {
    await tester.pumpWidget(_wrap(const _NestedForm()));
    await tester.pump(); // the controllers' initial validation settles
    expect(find.text('outer:false'), findsOneWidget);
    expect(find.text('inner:false'), findsOneWidget);

    await tester.enterText(find.byType(TextField).at(0), 'outer-value');
    await tester.pump();
    expect(find.text('outer:true'), findsOneWidget);
    expect(find.text('inner:false'), findsOneWidget,
        reason: 'outer scope must not affect the inner controller');

    await tester.enterText(find.byType(TextField).at(1), 'inner-value');
    await tester.pump();
    expect(find.text('outer:true'), findsOneWidget);
    expect(find.text('inner:true'), findsOneWidget);
  });

  testWidgets(
    'CellFormField renders controller error pulses through the unified '
    'error path',
    (tester) async {
      final value = Cell.state<String>(initial: '');
      final controller = CellFormController();
      await tester.pumpWidget(
        _wrap(
          Form(
            child: CellFormField<String>(
              cell: value.cell,
              controller: controller,
              name: 'field',
              builder: (state) => TextField(
                onChanged: state.didChange,
                decoration: InputDecoration(errorText: state.errorText),
              ),
            ),
          ),
        ),
      );

      // Register an async validator through the controller (merge keeps
      // it when the field re-registers on mount).
      controller.aggregate(
        'field',
        value.cell,
        asyncValidator: (v) async =>
            (v?.isEmpty ?? true) ? 'Async required' : null,
      );
      await tester.pumpAndSettle();

      // The controller's error pulse (type: 'error', payload: message)
      // becomes the FormField error text.
      expect(find.text('Async required'), findsOneWidget);

      value.update('ok');
      await tester.pumpAndSettle();
      expect(find.text('Async required'), findsNothing);
    },
  );
}
