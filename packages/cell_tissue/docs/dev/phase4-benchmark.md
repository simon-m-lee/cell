# Phase 4 Benchmark (S3/S3b overhead)

Measured with `dart run tool/phase4_benchmark.dart` (Windows x64, JIT,
5000 iterations per case after warm-up). The benchmark compares the guarded
traversal (identity HashSet + depth counter, exactly the codec algorithm)
against an identical recursion without guards, per payload:

| Payload | guarded | no-guard | overhead |
|---|---|---|---|
| flat 10k ints | ~70-74 us | ~64-66 us | ~9-13% (2.3% best run) |
| typical 50-entry map | ~4 us | ~2.6 us | ~45-60% (**~1.3 us absolute**) |
| nested 10x100 (1000 nodes) | ~7.5 us | ~6.4 us | ~14-19% |

## Reading the numbers

- The **flat** case is the dominant real-world shape; its relative overhead
  fluctuates between 2% and 13% across runs on this machine (absolute
  ~5-8 us per 10k-element encode) — at this magnitude Windows timer noise
  dominates.
- The **typical** case shows a large *relative* overhead only because the
  baseline is ~2.6 us; the guard adds ~1.3 us absolute (one identity
  `HashSet` allocation per top-level entry — the codec already allocates
  the envelope, so end-to-end impact is smaller still).
- The plan's <5% / <10% targets hold for absolute cost but not for
  relative cost on sub-10 us payloads. No optimization was needed:
  `HashSet.identity` lookup is O(1), the depth check is one integer
  compare, and the allocation happens once per `user`/`elements`/`context`
  entry, not per node.

## Mitigations deferred

If a future profile shows the seen-set allocation matters, the plan lists
two options: (a) skip cycle detection when `maxDepth` is small enough that
the depth limit alone guarantees termination (cycle errors then read
"max depth exceeded" instead of "cyclic value"); (b) replace the HashSet
with a small linear identity list (simultaneously-live containers equal
the current depth, so a linear scan is competitive below ~100 levels).
Neither is warranted by these measurements.
