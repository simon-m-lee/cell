# Phase 6 Bugs Found

Review artifact for the Phase 6 assertion suite (D6.1/D6.2).

## Result: zero new bugs

The property suite (P1–P4, 4 fixed seeds + 1 fresh seed each) and the
fuzz suites (2,000 seeded iterations × 4 seeds per direction, plus the
isolate crash guard) found **no** violations of the Phase 1–5 contracts:

- no round-trip fidelity violations,
- no byte-identity breaks (strict or lenient),
- no strict-mode field attribution errors,
- no non-`TissueNucleusDecodeError` leaks from decode,
- no encode leaks on random user values,
- no isolate crashes on mutated wires.

Two harness bugs were found and fixed during development (not codec
bugs): the fuzz mutator catalog initially crashed itself when `config`
was removed by an earlier mutation, and the crash-isolation test
initially treated the *expected* decode error as a crash. Both are
recorded in the test file comments.

Every future failure reproduces via the seed printed by the harness:
`dart test --dart-define=PROP_SEED=<seed>` (property) or the fixed seed
list in `fuzz_test.dart`.
