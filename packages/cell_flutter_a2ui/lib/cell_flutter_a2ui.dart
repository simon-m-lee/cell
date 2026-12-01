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
export 'src/model/cell_data_model_adapter.dart' show CellDataModelAdapter;
export 'src/model/cell_model_binding.dart' show CellModelBinding;
export 'src/model/cell_model_direction.dart' show CellModelDirection;
export 'src/model/cell_model_sync_error.dart' show CellModelSyncError;
export 'src/mitose/mitose_a2ui.dart' show MitoseA2ui;
export 'src/mitose/mitose_cell_kind.dart' show MitoseCellKind;
export 'src/mitose/mitose_surface_plan.dart'
    show MitoseCellRef, MitoseComponentSpec, MitoseSurfacePlan;
export 'src/processor/mitosis_processor.dart' show MitosisMessageProcessor;
export 'src/registry/cell_registry.dart' show CellRegistry;
export 'src/registry/cell_registry_exception.dart'
    show
        CellAlreadyRegisteredException,
        CellNotFoundException,
        CellTypeException;
export 'src/surface/mitosis_a2ui_surface.dart' show MitosisA2uiSurface;
