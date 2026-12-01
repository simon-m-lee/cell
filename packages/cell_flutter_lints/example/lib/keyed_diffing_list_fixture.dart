// Copyright (c) 2025-Present Lee Man Hoi Simon. See the AUTHORS file
// for details. Use of this source code is governed by a MIT or
// Apache-2.0 license that can be found in the LICENSE file.
//
// SPDX-License-Identifier: MIT OR Apache-2.0

// expect_lint fixtures for cell_keyed_diffing_list.
// The fixture builds cells inside build() on purpose (the list of
// per-item cells is the subject); only the custom-lint creation rule is
// suppressed so cell_keyed_diffing_list stays observable.
// ignore_for_file: unused_local_variable, cell_avoid_creation_in_build

import 'package:cell_flutter/cell_flutter.dart';
import 'package:flutter/material.dart';

class ListScreen extends StatelessWidget {
  const ListScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final users = Cell.state<List<ValueCell<String>>>(
      initial: <ValueCell<String>>[
        Cell.state<String>(initial: 'a').cell,
        Cell.state<String>(initial: 'b').cell,
      ],
    );
    // expect_lint: cell_keyed_diffing_list
    final naive = CellListView<ValueCell<String>>.builder(
      cell: users.cell,
      itemBuilder: (ctx, user, i) => CellBuilder<String>(
        cell: user,
        builder: (_, v) => Text('$v'),
      ),
    );
    // NOT a lint: plain (stateless) rows in a builder list.
    final strings = Cell.state<List<String>>(initial: ['a', 'b']);
    final plain = CellListView<String>.builder(
      cell: strings.cell,
      itemBuilder: (ctx, user, i) => Text(user),
    );
    // NOT a lint: diffed with per-item cells is the fix, not the problem.
    final diffed = CellListView<ValueCell<String>>.diffed(
      cell: users.cell,
      keyOf: (user) => user,
      itemBuilder: (ctx, user, i) => CellBuilder<String>(
        cell: user,
        builder: (_, v) => Text('$v'),
      ),
    );
    return Column(children: [naive, plain, diffed]);
  }
}
