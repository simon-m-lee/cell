// Copyright (c) 2025-Present Lee Man Hoi Simon. See the AUTHORS file
// for details. Use of this source code is governed by a MIT or
// Apache-2.0 license that can be found in the LICENSE file.
//
// SPDX-License-Identifier: MIT OR Apache-2.0

import 'dart:async';

import 'package:cell/cell.dart';
import 'package:flutter/widgets.dart';

import 'cell_stream.dart';

/// Exposes a [Cell] as a real `Stream<V?>` for [StreamBuilder] interop,
/// with automatic egress disposal.
///
/// [CellStreamBuilder] is the binding's **Stream Interop Widget** — a thin
/// stateful wrapper over [CellAsStream.asStream] that owns the
/// subscription lifecycle: the stream is acquired on mount and the egress
/// handle is disposed on unmount, so callers never manage the
/// subscription themselves. The builder receives an [AsyncSnapshot] in
/// the exact shape [StreamBuilder] would produce, which makes the widget
/// a drop-in bridge for third-party code that expects `StreamBuilder`
/// rather than a cell-aware builder.
///
/// ### Why it is used
/// - **Interop**: hand a cell's values to a `StreamBuilder`-shaped API or
///   keep `AsyncSnapshot` ergonomics without teaching the subtree about
///   cells.
/// - **Owned lifecycle**: unlike a manual `cell.asStream<V>().listen(...)`,
///   there is nothing to cancel or dispose — unmounting the widget stops
///   the egress.
///
/// ### How it works
/// 1. `initState` seeds the snapshot from [initialData]
///   (`AsyncSnapshot.withData(ConnectionState.none, initialData)`) or
///   `AsyncSnapshot<V?>.nothing()`.
/// 2. The cell is bridged via [CellAsStream.asStream] with `sync: false`
///   and listened to; data pulses become `withData(active, …)`, error
///   pulses become `withError(active, …)`.
/// 3. `didUpdateWidget` re-subscribes when [cell] identity changes.
/// 4. `dispose` cancels the subscription, which stops the internal egress
///   (the stream itself never completes — the bridge contract).
///
/// ### Snapshot transitions
/// | Before first pulse | After a data pulse | After an error pulse |
/// |---|---|---|
/// | `ConnectionState.none` | `active`, `hasData == true` | `active`, `hasError == true` |
///
/// **`ConnectionState.done` is never reached** — cells emit no completion
/// pulse and the bridge never closes its controller.
///
/// ### Error pulses (unified contract)
/// Under the 2.0 unified error-pulse contract, failures of `fromFuture`,
/// `fromStream`, and `asyncMap` all surface as `hasError` snapshots
/// through this widget (see `test/error_pulse_sources_test.dart`).
///
/// ### Example
/// ```dart
/// CellStreamBuilder<int>(
///   cell: ticker,
///   builder: (context, snapshot) => Text('${snapshot.data ?? 0}'),
/// );
/// ```
///
/// ### See Also:
/// - [CellAsStream.asStream] — the underlying bridge.
/// - [CellAsyncBuilder] — the cell-native snapshot widget.
class CellStreamBuilder<V> extends StatefulWidget {
  /// Creates a stream-interop builder bound to [cell].
  const CellStreamBuilder({
    required this.cell,
    required this.builder,
    this.initialData,
    super.key,
  });

  /// The cell exposed as a stream.
  final Cell cell;

  /// The snapshot render callback (the [StreamBuilder] builder shape).
  final AsyncWidgetBuilder<V> builder;

  /// Optional seed shown before the first pulse.
  final V? initialData;

  @override
  State<CellStreamBuilder<V>> createState() => _CellStreamBuilderState<V>();
}

class _CellStreamBuilderState<V> extends State<CellStreamBuilder<V>> {
  late AsyncSnapshot<V> _snapshot;
  StreamSubscription<V?>? _subscription;
  bool _disposed = false;

  @override
  void initState() {
    super.initState();
    _snapshot = _seed(widget.initialData);
    _subscribe();
  }

  AsyncSnapshot<V> _seed(V? initialData) => initialData == null
      ? AsyncSnapshot<V>.nothing()
      : AsyncSnapshot<V>.withData(ConnectionState.none, initialData);

  void _subscribe() {
    _subscription?.cancel();
    _subscription = widget.cell
        .asStream<V>(sync: false)
        .listen(
          (value) {
            if (_disposed || !mounted) return;
            setState(() {
              _snapshot = AsyncSnapshot<V>.withData(
                ConnectionState.active,
                value as V,
              );
            });
          },
          onError: (Object error, StackTrace _) {
            if (_disposed || !mounted) return;
            setState(() {
              _snapshot = AsyncSnapshot<V>.withError(
                ConnectionState.active,
                error,
              );
            });
          },
        );
  }

  @override
  void didUpdateWidget(CellStreamBuilder<V> oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.cell, widget.cell)) {
      _snapshot = _seed(widget.initialData);
      _subscribe();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    // Cancelling the subscription triggers the bridge's onCancel, which
    // stops the internal egress — automatic disposal, nothing to leak.
    _subscription?.cancel();
    _subscription = null;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.builder(context, _snapshot);
}

