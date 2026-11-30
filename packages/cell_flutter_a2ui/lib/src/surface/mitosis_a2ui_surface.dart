// Copyright (c) 2025-Present Lee Man Hoi Simon. See the AUTHORS file
// for details. Use of this source code is governed by a MIT or
// Apache-2.0 license that can be found in the LICENSE file.
//
// SPDX-License-Identifier: MIT OR Apache-2.0

import 'package:a2ui_core/a2ui_core.dart';
import 'package:a2ui_flutter/a2ui_flutter.dart';
import 'package:flutter/widgets.dart';

import '../registry/cell_registry.dart';

/// [A2uiSurface] plus the registry the surface's components close over.
///
/// No `CellScope` is inserted: the component builders already closed over
/// the registry passed to `mitosisCatalog`, and `CellScope`'s `Symbol`
/// namespace is deliberately not derived from string ids.
class MitosisA2uiSurface extends StatelessWidget {
  /// Creates a surface widget for [surface] and [registry].
  const MitosisA2uiSurface({
    super.key,
    required this.surface,
    required this.registry,
  });

  /// The A2UI surface model to render.
  final SurfaceModel<ComponentImplementation> surface;

  /// Reserved for the surface binding. Builders close over the registry
  /// passed to `mitosisCatalog`.
  final CellRegistry registry;

  @override
  Widget build(BuildContext context) => A2uiSurface(surface: surface);
}
