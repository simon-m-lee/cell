// Copyright (c) 2025-Present Lee Man Hoi Simon. See the AUTHORS file
// for details. Use of this source code is governed by a MIT or
// Apache-2.0 license that can be found in the LICENSE file.
//
// SPDX-License-Identifier: MIT OR Apache-2.0

import 'package:cell/cell.dart';

import '../catalog/catalog_ids.dart';
import '../registry/cell_registry.dart';
import 'mitose_cell_kind.dart';
import 'mitose_surface_plan.dart';

/// The v1.0 basic catalog id, carried by the generated `Column` root.
const String _basicCatalogId =
    'https://a2ui.org/specification/v1_0/catalogs/basic/catalog.json';

/// The six built-in component names, in catalog order.
const List<String> _builtIns = <String>[
  'CellValue',
  'CellText',
  'CellButton',
  'CellTextField',
  'CellList',
  'CellAsync',
];

/// Emitters that turn a [MitoseSurfacePlan] into the three Mitose
/// presentation artifacts: A2UI messages, catalog markdown, and a
/// presentation library.
///
/// The plan is data only — these emitters never create cells and never
/// contain policy. Cell ids must already exist in the WalkThrough.
final class MitoseA2ui {
  /// Registers [cells] by id. Does not create cells.
  ///
  /// Registry id rules apply: empty or whitespace ids throw
  /// [ArgumentError]. Duplicate keys are impossible in a [Map]; the
  /// caller owns the cells.
  static CellRegistry registryFrom(Map<String, Cell> cells) {
    final CellRegistry registry = CellRegistry();
    for (final MapEntry<String, Cell> entry in cells.entries) {
      registry.register(entry.key, entry.value);
    }
    return registry;
  }

  /// Builds `createSurface` + `updateComponents` for [plan].
  ///
  /// The surface names `kMitosisCatalogId`; a basic-catalog `Column`
  /// root (with the v1.0 `@catalogId` key) holds the components in plan
  /// order. All `cellId` values are plan literals. Throws
  /// [ArgumentError] for the id and kind mismatches listed in the
  /// `HowTo-Mitose-A2ui.md` guide.
  static List<Map<String, Object?>> messagesFor(MitoseSurfacePlan plan) {
    _checkId(plan.stem, 'stem');
    _checkId(plan.surfaceId, 'surfaceId');
    for (final MitoseCellRef cell in plan.cells) {
      _checkId(cell.id, 'cell id');
    }
    final Map<String, MitoseCellKind> kinds = <String, MitoseCellKind>{
      for (final MitoseCellRef cell in plan.cells) cell.id: cell.kind,
    };
    final Set<String> seen = <String>{};
    final List<Map<String, Object?>> rows = <Map<String, Object?>>[];
    for (final MitoseComponentSpec spec in plan.components) {
      _checkId(spec.id, 'component id');
      _checkId(spec.cellId, 'cellId');
      if (!_builtIns.contains(spec.component)) {
        throw ArgumentError.value(
          spec.component,
          'component',
          'must be one of the six built-in mitosis components',
        );
      }
      if (!seen.add(spec.id)) {
        throw ArgumentError.value(
          spec.id,
          'component id',
          'duplicate component id in the plan',
        );
      }
      final MitoseCellKind? kind = kinds[spec.cellId];
      if (kind == null) {
        throw ArgumentError.value(
          spec.cellId,
          'cellId',
          'component references a cell the plan does not list',
        );
      }
      _checkKind(spec, kind);
      rows.add(<String, Object?>{
        'id': spec.id,
        'component': spec.component,
        'cellId': spec.cellId,
        if (spec.field != null) 'field': spec.field,
        if (spec.titleField != null) 'titleField': spec.titleField,
        if (spec.subtitleField != null) 'subtitleField': spec.subtitleField,
        if (spec.label != null) 'label': spec.label,
        if (spec.payload != null) 'payload': spec.payload,
        if (spec.prefix != null) 'prefix': spec.prefix,
        if (spec.suffix != null) 'suffix': spec.suffix,
        if (spec.empty != null) 'empty': spec.empty,
      });
    }
    return <Map<String, Object?>>[
      <String, Object?>{
        'version': '1.0',
        'createSurface': <String, Object?>{
          'surfaceId': plan.surfaceId,
          'catalogId': kMitosisCatalogId,
        },
      },
      <String, Object?>{
        'version': '1.0',
        'updateComponents': <String, Object?>{
          'surfaceId': plan.surfaceId,
          'components': <Object?>[
            <String, Object?>{
              'id': 'root',
              'component': 'Column',
              '@catalogId': _basicCatalogId,
              'children': <Object?>[
                for (final MitoseComponentSpec spec in plan.components) spec.id,
              ],
            },
            ...rows,
          ],
        },
      },
    ];
  }

