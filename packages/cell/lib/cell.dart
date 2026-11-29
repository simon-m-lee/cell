// Copyright (c) 2025-Present Lee Man Hoi Simon. See the AUTHORS file
// for details. Use of this source code is governed by a MIT or
// Apache-2.0 license that can be found in the LICENSE file.
//
// SPDX-License-Identifier: MIT OR Apache-2.0

/// Cell — reactive state for Dart.
///
/// A **cell** holds a value. A **pulse** is the immutable message that moves a
/// change. Operators (`Cell.state`, `Cell.observe`, …) wire cells together.
///
/// [Receptor], [TestCell], [Context], and [Synapses] are optional. Defaults are
/// pass-through. Nothing is authorized or redacted unless you pass a rule.
///
/// ## Learning order
///
/// Get data in → hold state → react → shape streams → go async → combine →
/// isolate writes.
///
/// ### 🟢 Group 1: Essential (Foundation)
/// | Operator | Use when |
/// |---|----------|
/// | [Cell.state] | Persistent mutable state atoms |
/// | [Cell.ingress] | Manual entry points for external events |
/// | [Cell.derive] | Pure transformations and projections |
/// | [Cell.observe] | Side effects and reactive termination |
///
/// ### 🟡 Group 2: Intermediate (Flow Control)
/// | Operator | Use when |
/// |---|----------|
/// | [Cell.debounce] | Emit only after a period of silence |
/// | [Cell.distinct] | Skip equal consecutive values |
/// | [Cell.throttle] | Rate limit signal propagation |
/// | [Cell.synthesis] | Aggregate multiple cells into one |
///
/// ### 🔵 Group 3: Advanced (Async & Composition)
/// | Operator | Use when |
/// |---|----------|
/// | [Cell.asyncMap] | Concurrency-controlled async logic |
/// | [Cell.switchMap] | Reactively follow the latest inner cell |
/// | [Cell.fromFuture] / [Cell.fromStream] | Bridge standard `dart:async` types |
///
/// ### 🔴 Group 4: Expert (Governance & Topology)
/// | Operator | Use when |
/// |---|----------|
/// | [Cell.hub] | Semantic routing based on signal types |
/// | [Cell.sanitized] | PII redaction and security boundaries |
/// | [Cell.open] | Late binding and manual topology control |
///
/// ### 🟣 Atomic Orchestration (Atomic)
/// | Operator | Use when |
/// |---|----------|
/// | [Cell.transaction] | Multi-cell atomic state transitions |
/// | [Cell.txApply] | Staged execution with compensation/rollback |
///
/// Each works with zero knowledge of [Receptor], [TestCell], [Context], or
/// [Synapses] — all optional, all defaulted. They represent the
/// **Standard Entry Point**, allowing you to build complex reactive systems
/// by connecting simple building blocks. While you focus on your logic, the
/// framework automatically manages the input (Ingress), logic (Transformation),
/// and notifications (Egress), handling all security checks and verification
/// steps in the background.
///
/// Groups 1–2 are enough for most applications. Group 4 and the Atomic tier
/// handle complex orchestration: semantic routing, security boundaries, and
/// transactional rollbacks. See the `Advanced` topic in generated docs.
///
/// ## Transactions
///
/// [Cell.transaction] buffers `update`/`read` and applies them together.
/// Locks are taken at **commit**, not for the whole `begin`…`commit` window.
///
/// [Cell.txApply] stages commands — `cell.apply(command, tx: tx)` with the
/// forensic [ApplyCommand] model. It is not a second syntax
/// for assigning `value`.
///
/// ## Governance (opt-in)
///
/// [Context], [DeputyContext], [PulseContext], [EphemeralPolicy], and
/// [PulseEphemeralPolicy] record who / why / how and can enforce TTL or
/// clearance **if** a [TestCell] (or deputy) actually denies the operation.
///
/// [Context.describe] stores a description. It is not a legal basis, a
/// retention schedule, or an audit log.
///
/// Guides live in `guide/` (`HowTo-Start.md`, `HowTo-Transaction.md`, …).
///
/// ## `cell` — the Cell layer
///
/// **Layer contract** (the seam sentence): the instruction decides, the chain
/// assembles, the observer glues.
///
/// **Public surface (top entry points)** — the full catalog is in
/// `HowTo-Mitose-Cell.md` §2–§3 and `lib/doc/api_chooser.dart`.
///
/// | Group | Entry point | When to use |
/// |---|---|---|
/// | Entry | `Cell.ingress` | Every external fact the BRD names (identity, class, quantity, tick, ACK) |
/// | State | `Cell.state` | Retained setting read at any time; no Tissue book named |
/// | Egress | `Cell.observe` | The **only** Flow → Tissue glue; books and side effects move here |
/// | Projection | `Cell.derive` / `Cell.synthesis` | "show X derived from Y" / one screen from many feeds |
/// | Governance | `Cell.sanitized`, `Cell.deputy`, `Cell.unmodifiable` | PII redaction and least-privilege views |
/// | Commit | `Cell.txApply` | Two retained facts or a command and its undo commit together, **on Tissue books** |
/// | Deferred | `Cell.transaction` | Coordinates `ValueCell`; **not** the Mitose commit — defer it in a Demo |
///
/// **Do NOT** use this package for: the decision (that is `cell_flow`), the
/// books (that is `cell_tissue`), or invented factories (`Cell.gate`,
/// `Cell.book`, `Cell.policy` do not exist). See `HowTo-Mitose-Cell.md` §1.
///
/// {@category Features}
// ignore: unnecessary_library_name
library cell;

