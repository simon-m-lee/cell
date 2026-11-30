// Copyright (c) 2025-Present Lee Man Hoi Simon. See the AUTHORS file
// for details. Use of this source code is governed by a MIT or
// Apache-2.0 license that can be found in the LICENSE file.
//
// SPDX-License-Identifier: MIT OR Apache-2.0

/// A2UI catalogs bound to a Mitosis [CellRegistry].
library;

export 'src/catalog/catalog_ids.dart' show kMitosisCatalogId;
export 'src/catalog/instructions.dart' show kMitosisCatalogInstructions;
export 'src/catalog/mitosis_catalog.dart'
    show MitosisCatalogBinding, mitosisCatalog;
export 'src/processor/mitosis_processor.dart' show MitosisMessageProcessor;
export 'src/registry/cell_registry.dart' show CellRegistry;
export 'src/registry/cell_registry_exception.dart'
    show
        CellAlreadyRegisteredException,
        CellNotFoundException,
        CellTypeException;
export 'src/surface/mitosis_a2ui_surface.dart' show MitosisA2uiSurface;