  /// Body of `<stem>-A2UI-CATALOG.md`.
  ///
  /// Four sections: identity, the component table, the cells used, and
  /// — only when [blocked] is non-empty — the Blocked heading with one
  /// line per entry. No policy prose is invented here.
  static String catalogMarkdown(
    MitoseSurfacePlan plan, {
    List<String> blocked = const [],
  }) {
    final StringBuffer out = StringBuffer();
    out.writeln('# ${plan.stem} — A2UI catalog');
    out.writeln();
    out.writeln('- Stem: `${plan.stem}`');
    out.writeln('- Surface id: `${plan.surfaceId}`');
    out.writeln('- Catalog id: `$kMitosisCatalogId`');
    out.writeln();
    out.writeln('## Components');
    out.writeln();
    out.writeln('| BRD | Component id | Component | Cell id | Extra props |');
    out.writeln('|---|---|---|---|---|');
    for (final MitoseComponentSpec spec in plan.components) {
      final List<String> extra = <String>[
        if (spec.field != null) 'field=${spec.field}',
        if (spec.titleField != null) 'titleField=${spec.titleField}',
        if (spec.subtitleField != null) 'subtitleField=${spec.subtitleField}',
        if (spec.label != null) 'label=${spec.label}',
        if (spec.payload != null) 'payload=${spec.payload}',
        if (spec.prefix != null) 'prefix=${spec.prefix}',
        if (spec.suffix != null) 'suffix=${spec.suffix}',
        if (spec.empty != null) 'empty=${spec.empty}',
      ];
      out.writeln(
        '| ${spec.requirementId ?? '—'} | ${spec.id} | ${spec.component} | '
        '${spec.cellId} | ${extra.isEmpty ? '—' : extra.join(', ')} |',
      );
    }
    out.writeln();
    out.writeln('## Cells');
    out.writeln();
    out.writeln('| Cell id | Kind |');
    out.writeln('|---|---|');
    for (final MitoseCellRef cell in plan.cells) {
      out.writeln('| ${cell.id} | ${cell.kind.name} |');
    }
    if (blocked.isNotEmpty) {
      out.writeln();
      out.writeln('## Blocked');
      out.writeln();
      for (final String line in blocked) {
        out.writeln('- $line');
      }
    }
    return out.toString().trimRight();
  }

  /// Body of `<stem>-a2ui_surface.dart`.
  ///
  /// The generated library imports `cell_flutter_a2ui`, defines
  /// `<stem>SurfaceMessages()` and `<stem>Processor(CellRegistry)`, and
  /// contains no `main`, no cell construction, and no policy.
  static String surfaceLibrary(MitoseSurfacePlan plan) {
    final String identifier = _camelize(plan.stem);
    final List<Map<String, Object?>> messages = messagesFor(plan);
    final StringBuffer out = StringBuffer();
    out.writeln(
      '// Generated by cell_flutter_a2ui '
      'MitoseA2ui.surfaceLibrary. Do not edit by hand.',
    );
    out.writeln('// Presentation wiring only: no policy calls.');
    out.writeln("import 'package:cell_flutter_a2ui/cell_flutter_a2ui.dart';");
    out.writeln();
    out.writeln('/// A2UI messages for the `${plan.stem}` surface.');
    out.writeln('List<Map<String, Object?>> ${identifier}SurfaceMessages() =>');
    out.writeln('    <Map<String, Object?>>[');
    for (final Map<String, Object?> message in messages) {
      out.writeln('      ${_dartLiteral(message)},');
    }
    out.writeln('    ];');
    out.writeln();
    out.writeln(
      '/// A processor for the `${plan.stem}` surface against '
      '[registry].',
    );
    out.writeln(
      'MitosisMessageProcessor ${identifier}Processor('
      'CellRegistry registry) =>',
    );
    out.writeln('    MitosisMessageProcessor(registry: registry);');
    return out.toString();
  }

