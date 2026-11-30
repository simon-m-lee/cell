// Copyright (c) 2025-Present Lee Man Hoi Simon. See the AUTHORS file
// for details. Use of this source code is governed by a MIT or
// Apache-2.0 license that can be found in the LICENSE file.
//
// SPDX-License-Identifier: MIT OR Apache-2.0

import 'package:advanced_bindings/main.dart' as app;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('field, list, async, and the adapter work together', (
    tester,
  ) async {
    app.main();
    await tester.pump();
    await tester.pump();

    // The field component and the basic Text bound to the pushed model
    // path show the same name: the adapter ran.
    expect(find.text('Simon'), findsNWidgets(2));
    expect(find.text('One'), findsOneWidget);
    expect(find.text('Two'), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);

    // App buttons outside the surface drive the tissue and the async
    // cell across the catalog.
    await tester.tap(find.text('Add bag'));
    await tester.pump();
    expect(find.text('Bag 3'), findsOneWidget);

    await tester.tap(find.text('Complete quote'));
    await tester.pump();
    await tester.pump();
    expect(find.text('quote!'), findsOneWidget);
  });
}
