# Six-Phase Retrospective

Post-release record for the serialization hardening plan
(`research/Tissue-Serialization/`).

## What each phase found

| Phase | Scope | Outcome |
|---|---|---|
| 0 | Safety net | Baseline matrix (10 rows), OFAT (~100+), pairwise, byte-identity, isolation, compatibility fixtures, coverage gate, CI |
| 1 | Critical bugs | C1 swallowed context throw, C2 chain parent/user drop, C3 sentinel semantics — all real user-visible bugs, each fixed with a test |
| 2 | Type safety | S4 single cast gate (TypeError leaks closed), S10 honest typed decodes, S5 fast-path pin, S2 record limitation documented |
| 3 | Silent alteration | S1 resolver convention docs, S6 synapses closed-enum discovery, S7+M18 skip provenance across re-encode, S8/S9 fail-closed on owned local rules |
| 4 | Robustness | S3 cycle detection, S3b/S3c `maxDepth` (encode + decode + context), benchmark + isolate crash guard |
| 5 | Polish | M-series fully dispositioned: fixed (M1/M2/M5/M6/M7/M13/M15/M16), documented+pinned (M8/M9/M10/M11/M12), RFCs (M8 Option A, M11b/c, M12 WeakReference) |
| 6 | Verification | Property + fuzz suites (zero new bugs), compatibility matrix extended, coverage/benchmark CI gates, wire spec + migration guide |

## Which phases found the most bugs

**Phase 1** — the critical trio (C1–C3) were silent data-loss bugs that
no amount of type checking would have caught; Phase 2's S4/S10 closed
the error-surface gap; Phase 3's S7 was the largest single behavior
addition.

## Which fixes required follow-up work

**S10's discovery cascade** — the typed-decode work touched every
per-shape factory and forced the `_instantiate<E>` return-type design.
**S6's discovery** — the plan's strict synapses throw turned out to be
un-implementable (the framework itself stores fresh `Synapses()`
instances for enabled nuclei), resolving to a documented closed-enum
contract. **M11's discovery** — a statically sound `late final I store`
failed at runtime on deputy map paths, resolving to documented
path-C semantics.

## Which M-items became RFCs

M8 (chain parent × `+` alignment), M11b/M11c (`TissueContainer`
hierarchy refactor), M12 (`WeakReference`-backed registry storage).

## What the fuzz suite caught

Nothing in the codec — the Phase 1–5 contracts held across the seeded
mutation space. The harness caught its own two bugs during development
(recorded in `docs/dev/phase6-bugs-found.md`).

## Did the "one fix, one test delta" contract hold?

Yes. Every C/S/M item ships with either a regression test, a pinned
behavior test, or a documented limitation plus a pin — and the
Phase 6 property/fuzz suites now guard the whole contract continuously.

## Final numbers

- **844 tests pass** (0 skipped) in `packages/cell_tissue`.
- Coverage floors held: codec 71.0%, resolvers 84.6%, sentinels 25.0%.
- Benchmark within tolerance of the Phase 4 baseline.
- Wire stays `1.0.0`; `__decode_skipped__` is the only wire addition
  (optional, forward-tolerant).
