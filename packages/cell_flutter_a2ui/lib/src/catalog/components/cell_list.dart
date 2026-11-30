// Copyright (c) 2025-Present Lee Man Hoi Simon. See the AUTHORS file
// for details. Use of this source code is governed by a MIT or
// Apache-2.0 license that can be found in the LICENSE file.
//
// SPDX-License-Identifier: MIT OR Apache-2.0

import 'package:a2ui_flutter/a2ui_flutter.dart';
import 'package:cell_flutter/cell_flutter.dart';
import 'package:cell_tissue/cell_tissue.dart';
import 'package:flutter/material.dart';
import 'package:json_schema_builder/json_schema_builder.dart';

import '../../registry/cell_registry.dart';
import '../../registry/cell_registry_exception.dart';
import 'binding_error.dart';

/// The `CellList` component: one virtualized row per `TissueList`
/// element, rendered by `cell_flutter`'s [CellListView].
///
/// Rows are plain [ListTile]s — a title and an optional subtitle — not
/// nested A2UI components. Rows use index keys because the element type
/// is dynamic: reordering a tissue whose maps have no `id` field resets
/// row state. The viewport defaults to a maximum height of 240 logical
/// pixels; a bounded parent may shrink it further, which keeps the
/// scrollable legal inside a basic-catalog `Column` or `Row`.
///
/// A `TissueList` emits granular delta pulses (the changed element), not
/// whole-list snapshots, so the component bridges each delta to a full
/// snapshot through a single `Cell.observe` egress and feeds
/// [CellListView] a `ValueCell` mirror of the snapshot. No hand-rolled
/// `ListView.builder` subscription exists here.
ComponentImplementation cellListComponent(CellRegistry registry) {
  return ComponentImplementation(
    name: 'CellList',
    schema: Schema.fromMap(const <String, Object?>{
      'type': 'object',
      'properties': <String, Object?>{
        'component': <String, Object?>{'const': 'CellList'},
        'cellId': <String, Object?>{'type': 'string'},
        'titleField': <String, Object?>{'type': 'string'},
        'subtitleField': <String, Object?>{'type': 'string'},
      },
      'required': <Object?>['component', 'cellId'],
    }),
    allowedParents: const ['Column', 'Row', 'Card', 'List'],
    allowedChildren: const [],
    builder: (context, node, props, buildChild) {
      final String cellId = props.string('cellId') ?? '';
      final String? titleField = props.string('titleField');
      final String? subtitleField = props.string('subtitleField');
      final Cell cell;
      try {
        cell = registry.anyCell(cellId);
      } on CellNotFoundException {
        return CellBindingError(
          component: 'CellList',
          id: cellId,
          message: 'no cell',
        );
      }
      if (cell is! TissueList<Object?>) {
        return CellBindingError(
          component: 'CellList',
          id: cellId,
          message: 'expects a TissueList',
        );
      }
      return ConstrainedBox(
        constraints: const BoxConstraints(maxHeight: 240),
        child: _TissueSnapshotList(
          tissue: cell,
          titleField: titleField,
          subtitleField: subtitleField,
        ),
      );
    },
  );
}

/// Bridges a [TissueList]'s delta pulses to whole-list snapshots for
/// [CellListView].
class _TissueSnapshotList extends StatefulWidget {
  const _TissueSnapshotList({
    required this.tissue,
    required this.titleField,
    required this.subtitleField,
  });

  final TissueList<Object?> tissue;
  final String? titleField;
  final String? subtitleField;

  @override
  State<_TissueSnapshotList> createState() => _TissueSnapshotListState();
}

class _TissueSnapshotListState extends State<_TissueSnapshotList> {
  late ValueCell<List<Object?>> _snapshot;
  late EgressHandle<Pulse<Object?>> _observer;

  @override
  void initState() {
    super.initState();
    _snapshot = ValueCell<List<Object?>>(
      initial: List<Object?>.of(widget.tissue),
    );
    _observer = Cell.observe<Pulse<Object?>>(
      source: widget.tissue,
      effect: (Pulse<Object?> pulse) {
        _snapshot.value = List<Object?>.of(widget.tissue);
      },
    );
  }

  @override
  void didUpdateWidget(_TissueSnapshotList oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.tissue, widget.tissue)) {
      _observer.stop();
      _snapshot.value = List<Object?>.of(widget.tissue);
      _observer = Cell.observe<Pulse<Object?>>(
        source: widget.tissue,
        effect: (Pulse<Object?> pulse) {
          _snapshot.value = List<Object?>.of(widget.tissue);
        },
      );
    }
  }

  @override
  void dispose() {
    _observer.stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return CellListView<Object?>.builder(
      cell: _snapshot,
      itemBuilder: (BuildContext context, Object? item, int index) {
        final (String title, String? subtitle) = _rowTexts(
          item,
          widget.titleField,
          widget.subtitleField,
        );
        return ListTile(
          title: Text(title),
          subtitle: subtitle == null ? null : Text(subtitle),
        );
      },
    );
  }
}

(String, String?) _rowTexts(
  Object? item,
  String? titleField,
  String? subtitleField,
) {
  if (item == null) {
    return ('', null);
  }
  if (item is String || item is num || item is bool) {
    return ('$item', null);
  }
  if (item is Map) {
    final String title = titleField == null
        ? item.toString()
        : '${item[titleField] ?? ''}';
    final String? subtitle = subtitleField == null
        ? null
        : '${item[subtitleField] ?? ''}';
    return (title, subtitle);
  }
  return ('$item', null);
}