import 'dart:async';
import 'dart:collection';
import 'dart:convert';
import 'dart:core';

import 'package:cell/src/internal/commons.dart';

import 'package:meta/meta.dart' show visibleForTesting;

import 'package:uuid/uuid.dart';

import 'package:synchronized/synchronized.dart';
export 'package:synchronized/synchronized.dart';

// Replay module — canonical serialisation foundations. The codec parts below
// need `fingerprint`; the canonical encoder/fingerprint are exported so
// `package:cell/cell.dart` consumers get the full serialisation surface.
import 'package:cell/replay/codec/fingerprint.dart';
import 'package:cell/replay/codec/canonical_json.dart' show canonicalJsonEncode;
export 'package:cell/replay/codec/canonical_json.dart'
    show canonicalJsonEncode, canonicalJsonDecode;
export 'package:cell/replay/codec/fingerprint.dart' show fingerprint;

// --- Public APIs and Utilities ---

/// Standard test rules and base meta-data for governance.
import 'src/test_rule.dart';
export 'src/test_rule.dart';

export 'src/test_rule_meta.dart';

/// Fluent API extensions for [Pulse].
/// These provide .map(), .attach(), and .batch() for a more functional
/// development experience.
export 'src/internal/pulse_extensions.dart';

// --- Internal Implementation Details ---

/// Common internal utilities used across the cell framework.
export 'src/internal/commons.dart';

// --- Part definitions for the core Cell architecture ---

/// Core abstractions and public interfaces.
part 'src/cell.dart';
part 'src/deputy.dart';
part 'src/pulse.dart';
part 'src/pulse_observation.dart';
part 'src/instruction.dart';
part 'src/receptor.dart';
part 'src/synapses.dart';
part 'src/nucleus.dart';
part 'src/test_cell.dart';
part 'src/value.dart';
part 'src/apply.dart';
part 'src/context.dart';

/// Serialisation support — the resolver hierarchy, governance registry, and
/// decode error type that `Cell.fromJson` builds on. Additive; introduced in
/// `cell 2.2.0`.
part 'src/codec/cell_errors.dart';
part 'src/codec/cell_resolvers.dart';
part 'src/codec/cell_governance.dart';
part 'src/codec/cell_codec.dart';

