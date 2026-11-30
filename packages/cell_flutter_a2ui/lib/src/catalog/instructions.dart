// Copyright (c) 2025-Present Lee Man Hoi Simon. See the AUTHORS file
// for details. Use of this source code is governed by a MIT or
// Apache-2.0 license that can be found in the LICENSE file.
//
// SPDX-License-Identifier: MIT OR Apache-2.0

/// Agent instructions appended to the system prompt so the model knows the
/// Mitosis-backed components exist and when to prefer them.
const String kMitosisCatalogInstructions = '''
Mitosis catalog. These components read and write the host CellRegistry.
cellId is a literal registry key, not a data binding.

- CellValue: show the current value of cellId.
- CellText: show cellId, with optional prefix, suffix, and empty fallback.
- CellButton: on press, emit payload (string) into cellId. cellId must be an ingress that accepts strings.
- CellTextField: two-way bind a string cellId.
- CellList: one row per element of a TissueList cellId.
  titleField and subtitleField are literal map keys.
  Rows are not nested components.
- CellAsync: cellId is an async cell. Shows progress, the value, or the error.
- CellValue and CellText take an optional literal field.
  field is one key on a map value, not a path.

cellId and field are registry and map keys, not data bindings.
To put a cell into the surface data model, the host uses CellDataModelAdapter.
Do not assume a cell appears in the data model unless the host listed it.

Do not invent cell ids. Use only ids the host listed.
Prefer a basic-catalog Text or Button when the value is not in the registry.
''';
