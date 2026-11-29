// Copyright (c) 2025-Present Lee Man Hoi Simon. See the AUTHORS file
// for details. Use of this source code is governed by a MIT or
// Apache-2.0 license that can be found in the LICENSE file.
//
// SPDX-License-Identifier: MIT OR Apache-2.0
//
// Phase 0 seam stub: `implements Pulse` with every one of the 50 members
// the analyzer demanded. Members without honest stub behaviour throw
// UnimplementedError.

import 'package:cell/cell.dart';

import 'stub_cell.dart';

/// A probe pulse built with `implements Pulse<T>` — the shape
/// `MemoryPulse` plans to follow.
class StubPulse<T> implements Pulse<T> {
  /// Creates a stub pulse carrying [payload] from [source].
  StubPulse(this.payload, {this.source});

  @override
  final T? payload;

  @override
  final Cell? source;

  @override
  bool any(bool Function(Pulse) test) => throw UnimplementedError();

  @override
  Iterable<R> cast<R>() => throw UnimplementedError();

  @override
  bool contains(Object? element) => throw UnimplementedError();

  @override
  Pulse elementAt(int index) => throw UnimplementedError();

  @override
  bool every(bool Function(Pulse) test) => throw UnimplementedError();

  @override
  Iterable<R> expand<R>(Iterable<R> Function(Pulse) toElements) =>
      throw UnimplementedError();

  @override
  Pulse firstWhere(bool Function(Pulse) test, {Pulse Function()? orElse}) =>
      throw UnimplementedError();

  @override
  R fold<R>(R initialValue, R Function(R, Pulse) combine) =>
      throw UnimplementedError();

  @override
  Iterable<Pulse> followedBy(Iterable<Pulse> other) =>
      throw UnimplementedError();

  @override
  void forEach(void Function(Pulse) action) => throw UnimplementedError();

  @override
  String join([String separator = '']) => throw UnimplementedError();

  @override
  Pulse lastWhere(bool Function(Pulse) test, {Pulse Function()? orElse}) =>
      throw UnimplementedError();

  @override
  Iterable<R> map<R>(R Function(Pulse) toElement) => throw UnimplementedError();

  @override
  Pulse reduce(Pulse Function(Pulse, Pulse) combine) =>
      throw UnimplementedError();

  @override
  Pulse singleWhere(bool Function(Pulse) test, {Pulse Function()? orElse}) =>
      throw UnimplementedError();

  @override
  Iterable<Pulse> skip(int count) => throw UnimplementedError();

  @override
  Iterable<Pulse> skipWhile(bool Function(Pulse) test) =>
      throw UnimplementedError();

  @override
  Iterable<Pulse> take(int count) => throw UnimplementedError();

  @override
  Iterable<Pulse> takeWhile(bool Function(Pulse) test) =>
      throw UnimplementedError();

  @override
  List<Pulse> toList({bool growable = true}) => throw UnimplementedError();

  @override
  Set<Pulse> toSet() => throw UnimplementedError();

  @override
  Iterable<Pulse> where(bool Function(Pulse) test) => throw UnimplementedError();

  @override
  Iterable<R> whereType<R>() => throw UnimplementedError();

  @override
  Pulse operator +(covariant Pulse other) => throw UnimplementedError();

  @override
  int compareTo(Pulse other) => throw UnimplementedError();

  @override
  Pulse evolve({Pulse? pulse, String? step, covariant PulseContext? context}) =>
      throw UnimplementedError();

  @override
  List<R> lineage<R>(LineageArgument arg) => throw UnimplementedError();

  @override
  dynamic scrutinize(covariant Receptor receptor, List? positionalArguments,
          [Map<Symbol, dynamic>? namedArguments]) =>
      throw UnimplementedError();

  @override
  Pulse<T> withStep(String step) => throw UnimplementedError();

  @override
  Pulse get first => throw UnimplementedError();

  @override
  bool get isEmpty => throw UnimplementedError();

  @override
  bool get isNotEmpty => throw UnimplementedError();

  @override
  Pulse get last => throw UnimplementedError();

  @override
  int get length => throw UnimplementedError();

  @override
  Pulse get single => throw UnimplementedError();

  @override
  PulseContext get context => throw UnimplementedError();

  @override
  bool get isComposite => throw UnimplementedError();

  @override
  bool get isGoverned => throw UnimplementedError();

  @override
  bool get isInvalidated => throw UnimplementedError();

  @override
  Iterator<Pulse> get iterator => throw UnimplementedError();

  @override
  PulseEphemeralPolicy? get policy => throw UnimplementedError();

  @override
  int get priority => throw UnimplementedError();

  @override
  Pulse<T> get root => throw UnimplementedError();

  @override
  PulseShell<T, Receptor> get shell => throw UnimplementedError();

  @override
  DateTime get timestamp => throw UnimplementedError();

  @override
  List<String> get trace => throw UnimplementedError();

  @override
  dynamic get type => throw UnimplementedError();

  @override
  Pulse<T> get unmodifiable => throw UnimplementedError();
}

/// Proves a covariant narrowing of [Pulse.source] to a [Cell] subtype is a
/// legal override — the shape Phase 1 wants for `MemoryPulse.source`.
class NarrowSourceStubPulse<T> extends StubPulse<T> {
  /// Creates a stub pulse with a narrowed source type.
  NarrowSourceStubPulse(super.payload);

  @override
  StubCell? get source => throw UnimplementedError('narrowed source');
}
