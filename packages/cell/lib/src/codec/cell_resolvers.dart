// Copyright (c) 2025-Present Lee Man Hoi Simon. See the AUTHORS file
// for details. Use of this source code is governed by a MIT or
// Apache-2.0 license that can be found in the LICENSE file.
//
// SPDX-License-Identifier: MIT OR Apache-2.0

part of '../../cell.dart';

/// Resolves a [Cell] id to a live [Cell].
///
/// ### When to use
/// Pass a [CellResolver] to `Cell.fromJson` so that `Cell` references
/// recorded on the wire — `bind`, and (once `Cell.fromJson` accepts a
/// collection wire) element ids — are re-linked to the live cells of the
/// current process.
///
/// ### Contract
/// Return the live cell for [id], or `null` when the id is not present in
/// the current graph. The null paths are deliberately asymmetric per field
/// (mirroring the tissue codec's resolver):
///
/// * **`bind`:** an unresolved bind id yields `bind == null` in both modes.
/// * **Elements:** once the demotion path consumes them (`Cell.fromJson`
///   drops elements entirely), there is nothing to resolve — the resolver is
///   consulted only for `bind`.
///
/// Losing a governance reference can be a security hole — which is why
/// governance resolution (see `CellNucleusGovernanceResolver`) fails closed.
///
/// ### Non-obvious
/// The abstract class provides a concrete [call] so `resolver(id)` and
/// `resolver.call(id)` are interchangeable. The tissue package's
/// `TissueResolver` extends this class and inherits [call] — codecs that use
/// `cellResolver?.call(id)` keep compiling unchanged when their parameter
/// type widens from a bare function to [CellResolver].
abstract class CellResolver {
  /// Resolves [id] to a live [Cell], or `null` when the id is not present
  /// in the current graph.
  Cell? resolveCell(String id);

  /// Alias for [resolveCell] so `resolver(id)` works.
  Cell? call(String id) => resolveCell(id);
}

/// Adapter that wraps a bare `Cell? Function(String)` as a [CellResolver].
///
/// ### When to use
/// When you have a lambda or a function reference instead of a resolver
/// object:
///
/// ```dart
/// Cell.fromJson(
///   json,
///   cellResolver: FunctionCellResolver((id) => graph[id]),
/// );
/// ```
///
/// ### Contract
/// Delegates every call to the wrapped function. No caching, no identity
/// checks — the wrapped function is invoked on every [resolveCell].
///
/// ### Non-obvious
/// `final` — subclasses cannot override resolution semantics. Compose
/// resolvers by wrapping, not subclassing: a resolver that falls through to
/// two backends is
/// `FunctionCellResolver((id) => a.resolveCell(id) ?? b.resolveCell(id))`.
final class FunctionCellResolver extends CellResolver {
  final Cell? Function(String id) _resolve;

  /// Creates a resolver from [_resolve].
  FunctionCellResolver(this._resolve);

  @override
  Cell? resolveCell(String id) => _resolve(id);
}
