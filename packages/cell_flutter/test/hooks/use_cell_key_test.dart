// Copyright (c) 2025-Present Lee Man Hoi Simon. See the AUTHORS file
// for details. Use of this source code is governed by a MIT or
// Apache-2.0 license that can be found in the LICENSE file.
//
// SPDX-License-Identifier: MIT OR Apache-2.0

// RFC-002 escape hatch: useCellKey keys the enclosing HookBuilder so the
// FULL hook state resets when the identity changes — not just the
// cell-binding hooks' own state.

import 'package:cell_flutter/hooks.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// Wraps a [HookBuilder] keyed by [useCellKey] on a swappable cell —
/// the documented full-reset idiom, expressed in the parent's build.
class _KeyedResults extends StatelessWidget {
  const _KeyedResults({required this.cell});

  final ValueCell<int> cell;

  @override
  Widget build(BuildContext context) {
    return HookBuilder(
      key: useCellKey(cell),
      builder: (_) {
        final controller = useTextEditingController(
          text: 'cell:${useCellValue(cell) ?? 0}',
        );
        return Text('t:${controller.text}');
      },
    );
  }
}

void main() {
  testWidgets('returns a stable ValueKey for the same identity', (
    tester,
  ) async {
    Key? first;
    Key? second;
    final cell = Cell.state<int>(initial: 1).cell;

    Widget probe(void Function() capture) => HookBuilder(
      builder: (_) {
        capture();
        return const SizedBox.shrink();
      },
    );

    await tester.pumpWidget(
      probe(() {
        first = useCellKey(cell);
      }),
    );
    await tester.pumpWidget(
      probe(() {
        second = useCellKey(cell);
      }),
    );

    expect(first, second, reason: 'same identity → same key');
    expect(first, isA<ValueKey<Object>>());
  });

  testWidgets('keying the HookBuilder resets unrelated hook state', (
    tester,
  ) async {
    final source = ValueNotifier<ValueCell<int>>(
      Cell.state<int>(initial: 1).cell,
    );
    addTearDown(source.dispose);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ValueListenableBuilder<ValueCell<int>>(
            valueListenable: source,
            builder: (_, cell, __) => _KeyedResults(cell: cell),
          ),
        ),
      ),
    );
    expect(find.text('t:cell:1'), findsOneWidget);

    // The cell swap changes the HookBuilder's key: the whole hook state
    // (including the text controller seeded from the old cell) resets.
    source.value = Cell.state<int>(initial: 2).cell;
    await tester.pump();

    expect(find.text('t:cell:2'), findsOneWidget);
    expect(find.text('t:cell:1'), findsNothing);
  });

  testWidgets('different identities produce different keys', (tester) async {
    final keys = <Key>[];
    final a = Cell.state<int>(initial: 1).cell;
    final b = Cell.state<int>(initial: 2).cell;

    await tester.pumpWidget(
      HookBuilder(
        builder: (_) {
          keys
            ..add(useCellKey(a))
            ..add(useCellKey(b))
            ..add(useCellKey('name'));
          return const SizedBox.shrink();
        },
      ),
    );

    expect(keys.toSet(), hasLength(3));
  });
}
