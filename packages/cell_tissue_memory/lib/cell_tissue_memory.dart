// Copyright (c) 2025-Present Lee Man Hoi Simon. See the AUTHORS file
// for details. Use of this source code is governed by a MIT or
// Apache-2.0 license that can be found in the LICENSE file.
//
// SPDX-License-Identifier: MIT OR Apache-2.0

/// The **Durable Tissue Surface** of the Cell framework — the seam where
/// governed reactive collections meet persistent storage.
///
/// [MemoryTissue] wraps a collection [Tissue] ([TissueList], [TissueSet],
/// [TissueQueue]) and persists its whole snapshot to a [MemoryStore];
/// [MemoryTissueValue] persists a scalar [TissueValue]; [MemoryTissueMap]
/// persists a keyed [TissueMap] without losing keys. Each wrapper
/// implements [MemoryCell], so it can be passed anywhere a memory cell is
/// expected; the wrapper exposes no handle back to either
/// tissue class.
///
/// ### When to use
/// Import `package:cell_tissue_memory/cell_tissue_memory.dart` when an
/// application-level collection or scalar must survive a process restart
/// with entity-aware hydration and optimistic concurrency.
///
/// ### How it works
/// 1. **Open** — [MemoryTissue.openList] (or `openSet` / `openQueue`)
///    links the tissue to a [MemoryRecord] with a prebuilt entity
///    lifecycle: the snapshot is read on flush, and a restored snapshot
///    replaces the collection through the tissue's own governance gates.
/// 2. **Ingest** — With `remember*`, the tissue is attached, so every
///    governed mutation projects a snapshot and schedules a write per the
///    [MemoryStrategy].
/// 3. **Commit** — Writes run through the same compare-and-swap,
///    conflict-policy, and retry machinery as [MemoryCell].
///
/// ### See also
/// - [MemoryCell] — the durability runtime these wrappers delegate to.
/// - [MemoryRecord], [MemoryStrategy], [MemoryLifecycle],
///   [MemoryInfrastructure], [MemoryGovernance] — the open configuration.
/// - [Tissue], [TissueList], [TissueSet], [TissueQueue], [TissueValue],
///   [TissueMap] — the governed collections.
library;

export 'package:cell/cell.dart';
export 'package:cell_memory/cell_memory.dart';
export 'package:cell_tissue/cell_tissue.dart';

export 'src/memory_tissue.dart'
    show MemoryTissue, MemoryTissueMap, MemoryTissueValue;
