# Migration guide — `PulseObservation`

`cell: 3.0.0` consolidates the three governed-pulse callbacks
(`onComplete`, `onError`, `onProgress`) into a single canonical channel:
`onObservation`. The new channel delivers a sealed `PulseObservation` —
`PulseProgress | PulseComplete | PulseError` — and the compiler forces
every `switch` over it to be exhaustive.

The legacy parameters were deprecated in the `2.x` line and are
**removed** in `3.0.0`. `cell_tissue` and `cell_organ` follow the same
observation-only surface for their pulse hierarchies.

## Before

```dart
Pulse.governed(
  payload: 'session_123',
  onComplete: (p) => print('done: ${p.payload}'),
  onError: (p, e, {stackTrace}) => log(e, stackTrace),
  onProgress: (p, cell, {message}) => updateBar(cell, message),
);
```

## After

```dart
Pulse.governed(
  payload: 'session_123',
  onObservation: (p, o) => switch (o) {
    PulseProgress(:final cell, :final message) =>
        updateBar(cell, message),
    PulseComplete() => print('done: ${p.payload}'),
    PulseError(:final error, :final stackTrace) =>
        log(error, stackTrace),
  },
);
```

## Behaviour changes to expect

1. **Exactly one terminal event per execution.** A governed pulse emits
   `PulseProgress` zero-or-more times, then exactly one terminal event
   (`PulseComplete` or `PulseError`). If a failure races a settlement —
   for example a receptor throws while a fan-out wave is still
   settling — the first terminal event wins and any later terminal or
   progress event is dropped and reported to the ambient `Zone`.
   Previously `onError` and `onComplete` could both fire for the same
   execution.

2. **TTL / hop-limit invalidation no longer fires `onError`.** Lifecycle
   retirement is orthogonal to execution reporting: a pulse retired by
   `PulseEphemeralPolicy` emits no terminal observation —
   `PulseEphemeralPolicy.onInvalidate` is the only signal on that axis.
   A pulse whose execution settled *before* invalidation keeps its
   `PulseComplete`.

3. **Observers are zone-isolated.** A throwing `onObservation` callback
   is swallowed and reported through `Zone.current.handleUncaughtError`;
   it never tears down the reactive wave.

4. **Serialisation.** A pulse carrying `onObservation` cannot be
   re-encoded strictly: `Pulse.toJson` throws `PulseNotSerializable`
   naming `'onObservation'` (lenient mode records it in `__skipped__`).

## Equality note

`PulseObservation` subclasses use identity equality, matching
`ApplyOutcome`. Compare `.cell` / `.message` / `.error` directly when
structural equality is needed.
