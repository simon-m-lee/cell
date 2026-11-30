// Copyright (c) 2025-Present Lee Man Hoi Simon. See the AUTHORS file
// for details. Use of this source code is governed by a MIT or
// Apache-2.0 license that can be found in the LICENSE file.
//
// SPDX-License-Identifier: MIT OR Apache-2.0

import 'package:a2ui_core/a2ui_core.dart' show A2uiProtocolVersion;
import 'package:a2ui_flutter/a2ui_flutter.dart';

import '../registry/cell_registry.dart';
import 'catalog_ids.dart';
import 'components/cell_async.dart';
import 'components/cell_button.dart';
import 'components/cell_list.dart';
import 'components/cell_text.dart';
import 'components/cell_text_field.dart';
import 'components/cell_value.dart';
import 'instructions.dart';

/// The registry and the A2UI catalog that closes over it.
///
/// Pass [catalog] to `MessageProcessor`. Keep [registry] for the
/// component factories. Both fields are final.
final class MitosisCatalogBinding {
  /// Creates a binding from [registry] and [catalog].
  const MitosisCatalogBinding({required this.registry, required this.catalog});

  /// The cells the catalog's component builders look up.
  final CellRegistry registry;

  /// The A2UI catalog bound to [registry].
  final CatalogImplementation catalog;
}

/// Builds a v1.0 catalog bound to [registry].
///
/// The catalog always contains the built-in components, in this order:
/// `CellValue`, `CellText`, `CellButton`, `CellTextField`, `CellList`,
/// `CellAsync`. [extra] is appended as-is after them and is never
/// mutated. The basic catalog's functions are intentionally not
/// duplicated here: the app registers `basicCatalog()` beside this one.
/// [instructions] defaults to [kMitosisCatalogInstructions].
MitosisCatalogBinding mitosisCatalog({
  required CellRegistry registry,
  String id = kMitosisCatalogId,
  List<ComponentImplementation> extra = const [],
  String? instructions,
}) {
  if (id.isEmpty) {
    throw ArgumentError.value(id, 'id', 'id must be non-empty');
  }
  final CatalogImplementation catalog = CatalogImplementation(
    id: id,
    components: <ComponentImplementation>[
      cellValueComponent(registry),
      cellTextComponent(registry),
      cellButtonComponent(registry),
      cellTextFieldComponent(registry),
      cellListComponent(registry),
      cellAsyncComponent(registry),
      ...extra,
    ],
    protocolVersion: A2uiProtocolVersion.v1_0,
    instructions: instructions ?? kMitosisCatalogInstructions,
  );
  return MitosisCatalogBinding(registry: registry, catalog: catalog);
}
