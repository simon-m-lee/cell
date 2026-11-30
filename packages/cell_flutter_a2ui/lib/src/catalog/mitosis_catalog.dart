// Copyright (c) 2025-Present Lee Man Hoi Simon. See the AUTHORS file
// for details. Use of this source code is governed by a MIT or
// Apache-2.0 license that can be found in the LICENSE file.
//
// SPDX-License-Identifier: MIT OR Apache-2.0

import 'package:a2ui_flutter/a2ui_flutter.dart';

import '../registry/cell_registry.dart';
import 'catalog_ids.dart';

/// The registry and the A2UI catalog that closes over it.
///
/// Pass [catalog] to `MessageProcessor`. Keep [registry] for the
/// component factories added in later phases. Both fields are final.
final class MitosisCatalogBinding {
  /// Creates a binding from [registry] and [catalog].
  const MitosisCatalogBinding({
    required this.registry,
    required this.catalog,
  });

  /// The cells the catalog's component builders look up.
  final CellRegistry registry;

  /// The A2UI catalog bound to [registry].
  final CatalogImplementation catalog;
}

/// Builds an empty v1.0 catalog bound to [registry].
///
/// [extra] is appended as-is. 0.0.1 ships no built-in components, so the
/// default list is empty. [extra] exists so tests and Phase 1 can add
/// components without a second factory.
MitosisCatalogBinding mitosisCatalog({
  required CellRegistry registry,
  String id = kMitosisCatalogId,
  List<ComponentImplementation> extra = const [],
  String? instructions,
}) {
  throw UnimplementedError('arrives in Phase 0 T3');
}
