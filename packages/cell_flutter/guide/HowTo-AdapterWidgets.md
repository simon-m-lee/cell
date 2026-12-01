# HowTo-AdapterWidgets.md — `CellAnimatedBuilder` & `CellStreamBuilder`

The 2.0.0 adapter widgets bridge cells to two Flutter interop surfaces.

## `CellAnimatedBuilder` — cell-driven `AnimatedBuilder`

Use when a cell emitting numeric values should drive an animation
(progress fractions, transition states):

```dart
CellAnimatedBuilder(
  cell: progress.cell,          // ValueCell<double> or any Cell<double>
  initialValue: 0.0,            // shown before the first pulse
  builder: (context, animation, child) =>
      FadeTransition(opacity: animation, child: child),
  child: const Text('loading…'), // the AnimatedBuilder child passthrough
)
```

- Every distinct numeric pulse updates the mirrored `Animation<double>`
  and notifies listeners — the rebuild granularity is exactly what
  `AnimatedBuilder` provides.
- Error pulses and non-numeric payloads are ignored (render errors with
  `CellAsyncBuilder`).
- Cell swap resets the mirrored value to `initialValue` and rebinds;
  unmounting stops the egress.

## `CellStreamBuilder` — cell as a `Stream` for `StreamBuilder`

Use when third-party code expects `StreamBuilder` (or any
`AsyncSnapshot`-shaped builder) rather than a cell-aware builder:

```dart
CellStreamBuilder<int>(
  cell: ticker,
  initialData: 0,               // optional seed before the first pulse
  builder: (context, snapshot) => Text('${snapshot.data ?? 0}'),
)
```

- The widget owns the subscription: the stream is acquired on mount and
  the egress is disposed on unmount — nothing to cancel by hand.
- Error pulses (the unified taxonomy) become `hasError` snapshots;
  `ConnectionState.done` is never reached.
- Cell swap re-subscribes and re-seeds from `initialData`.

## Choosing between the adapters

| Need | Widget |
|---|---|
| `AsyncSnapshot` over a cell, cell-native | `CellAsyncBuilder` |
| `AsyncSnapshot` over a cell, `StreamBuilder` interop | `CellStreamBuilder` |
| `Animation<double>` driven by a cell | `CellAnimatedBuilder` |
| Raw `Stream<V?>` without a widget | `cell.asStream<V>()` |

## See also

- `test/adapter_builders_test.dart` — data/error/seed/swap/disposal
  coverage for both widgets.
- `HowTo-CellAsyncBuilder.md` — the async snapshot contract.
- `HowTo-Streams.md` — the `asStream` bridge contract.