/// Drives Flutter's [AnimatedBuilder] from a cell, bridging the reactive
/// graph to the animation framework.
///
/// [CellAnimatedBuilder] is the binding's **Animation Bridge** — the cell
/// equivalent of an `AnimationController`-backed [AnimatedBuilder]. A cell
/// that emits numeric values (a progress fraction, a scroll offset, a
/// transition state) drives an [Animation<double>] that mirrors the cell's
/// current value; every pulse notifies the animation's listeners, so the
/// builder re-runs without any widget-layer state between the cell and the
/// animation.
///
/// ### Why it is used
/// - **Cell-driven animation**: a `ValueCell<double>` progress fraction,
///   or a `Cell` of `double` produced by `fromFuture` / `derive`, drives
///   `FadeTransition`, `SlideTransition`, custom painters, or any widget
///   that consumes an [Animation].
/// - **No controller to own**: the widget owns the egress and the
///   animation; unmounting stops both.
///
/// ### How it works
/// 1. A private [Animation<double>] mirrors [initialValue] and forwards
///   listener notifications on every numeric pulse.
/// 2. The cell is observed; `num` payloads update the mirrored value,
///   error pulses and non-numeric payloads are ignored (the animation is
///   value-driven, not error-driven — render errors with
///   [CellAsyncBuilder]).
/// 3. `build` delegates to [AnimatedBuilder] with that animation, so the
///   subtree rebuild granularity is exactly what `AnimatedBuilder`
///   provides.
/// 4. `didUpdateWidget` rebinds on cell swap; `dispose` stops the egress
///   and disposes the animation.
///
/// ### Example
/// ```dart
/// CellAnimatedBuilder(
///   cell: progress.cell,
///   builder: (context, animation, child) =>
///       FadeTransition(opacity: animation, child: child),
///   child: const Text('loading…'),
/// );
/// ```
///
/// ### See Also:
/// - [AnimatedBuilder] — the Flutter primitive this delegates to.
/// - [CellStreamBuilder] — the stream-interop counterpart.
class CellAnimatedBuilder extends StatefulWidget {
  /// Creates an animation bridge bound to [cell].
  const CellAnimatedBuilder({
    required this.cell,
    required this.builder,
    this.initialValue = 0.0,
    this.child,
    super.key,
  });

  /// The cell emitting numeric animation values.
  final Cell cell;

  /// The value used before the cell's first pulse.
  final double initialValue;

  /// The [AnimatedBuilder] builder shape.
  final Widget Function(
    BuildContext context,
    Animation<double> animation,
    Widget? child,
  )
  builder;

  /// The child passed through to [builder] — the standard
  /// [AnimatedBuilder] optimization for static subtrees.
  final Widget? child;

  @override
  State<CellAnimatedBuilder> createState() => _CellAnimatedBuilderState();
}

class _CellAnimatedBuilderState extends State<CellAnimatedBuilder> {
  late _CellDrivenAnimation _animation;
  EgressHandle<Pulse<Object?>>? _egress;

  @override
  void initState() {
    super.initState();
    _animation = _CellDrivenAnimation(widget.initialValue);
    _bind();
  }

  void _bind() {
    _egress = Cell.observe<Pulse<Object?>>(
      source: widget.cell,
      effect: (pulse) {
        final payload = pulse.payload;
        if (payload is num) {
          _animation.update(payload.toDouble());
        }
      },
      initiallyStarted: true,
    );
  }

  void _unbind() {
    _egress?.stop();
    _egress = null;
  }

  @override
  void didUpdateWidget(CellAnimatedBuilder oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.cell, widget.cell)) {
      _unbind();
      _animation.update(widget.initialValue);
      _bind();
    }
  }

  @override
  void dispose() {
    _unbind();
    _animation.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: _animation,
        child: widget.child,
        builder: (context, child) =>
            widget.builder(context, _animation, child),
      );
}

/// A minimal [Animation<double>] that mirrors a cell's latest numeric
/// value; every update notifies listeners exactly like an
/// `AnimationController.setValue`.
class _CellDrivenAnimation extends Animation<double> {
  _CellDrivenAnimation(double value) : _value = value;

  final Set<VoidCallback> _listeners = {};
  final Set<AnimationStatusListener> _statusListeners = {};

  double _value;
  bool _disposed = false;

  @override
  double get value => _value;

  @override
  AnimationStatus get status =>
      _disposed ? AnimationStatus.dismissed : AnimationStatus.forward;

  @override
  void addListener(VoidCallback listener) {
    if (!_disposed) _listeners.add(listener);
  }

  @override
  void removeListener(VoidCallback listener) {
    _listeners.remove(listener);
  }

  @override
  void addStatusListener(AnimationStatusListener listener) {
    if (!_disposed) _statusListeners.add(listener);
  }

  @override
  void removeStatusListener(AnimationStatusListener listener) {
    _statusListeners.remove(listener);
  }

  void update(double value) {
    if (_disposed || value == _value) return;
    _value = value;
    for (final listener in List<VoidCallback>.of(_listeners)) {
      listener();
    }
  }

  /// Releases the listener sets. Not an `Animation` member — the widget
  /// state calls it directly during its own `dispose`.
  void dispose() {
    _disposed = true;
    _listeners.clear();
    _statusListeners.clear();
  }
}
