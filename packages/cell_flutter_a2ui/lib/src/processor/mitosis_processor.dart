// Copyright (c) 2025-Present Lee Man Hoi Simon. See the AUTHORS file
// for details. Use of this source code is governed by a MIT or
// Apache-2.0 license that can be found in the LICENSE file.
//
// SPDX-License-Identifier: MIT OR Apache-2.0

import 'package:a2ui_core/a2ui_core.dart';
import 'package:a2ui_flutter/a2ui_flutter.dart';
import 'package:a2ui_flutter/basic_catalog.dart';

import '../catalog/mitosis_catalog.dart';
import '../registry/cell_registry.dart';

/// A [MessageProcessor] pre-wired with `basicCatalog()` followed by the
/// mitosis catalog, then any [extraCatalogs].
///
/// Catalog order matters and is deliberately not sorted: basic first,
/// mitosis second, extras last. This is the supported way to pair the
/// catalogs; callers who need the full `MessageProcessor` parameter list
/// construct one themselves and call `mitosisCatalog` directly.
final class MitosisMessageProcessor
    extends MessageProcessor<ComponentImplementation> {
  /// Creates a processor bound to [registry].
  ///
  /// [extraComponents] is appended to the mitosis catalog; [extraCatalogs]
  /// is appended after both built-in catalogs. [instructions] replaces the
  /// default [kMitosisCatalogInstructions] when given. [outboundListener]
  /// is forwarded to the `MessageProcessor` constructor.
  factory MitosisMessageProcessor({
    required CellRegistry registry,
    List<CatalogImplementation> extraCatalogs = const [],
    List<ComponentImplementation> extraComponents = const [],
    String? instructions,
    OutboundMessageListener? outboundListener,
  }) {
    final MitosisCatalogBinding binding = mitosisCatalog(
      registry: registry,
      extra: extraComponents,
      instructions: instructions,
    );
    return MitosisMessageProcessor._(
      binding: binding,
      catalogs: <CatalogImplementation>[
        basicCatalog(),
        binding.catalog,
        ...extraCatalogs,
      ],
      outboundListener: outboundListener,
    );
  }

  MitosisMessageProcessor._({
    required this.binding,
    required super.catalogs,
    super.outboundListener,
  });

  /// The mitosis catalog binding registered by this processor.
  final MitosisCatalogBinding binding;
}