/// Private implementations and internal management logic.
/// These files contain the logic that powers the public interfaces defined above.
part 'src/internal/cell.dart';
part 'src/internal/cell_policy.dart';
part 'src/internal/deputy.dart';
part 'src/internal/deputy_context.dart';
part 'src/internal/pulse.dart';
part 'src/internal/pulse_policy.dart';
part 'src/internal/pulse_context.dart';
part 'src/internal/instruction.dart';
part 'src/internal/receptor.dart';
part 'src/internal/synapses.dart';
part 'src/internal/nucleus.dart';
part 'src/internal/test_cell.dart';
part 'src/internal/value.dart';
part 'src/internal/context.dart';

/// Operator-specific implementations.
/// Each operator encapsulates a specific reactive behavior (e.g., throttling, debouncing).
part 'src/internal/operator/operators.dart';
part 'src/internal/operator/operator_async_map.dart';
part 'src/internal/operator/operator_throttle.dart';
part 'src/internal/operator/operator_debounce.dart';
part 'src/internal/operator/operator_stream_future.dart';
part 'src/internal/operator/operator_transaction.dart';
part 'src/internal/operator/operator_hub.dart';
part 'src/internal/operator/operator_tx_apply.dart';

/// Replay module — serialisation foundations.
/// These are parts, not separate libraries: the codecs reach into private
/// pulse/context records (`_parent`, `_record`, `_Pulse`), so they must
/// live inside the `cell` library.
part 'replay/codec/pulse_context_codec.dart';
part 'replay/codec/pulse_codec.dart';
part 'replay/codec/cell_snapshot.dart';
part 'replay/codec/graph_snapshot.dart';

/// Replay module — cell registry and graph identity.
/// Also parts: the builder and graph reach into `cell._nucleus` and the
/// process-wide `_CellGraphRegistry`.
part 'replay/graph/purity.dart';
part 'replay/graph/registered_cell.dart';
part 'replay/graph/registry.dart';
part 'replay/graph/cell_graph_registry.dart';
part 'replay/graph/cell_graph_builder.dart';
part 'replay/graph/cell_graph.dart';

/// Replay module — the EffectJournal (critical path).
part 'replay/journal/effect_record.dart';
part 'replay/journal/effect_journal.dart';
part 'replay/journal/journal_scope.dart';
part 'replay/journal/recording_journal.dart';
part 'replay/journal/replay_journal.dart';
part 'replay/journal/effectful.dart';

/// Replay module — the durable ledger.
/// `file_store.dart` is NOT a part: it imports `dart:io`, which must not
/// leak into the web-safe core library; it is a standalone library
/// exported by the replay barrel.
part 'replay/ledger/state_delta.dart';
part 'replay/ledger/hash_chain.dart';
part 'replay/ledger/ledger_entry.dart';
part 'replay/ledger/ledger_store.dart';
part 'replay/ledger/in_memory_store.dart';
part 'replay/ledger/ledger.dart';
part 'replay/ledger/ledger_scope.dart';

/// Replay module — the replay engine.
part 'replay/engine/replay_options.dart';
part 'replay/engine/divergence.dart';
part 'replay/engine/replay_result.dart';
part 'replay/engine/reconstruct_pulse.dart';
part 'replay/engine/replay_engine.dart';
part 'replay/engine/replay_engine_fork.dart';

/// Replay module — what-if branching.
part 'replay/fork/fork_record.dart';
part 'replay/fork/fork_policy.dart';
part 'replay/fork/mutation.dart';
part 'replay/fork/fork.dart';
part 'replay/fork/fork_ledger_store.dart';
part 'replay/fork/cell_graph_fork.dart';
part 'replay/fork/fork_verify.dart';

/// Replay module — governance replay.
part 'replay/governance/version_registry.dart';
part 'replay/governance/context_translator.dart';
part 'replay/governance/testcell_replay.dart';
part 'replay/governance/policy_replay.dart';

/// Replay module — visualisation.
part 'replay/visualise.dart';
