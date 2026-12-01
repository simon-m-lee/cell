// Copyright (c) 2025-Present Lee Man Hoi Simon. See the AUTHORS file
// for details. Use of this source code is governed by a MIT or
// Apache-2.0 license that can be found in the LICENSE file.
//
// SPDX-License-Identifier: MIT OR Apache-2.0

// The hyphenated fixture name is fixed by the Mitose phase plan.
// ignore_for_file: file_names

import 'package:cell_flutter_a2ui/cell_flutter_a2ui.dart';

/// The plan for `test/mitose_fixture/counter-BRD.md`.
const MitoseSurfacePlan counterPlan = MitoseSurfacePlan(
  stem: 'counter',
  surfaceId: 'main',
  cells: <MitoseCellRef>[
    MitoseCellRef(id: 'counter', kind: MitoseCellKind.value),
    MitoseCellRef(id: 'commands', kind: MitoseCellKind.ingress),
  ],
  components: <MitoseComponentSpec>[
    MitoseComponentSpec(
      id: 'count',
      component: 'CellValue',
      cellId: 'counter',
      requirementId: 'R3',
    ),
    MitoseComponentSpec(
      id: 'inc',
      component: 'CellButton',
      cellId: 'commands',
      label: 'Increment',
      payload: 'increment',
      requirementId: 'R3',
    ),
  ],
);
