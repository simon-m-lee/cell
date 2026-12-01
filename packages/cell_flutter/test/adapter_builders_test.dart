// Copyright (c) 2025-Present Lee Man Hoi Simon. See the AUTHORS file
// for details. Use of this source code is governed by a MIT or
// Apache-2.0 license that can be found in the LICENSE file.
//
// SPDX-License-Identifier: MIT OR Apache-2.0

// Deliverable 2.3 — CellAnimatedBuilder + CellStreamBuilder.

import 'package:cell_flutter/testing.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Widget _wrap(Widget child) => MaterialApp(home: Scaffold(body: child));

void main() {
  group('CellStreamBuilder', () {
    testWidgets('renders data pulses as AsyncSnapshot data', (tester) async {
      final ingress = Cell.ingress<int>();
      AsyncSnapshot<int>? captured;
      await tester.pumpWidget(
        _wrap(
          CellStreamBuilder<int>(
            cell: ingress.cell,
            builder: (_, snapshot) {
              captured = snapshot;
              return Text('v:${snapshot.data ?? 'none'}');
            },
          ),
        ),
      );
      expect(captured!.connectionState, ConnectionState.none);

      ingress.emit(7);
      await tester.pump();
      expect(find.text('v:7'), findsOneWidget);
      expect(captured!.connectionState, ConnectionState.active);
      expect(captured!.hasData, isTrue);
    });

    testWidgets('renders error pulses as AsyncSnapshot errors', (
      tester,
    ) async {
      final cell = Cell.fromStream<int>(
        Stream<int>.error(StateError('boom')),
        journal: RecordingJournal(),
      );
      AsyncSnapshot<int>? captured;
      await tester.pumpWidget(
        _wrap(
          CellStreamBuilder<int>(
            cell: cell,
            builder: (_, snapshot) {
              captured = snapshot;
              return Text('err:${snapshot.hasError}');
            },
          ),
        ),
      );

      await tester.pump(const Duration(milliseconds: 10));
      expect(find.text('err:true'), findsOneWidget);
      expect(captured!.error, isA<StateError>());
    });

    testWidgets('seeds initialData before the first pulse', (tester) async {
      final ingress = Cell.ingress<int>();
      await tester.pumpWidget(
        _wrap(
          CellStreamBuilder<int>(
            cell: ingress.cell,
            initialData: 5,
            builder: (_, snapshot) => Text('v:${snapshot.data}'),
          ),
        ),
      );
      expect(find.text('v:5'), findsOneWidget);
    });

    testWidgets('seeds the retained pulse of an already-emitted cell', (
      tester,
    ) async {
      final state = Cell.state<int>(initial: 42);
      await tester.pumpWidget(
        _wrap(
          CellStreamBuilder<int>(
            cell: state.cell,
            builder: (_, snapshot) => Text('v:${snapshot.data}'),
          ),
        ),
      );
      await tester.pump();
      expect(find.text('v:42'), findsOneWidget);
    });

    testWidgets('disposes the egress on unmount (leak test)', (tester) async {
      final ingress = Cell.ingress<int>();
      final recorder = ingress.cell.recordPulses();
      addTearDown(recorder.stop);

      await tester.pumpWidget(
        _wrap(
          CellStreamBuilder<int>(
            cell: ingress.cell,
            builder: (_, snapshot) => Text('v:${snapshot.data}'),
          ),
        ),
      );
      ingress.emit(1);
      await tester.pump();
      final countBeforeUnmount = recorder.payloads.length;

      await tester.pumpWidget(const SizedBox.shrink());
      ingress.emit(2);
      await tester.pump();

      // The widget's egress is gone; only the recorder observes now.
      expect(recorder.payloads.length, countBeforeUnmount + 1);
      expect(find.text('v:2'), findsNothing);
    });

    testWidgets('rebinds on cell swap', (tester) async {
      final a = Cell.ingress<int>();
      final b = Cell.ingress<int>();
      final source = ValueNotifier<Cell>(a.cell);
      addTearDown(source.dispose);

      await tester.pumpWidget(
        _wrap(
          ValueListenableBuilder<Cell>(
            valueListenable: source,
            builder: (_, cell, __) => CellStreamBuilder<int>(
              cell: cell,
              builder: (_, snapshot) => Text('v:${snapshot.data}'),
            ),
          ),
        ),
      );

      a.emit(1);
      await tester.pump();
      expect(find.text('v:1'), findsOneWidget);

      source.value = b.cell;
      await tester.pump();
      b.emit(2);
      await tester.pump();
      await tester.pump(); // async stream delivery needs one more turn
      expect(find.text('v:2'), findsOneWidget);

      a.emit(99);
      await tester.pump();
      expect(find.text('v:2'), findsOneWidget,
          reason: 'old cell must not affect after swap');
    });

    testWidgets('type mismatch becomes an error snapshot', (tester) async {
      final ingress = Cell.ingress<Object>();
      await tester.pumpWidget(
        _wrap(
          CellStreamBuilder<int>(
            cell: ingress.cell,
            builder: (_, snapshot) => Text('err:${snapshot.hasError}'),
          ),
        ),
      );
      ingress.emit('not-an-int');
      await tester.pump();
      expect(find.text('err:true'), findsOneWidget);
    });

    testWidgets('does not alter existing widgets (regression)', (
      tester,
    ) async {
      final state = Cell.state<int>(initial: 3);
      await tester.pumpWidget(
        _wrap(
          Column(
            children: [
              CellBuilder<int>(cell: state.cell, builder: (_, v) => Text('$v')),
              CellStreamBuilder<int>(
                cell: state.cell,
                builder: (_, snapshot) => Text('s:${snapshot.data}'),
              ),
            ],
          ),
        ),
      );
      state.update(4);
      await tester.pump();
      expect(find.text('4'), findsOneWidget);
      expect(find.text('s:4'), findsOneWidget);
    });
  });

  group('CellAnimatedBuilder', () {
    testWidgets('mirrors numeric pulses into the animation', (tester) async {
      final state = Cell.state<double>(initial: 0.0);
      double? seen;
      await tester.pumpWidget(
        _wrap(
          CellAnimatedBuilder(
            cell: state.cell,
            builder: (_, animation, child) {
              seen = animation.value;
              return Text('${animation.value}');
            },
          ),
        ),
      );
      expect(find.text('0.0'), findsOneWidget);

      state.update(0.5);
      await tester.pump();
      expect(find.text('0.5'), findsOneWidget);
      expect(seen, 0.5);
    });

    testWidgets('passes the child through like AnimatedBuilder', (
      tester,
    ) async {
      final state = Cell.state<double>(initial: 0.0);
      await tester.pumpWidget(
        _wrap(
          CellAnimatedBuilder(
            cell: state.cell,
            builder: (_, animation, child) =>
                FadeTransition(opacity: animation, child: child),
            child: const Text('child'),
          ),
        ),
      );
      expect(find.text('child'), findsOneWidget);
    });

    testWidgets('uses initialValue before the first pulse', (tester) async {
      final ingress = Cell.ingress<double>();
      await tester.pumpWidget(
        _wrap(
          CellAnimatedBuilder(
            cell: ingress.cell,
            initialValue: 0.25,
            builder: (_, animation, child) => Text('${animation.value}'),
          ),
        ),
      );
      expect(find.text('0.25'), findsOneWidget);
    });

    testWidgets('ignores non-numeric payloads', (tester) async {
      final ingress = Cell.ingress<Object>();
      await tester.pumpWidget(
        _wrap(
          CellAnimatedBuilder(
            cell: ingress.cell,
            initialValue: 0.5,
            builder: (_, animation, child) => Text('${animation.value}'),
          ),
        ),
      );
      ingress.emit('nope');
      await tester.pump();
      expect(find.text('0.5'), findsOneWidget);
    });

    testWidgets('rebuilds on every distinct numeric pulse', (tester) async {
      final ingress = Cell.ingress<double>();
      var builds = 0;
      await tester.pumpWidget(
        _wrap(
          CellAnimatedBuilder(
            cell: ingress.cell,
            builder: (_, animation, child) {
              builds++;
              return Text('${animation.value}');
            },
          ),
        ),
      );
      final afterMount = builds;

      ingress.emit(0.1);
      await tester.pump();
      ingress.emit(0.2);
      await tester.pump();
      ingress.emit(0.3);
      await tester.pump();

      expect(builds - afterMount, 3);
      expect(find.text('0.3'), findsOneWidget);
    });

    testWidgets('stops the egress on unmount (leak test)', (tester) async {
      final ingress = Cell.ingress<double>();
      final recorder = ingress.cell.recordPulses();
      addTearDown(recorder.stop);

      await tester.pumpWidget(
        _wrap(
          CellAnimatedBuilder(
            cell: ingress.cell,
            builder: (_, animation, child) => Text('${animation.value}'),
          ),
        ),
      );
      ingress.emit(0.5);
      await tester.pump();
      final countBeforeUnmount = recorder.payloads.length;

      await tester.pumpWidget(const SizedBox.shrink());
      ingress.emit(0.9);
      await tester.pump();

      expect(recorder.payloads.length, countBeforeUnmount + 1);
    });

    testWidgets('rebinds on cell swap', (tester) async {
      final a = Cell.state<double>(initial: 0.0);
      final b = Cell.state<double>(initial: 1.0);
      final source = ValueNotifier<ValueCell<double>>(a.cell);
      addTearDown(source.dispose);

      await tester.pumpWidget(
        _wrap(
          ValueListenableBuilder<ValueCell<double>>(
            valueListenable: source,
            builder: (_, cell, __) => CellAnimatedBuilder(
              cell: cell,
              builder: (_, animation, child) => Text('${animation.value}'),
            ),
          ),
        ),
      );
      expect(find.text('0.0'), findsOneWidget);

      source.value = b.cell;
      await tester.pump();
      // The swap resets the mirrored animation to initialValue (the
      // controller-reset contract); b's own value arrives on its pulses.
      expect(find.text('0.0'), findsOneWidget);

      b.update(1.5);
      await tester.pump();
      expect(find.text('1.5'), findsOneWidget);
    });

    testWidgets('works with a plain Cell<double> source', (tester) async {
      final ingress = Cell.ingress<double>();
      await tester.pumpWidget(
        _wrap(
          CellAnimatedBuilder(
            cell: ingress.cell,
            builder: (_, animation, child) => Text('${animation.value}'),
          ),
        ),
      );
      ingress.emit(2.5);
      await tester.pump();
      expect(find.text('2.5'), findsOneWidget);
    });
  });
}
