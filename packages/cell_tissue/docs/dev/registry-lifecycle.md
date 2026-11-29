# Registry Lifecycle (M12)

Durable record of the `TissueNucleusGovernanceRegistry` lifecycle contract.

## Contract

- The registry retains rules **indefinitely**. Every `register(key, rule)`
  adds an entry that lives until `unregister(key)` or process exit.
- Long-running processes that register per-request rules (e.g.,
  per-session validation policies) should `unregister` in a `finally`
  block. See the class doc's "Lifecycle" section for the canonical
  snippet.
- The registry is **not isolate-shared**: each isolate has its own
  instance and its own lifecycle.
- `forceReset()` exists for tests only.
- `size` (new in this phase) reports the current entry count for
  observability and tests.

## RFC status — WeakReference-backed storage

Motivation: unbounded growth in long-running processes is a resource-leak
concern. A `WeakReference`-backed design (rules eligible for GC when no
tissue/nucleus references them) would bound memory.

Risk: GC-sensitive behavior. `TestTissue` instances registered for
encode/decode are often referenced only by the registry itself (the
codec resolves tags to rules, then rules flow into nuclei — usually
retained). Weak backing could make a rule disappear between `register`
and `decode` if the caller drops its own reference.

Decision: **RFC open, not implemented in Phase 5.** Any implementation
must keep `register`/`unregister`/`lookup`/`tagOf` behavior identical for
strongly-referenced rules and must pin the "dropped weak entry returns
null" semantics in tests before shipping.
