---
name: cell-memory-firebase-store
description: >-
  Use the Cloud Firestore MemoryStore for package:cell_memory —
  FirebaseMemoryStore, uid rules, read sources, and transaction tuning.
  Use when a requirement says persist memory cells to Firestore, sync
  across devices, or resolve a store conflict.
---

# Firestore store — package:cell_memory_firebase

## Workflow

1. Construct `FirebaseMemoryStore(firestore: ..., uid: ...)` and hand it
   to `MemoryCell.open` / `remember` exactly like any `MemoryStore`.
2. Keep one store per user session; the `uid` scopes every document path.
3. Tune `transactionTimeout` / `transactionMaxAttempts` only when the
   SDK defaults (30 s, 5 attempts) provably conflict in your workload.

## Hard rules

- `uid` must be a non-empty Firebase Auth uid **without `/`** — an empty
  or slash-bearing uid throws `ArgumentError` before any request.
- `readSource` defaults to `Source.server`: a load never silently returns
  stale cached state. Pass `Source.cache` explicitly to opt into cache
  reads.
- Memory ids must match the shared grammar
  `^[A-Za-z0-9._-]{1,128}$` (never `.` or `..`); invalid ids are
  rejected before a request is sent.
- Store conflicts (stale revision/generation) are framework outcomes —
  surface them, do not retry blindly.

## Minimal example

```dart
import 'package:cell_memory/cell_memory.dart';
import 'package:cell_memory_firebase/cell_memory_firebase.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

final store = FirebaseMemoryStore(
  firestore: FirebaseFirestore.instance,
  uid: currentUserId,
);
final memory = await MemoryCell.open<String>(
  id: 'profile/theme',
  store: store,
  codec: JsonMemoryCodec<String>.identity(),
  initial: 'system',
);
```

## References

- `lib/src/firebase_store.dart` — the store contract and lifecycle.