  static void _checkId(String value, String name) {
    if (value.isEmpty) {
      throw ArgumentError.value(value, name, 'must be non-empty');
    }
    if (value.contains(RegExp(r'\s'))) {
      throw ArgumentError.value(value, name, 'must not contain whitespace');
    }
  }

  static void _checkKind(MitoseComponentSpec spec, MitoseCellKind kind) {
    final String component = spec.component;
    switch (component) {
      case 'CellButton':
        if (kind != MitoseCellKind.ingress) {
          throw ArgumentError.value(
            spec.cellId,
            'cellId',
            'CellButton requires an ingress cell',
          );
        }
      case 'CellTextField':
        if (kind != MitoseCellKind.value) {
          throw ArgumentError.value(
            spec.cellId,
            'cellId',
            'CellTextField requires a value cell',
          );
        }
      case 'CellList':
        if (kind != MitoseCellKind.tissueList) {
          throw ArgumentError.value(
            spec.cellId,
            'cellId',
            'CellList requires a tissueList cell',
          );
        }
      case 'CellAsync':
        if (kind != MitoseCellKind.asyncValue) {
          throw ArgumentError.value(
            spec.cellId,
            'cellId',
            'CellAsync requires an asyncValue cell',
          );
        }
      case 'CellValue':
      case 'CellText':
        if (kind == MitoseCellKind.ingress ||
            kind == MitoseCellKind.tissueList) {
          throw ArgumentError.value(
            spec.cellId,
            'cellId',
            '$component cannot display an ${kind.name} cell',
          );
        }
    }
    if (spec.field != null &&
        component != 'CellValue' &&
        component != 'CellText') {
      throw ArgumentError.value(
        spec.field,
        'field',
        'field is only valid on CellValue and CellText',
      );
    }
    if (spec.payload != null && component != 'CellButton') {
      throw ArgumentError.value(
        spec.payload,
        'payload',
        'payload is only valid on CellButton',
      );
    }
  }

  static String _camelize(String stem) {
    final List<String> words = stem
        .split(RegExp('[^a-zA-Z0-9]+'))
        .where((String word) => word.isNotEmpty)
        .toList();
    if (words.isEmpty) {
      throw ArgumentError.value(
        stem,
        'stem',
        'does not produce a legal Dart identifier',
      );
    }
    final StringBuffer out = StringBuffer();
    out.write(words.first.toLowerCase());
    for (final String word in words.skip(1)) {
      out.write(word[0].toUpperCase());
      out.write(word.substring(1).toLowerCase());
    }
    final String identifier = out.toString();
    if (!RegExp(r'^[a-zA-Z][a-zA-Z0-9]*$').hasMatch(identifier)) {
      throw ArgumentError.value(
        stem,
        'stem',
        'does not produce a legal Dart identifier',
      );
    }
    return identifier;
  }

  static String _dartLiteral(Object? value) {
    if (value == null) {
      return 'null';
    }
    if (value is String) {
      return "'${value.replaceAll('\\', r'\\').replaceAll("'", r"\'")}'";
    }
    if (value is num || value is bool) {
      return '$value';
    }
    if (value is Map<String, Object?>) {
      final StringBuffer out = StringBuffer('<String, Object?>{');
      for (final MapEntry<String, Object?> entry in value.entries) {
        out.write("'${_escape(entry.key)}': ${_dartLiteral(entry.value)}, ");
      }
      out.write('}');
      return out.toString();
    }
    if (value is List<Object?>) {
      return '<Object?>[${value.map(_dartLiteral).join(', ')}]';
    }
    throw ArgumentError.value(
      value,
      'value',
      'cannot be emitted as a Dart literal',
    );
  }

  static String _escape(String value) =>
      value.replaceAll('\\', r'\\').replaceAll("'", r"\'");
}
