// Copyright (c) 2025-Present Lee Man Hoi Simon. See the AUTHORS file
// for details. Use of this source code is governed by a MIT or
// Apache-2.0 license that can be found in the LICENSE file.
//
// SPDX-License-Identifier: MIT OR Apache-2.0

import 'mitose_cell_kind.dart';

/// One cell the WalkThrough already placed, referenced by a surface
/// component.
final class MitoseCellRef {
  /// Creates a reference to [id] of [kind].
  ///
  /// [id] is the WalkThrough name — a literal, non-empty, without
  /// whitespace. It is not a data binding.
  const MitoseCellRef({required this.id, required this.kind});

  /// The WalkThrough cell name.
  final String id;

  /// What shape the cell has.
  final MitoseCellKind kind;
}

/// One surface component row in a [MitoseSurfacePlan].
///
/// `component` is one of the six built-in mitosis components; the basic
/// catalog's `Column` is added by the emitter and must not be passed
/// here.
final class MitoseComponentSpec {
  /// Creates a component row.
  const MitoseComponentSpec({
    required this.id,
    required this.component,
    required this.cellId,
    this.field,
    this.titleField,
    this.subtitleField,
    this.label,
    this.payload,
    this.prefix,
    this.suffix,
    this.empty,
    this.requirementId,
  });

  /// Surface component id. Unique within the plan.
  final String id;

  /// The built-in component name.
  final String component;

  /// The registry cell id, from the plan's [MitoseSurfacePlan.cells].
  final String cellId;

  /// Literal map key, only on `CellValue` and `CellText`.
  final String? field;

  /// Literal map key, only on `CellList`.
  final String? titleField;

  /// Literal map key, only on `CellList`.
  final String? subtitleField;

  /// Display label, on `CellButton` (required) and `CellTextField`.
  final String? label;

  /// Literal string payload, only on `CellButton`.
  final String? payload;

  /// Display chrome, only on `CellText`.
  final String? prefix;

  /// Display chrome, only on `CellText`.
  final String? suffix;

  /// Empty fallback, on `CellText` and `CellAsync`.
  final String? empty;

  /// The BRD requirement id; written into the catalog markdown only,
  /// never into the messages.
  final String? requirementId;
}

/// Everything the emitter needs to write a Mitose surface: the stem, the
/// surface id, the cells the WalkThrough already placed, and the
/// component rows.
final class MitoseSurfacePlan {
  /// Creates a plan.
  const MitoseSurfacePlan({
    required this.stem,
    required this.surfaceId,
    required this.cells,
    required this.components,
  });

  /// The solution stem, e.g. `counter`.
  final String stem;

  /// The A2UI surface id.
  final String surfaceId;

  /// The cells the surface references. The plan never creates cells.
  final List<MitoseCellRef> cells;

  /// The component rows, in display order.
  final List<MitoseComponentSpec> components;
}
