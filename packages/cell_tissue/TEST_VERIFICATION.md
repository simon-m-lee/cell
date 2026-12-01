# cell_tissue package - Test Verification Report

**Generated:** 2026-12-01
**Package:** cell_tissue (v3.0.1)
**Test Files Analyzed:** 50
**Total Tests:** 588 (0 skipped)

---

## Table of contents

- [Executive Summary](#executive-summary)
  - [Snapshot](#snapshot)
  - [Quick Stats](#quick-stats)
- [Test File Inventory](#test-file-inventory)
- [Detailed Test Coverage](#detailed-test-coverage)
  - [ai_guide_examples_test.dart](#file-1-ai_guide_examples_test.dart-3-tests)
  - [ai_preflight_test.dart](#file-2-ai_preflight_test.dart-1-tests)
  - [api_chooser_up_to_date_test.dart](#file-3-api_chooser_up_to_date_test.dart-2-tests)
  - [guide_howto_memory_test.dart](#file-4-guide_howto_memory_test.dart-1-tests)
  - [seam_test.dart](#file-5-seam_test.dart-2-tests)
  - [test_tissue_test.dart](#file-6-test_tissue_test.dart-15-tests)
  - [byte_identity_test.dart](#file-7-byte_identity_test.dart-0-tests)
  - [compatibility_test.dart](#file-8-compatibility_test.dart-5-tests)
  - [context_throw_test.dart](#file-9-context_throw_test.dart-8-tests)
  - [decode_error_test.dart](#file-10-decode_error_test.dart-13-tests)
  - [fuzz_test.dart](#file-11-fuzz_test.dart-3-tests)
  - [source_pattern_test.dart](#file-12-source_pattern_test.dart-3-tests)
  - [isolation_test.dart](#file-13-isolation_test.dart-4-tests)
  - [ofat_test.dart](#file-14-ofat_test.dart-5-tests)
  - [pairwise_test.dart](#file-15-pairwise_test.dart-1-tests)
  - [property_test.dart](#file-16-property_test.dart-0-tests)
  - [record_round_trip_test.dart](#file-17-record_round_trip_test.dart-7-tests)
  - [registry_test.dart](#file-18-registry_test.dart-6-tests)
  - [round_trip_test.dart](#file-19-round_trip_test.dart-0-tests)
  - [sentinels_test.dart](#file-20-sentinels_test.dart-11-tests)
  - [skip_provenance_test.dart](#file-21-skip_provenance_test.dart-9-tests)
  - [strict_throws_test.dart](#file-22-strict_throws_test.dart-15-tests)
  - [synapses_test.dart](#file-23-synapses_test.dart-4-tests)
  - [tissue_from_json_test.dart](#file-24-tissue_from_json_test.dart-23-tests)
  - [traversal_safety_test.dart](#file-25-traversal_safety_test.dart-25-tests)
  - [typed_decode_test.dart](#file-26-typed_decode_test.dart-11-tests)
  - [unmodifiable_test.dart](#file-27-unmodifiable_test.dart-9-tests)
  - [batch_metadata_preserved_test.dart](#file-28-batch_metadata_preserved_test.dart-2-tests)
  - [dispatch_rejects_unknown_test.dart](#file-29-dispatch_rejects_unknown_test.dart-2-tests)
  - [test_tissue_user_propagation_test.dart](#file-30-test_tissue_user_propagation_test.dart-3-tests)
  - [tissue_list_create_growable_test.dart](#file-31-tissue_list_create_growable_test.dart-3-tests)
  - [tissue_set_from_nucleus_cast_test.dart](#file-32-tissue_set_from_nucleus_cast_test.dart-4-tests)
  - [unmodifiable_is_live_test.dart](#file-33-unmodifiable_is_live_test.dart-8-tests)
  - [test_tissue_chain_test.dart](#file-34-test_tissue_chain_test.dart-12-tests)
  - [value_container_test.dart](#file-35-value_container_test.dart-1-tests)
  - [tissue_apply_command_test.dart](#file-36-tissue_apply_command_test.dart-4-tests)
  - [tissue_async_rule_test.dart](#file-37-tissue_async_rule_test.dart-22-tests)
  - [tissue_container_test.dart](#file-38-tissue_container_test.dart-5-tests)
  - [tissue_list_test.dart](#file-39-tissue_list_test.dart-49-tests)
  - [tissue_map_test.dart](#file-40-tissue_map_test.dart-63-tests)
  - [tissue_pulse_test.dart](#file-41-tissue_pulse_test.dart-26-tests)
  - [tissue_queue_test.dart](#file-42-tissue_queue_test.dart-40-tests)
  - [tissue_receptor_test.dart](#file-43-tissue_receptor_test.dart-17-tests)
  - [tissue_resolvers_test.dart](#file-44-tissue_resolvers_test.dart-20-tests)
  - [tissue_set_test.dart](#file-45-tissue_set_test.dart-51-tests)
  - [tissue_test.dart](#file-46-tissue_test.dart-35-tests)
  - [tissue_to_cell_test.dart](#file-47-tissue_to_cell_test.dart-2-tests)
  - [tissue_value_test.dart](#file-48-tissue_value_test.dart-28-tests)
  - [tissue_vs_cell_differential_test.dart](#file-49-tissue_vs_cell_differential_test.dart-2-tests)
  - [user_ask_acceptance_test.dart](#file-50-user_ask_acceptance_test.dart-3-tests)
- [Runtime Verification Status](#runtime-verification-status)
  - [Last `dart test`](#last-dart-test)
  - [Line Coverage (`lib/`)](#line-coverage-lib)
- [Recommendations](#recommendations)
- [Appendix: File Locations](#appendix-file-locations)

---

## Executive Summary

The cell_tissue test suite contains **588 unit tests** across **50 files** in `test/`. Counts are `test(` declarations.

This file is **generated**. Edit the script flags or the stub sections at the bottom; do not hand-count `test(`.

### Snapshot

Last `dart test` is **red**: 767 passed, **43 failed** (exit 1).

`lib/` line coverage is **72.8%** (2395 / 3289).

Below 70%: `lib/src/instruction/ai_tissue_command.dart`, `lib/src/instruction/ai_tissue_command_domain_io.dart`, `lib/src/instruction/ai_tissue_command_domain.dart`, `lib/src/tissue_pulse.dart`…

### Quick Stats

| Metric | Value |
|--------|-------|
| **Total Test Files** | 50 |
| **Total Tests** | 588 |
| **Skipped** | 0 |
| **Last full run** | 767 passed, 43 failed, 0 skipped (exit 1) |
| **Test Groups** | 121 (`group(` declarations) |
| **Async-ish tests** | ~130 (heuristic) |
| **Line coverage (`lib/`)** | **72.8%** (2395 / 3289) |

---

## Test File Inventory

| # | File | Lines | Tests | Size | Focus |
|---|------|------:|------:|------:|-------|
| 1 | ai_guide_examples_test.dart | 43 | 3 | 1.6 KB | ai guide examples test |
| 2 | ai_preflight_test.dart | 22 | 1 | 0.8 KB | ai preflight test |
| 3 | api_chooser_up_to_date_test.dart | 36 | 2 | 1.4 KB | api chooser up to date test |
| 4 | guide_howto_memory_test.dart | 198 | 1 | 6.7 KB | guide howto memory test |
| 5 | seam_test.dart | 52 | 2 | 1.9 KB | seam test |
| 6 | test_tissue_test.dart | 228 | 15 | 8.3 KB | test test; groups: TestTissue sentinel policies, TestTissue rule policies, TestTissue.chain pipelines, TestElementRule |
| 7 | byte_identity_test.dart | 28 | 0 | 0.7 KB | byte identity test; groups: byte identity |
| 8 | compatibility_test.dart | 95 | 5 | 3.4 KB | compatibility test; groups: 1.0.0 compatibility fixtures, forward compatibility |
| 9 | context_throw_test.dart | 100 | 8 | 4.0 KB | context throw test; groups: non-encodable context dimension |
| 10 | decode_error_test.dart | 147 | 13 | 5.2 KB | decode error test; groups: decoder cast failures are TissueNucleusDecodeError, wire validation tightening |
| 11 | fuzz_test.dart | 111 | 3 | 3.9 KB | fuzz test; groups: decode fuzz, encode fuzz, crash isolation |
| 12 | source_pattern_test.dart | 131 | 3 | 4.8 KB | source pattern test |
| 13 | isolation_test.dart | 69 | 4 | 2.5 KB | isolation test |
| 14 | ofat_test.dart | 114 | 5 | 3.5 KB | ofat test; groups: OFAT, OFAT — decode-side perturbations |
| 15 | pairwise_test.dart | 30 | 1 | 0.8 KB | pairwise test; groups: pairwise |
| 16 | property_test.dart | 103 | 0 | 3.6 KB | property test; groups: P1 — round-trip preserves observable state, P2 — byte identity / idempotence, P3 — strictness contract, P4 — decoder error uniformity |
| 17 | record_round_trip_test.dart | 79 | 7 | 2.9 KB | record round trip test; groups: record round-trip fidelity (documented limitation) |
| 18 | registry_test.dart | 89 | 6 | 3.3 KB | registry test; groups: resolver prefix convention |
| 19 | round_trip_test.dart | 27 | 0 | 0.7 KB | round trip test; groups: baseline round-trip |
| 20 | sentinels_test.dart | 161 | 11 | 6.2 KB | sentinels test; groups: sentinel semantics |
| 21 | skip_provenance_test.dart | 130 | 9 | 4.6 KB | skip provenance test; groups: __decode_skipped__ provenance, skip-wrapper marker |
| 22 | strict_throws_test.dart | 161 | 15 | 6.0 KB | strict throws test; groups: encodeTissueNucleus strict gates, lenient-mode security |
| 23 | synapses_test.dart | 53 | 4 | 2.0 KB | synapses test; groups: synapses closed-enum semantics |
| 24 | tissue_from_json_test.dart | 278 | 23 | 10.8 KB | from json test; groups: Tissue.fromJson — decode basics, Tissue.fromJson — rule handling, Tissue.fromJson — overrides, Tissue.fromJson — error surface |
| 25 | traversal_safety_test.dart | 299 | 25 | 9.7 KB | traversal safety test; groups: cycle detection on encode, depth limiting on encode, depth limiting on decode |
| 26 | typed_decode_test.dart | 143 | 11 | 5.1 KB | typed decode test; groups: typed decodes, _jsonDecodeValue<E> fast path is pinned |
| 27 | unmodifiable_test.dart | 123 | 9 | 5.3 KB | unmodifiable test; groups: unmodifiable rule semantics, deputy and unmodifiable flattening (ported from legacy suite) |
| 28 | batch_metadata_preserved_test.dart | 44 | 2 | 1.6 KB | batch metadata preserved test; groups: TissuePulse.batch metadata |
| 29 | dispatch_rejects_unknown_test.dart | 41 | 2 | 1.2 KB | dispatch rejects unknown test; groups: Unmodifiable dispatch rejects unknown functions |
| 30 | test_tissue_user_propagation_test.dart | 54 | 3 | 1.7 KB | test user propagation test; groups: TestTissue metadata propagation |
| 31 | tissue_list_create_growable_test.dart | 37 | 3 | 1.4 KB | list create growable test; groups: TissueList growable contracts |
| 32 | tissue_set_from_nucleus_cast_test.dart | 39 | 4 | 1.4 KB | set from nucleus cast test; groups: fromNucleus accepts public nucleus types |
| 33 | unmodifiable_is_live_test.dart | 72 | 8 | 2.5 KB | unmodifiable is live test; groups: UnmodifiableTissue is live |
| 34 | test_tissue_chain_test.dart | 159 | 12 | 5.5 KB | test chain test; groups: TestTissue.chain — null strategy(parent preservation), TestTissue.chain — strategy variants(chain parity), TestTissue.chain — composition and edges |
| 35 | value_container_test.dart | 32 | 1 | 1.4 KB | value container test; groups: ValueContainer.value bypass pin |
| 36 | tissue_apply_command_test.dart | 89 | 4 | 2.7 KB | apply command test; groups: Tissue Apply command model |
| 37 | tissue_async_rule_test.dart | 247 | 22 | 8.9 KB | async rule test; groups: async TestTissue rules on TissueList, async TestTissue rules on TissueSet, async TestTissue rules on TissueMap, async TestTissue rules on TissueQueue, async TestTissue rules on TissueValue |
| 38 | tissue_container_test.dart | 50 | 5 | 1.6 KB | container test; groups: Container strategies |
| 39 | tissue_list_test.dart | 577 | 49 | 17.0 KB | list test; groups: TissueList factories, TissueList read operations, TissueList mutations, TissueListNucleus factories, TissueList.unmodifiable, TissueList.deputy… |
| 40 | tissue_map_test.dart | 773 | 63 | 24.5 KB | map test; groups: TissueMap factories, TissueMap read operations, TissueMap mutations, TissueMapNucleus factories, TissueMap.unmodifiable, TissueMap.deputy… |
| 41 | tissue_pulse_test.dart | 368 | 26 | 11.0 KB | pulse test; groups: TissuePulse.batch and CollectiveTissuePulse, TissuePulse evolution, TissuePulse shell, TissuePulse unmodifiable, TissueEvent classification, groupBy utility |
| 42 | tissue_queue_test.dart | 481 | 40 | 14.0 KB | queue test; groups: TissueQueue factories, TissueQueue read operations, TissueQueue mutations, TissueQueueNucleus factories, TissueQueue.unmodifiable, TissueQueue.deputy… |
| 43 | tissue_receptor_test.dart | 290 | 17 | 9.3 KB | receptor test; groups: TissueReceptor.passThrough, TissueReceptor factory, TissueReceptorBase.call |
| 44 | tissue_resolvers_test.dart | 202 | 20 | 7.6 KB | resolvers test; groups: TissueResolver — class contract, Widening proof — CellResolver accepted everywhere, Element and bind resolution under the new class |
| 45 | tissue_set_test.dart | 594 | 51 | 17.4 KB | set test; groups: TissueSet factories, TissueSet read operations, TissueSet mutations, TissueSetNucleus factories, TissueSet.unmodifiable, TissueSet.deputy… |
| 46 | tissue_test.dart | 464 | 35 | 14.3 KB | test; groups: Tissue primary factory, Tissue.governed, Tissue.empty, TissueNever sentinel, Tissue.fromNucleus and Tissue.create, Tissue.deputy… |
| 47 | tissue_to_cell_test.dart | 69 | 2 | 2.9 KB | to cell test; groups: cross-package integration — Tissue → JSON → Cell / Tissue |
| 48 | tissue_value_test.dart | 361 | 28 | 10.6 KB | value test; groups: TissueValue factories, TissueValue reads and writes, TissueValueNucleus factories, TissueValue.unmodifiable, TissueValue.deputy, TissueValue async… |
| 49 | tissue_vs_cell_differential_test.dart | 59 | 2 | 2.3 KB | vs cell differential test; groups: differential — tissue nucleus vs demoted cell |
| 50 | user_ask_acceptance_test.dart | 52 | 3 | 2.0 KB | user ask acceptance test; groups: the original ask — Tissue JSON to Cell |
| **Total** | | **8,204** | **588** | **272.4 KB** | |

---

## Detailed Test Coverage

Generated from `group(` / `test(` names. Tighten the prose by hand if needed.

### File 1: ai_guide_examples_test.dart (3 tests)

| Category (group) | Tests in file |
|------------------|--------------:|
| *(all groups)* | 3 |

**Tests**

- generated AI guide example file is up to date
- every minimal example compiles under dart analyze
- every minimal example runs and exits 0

### File 2: ai_preflight_test.dart (1 tests)

| Category (group) | Tests in file |
|------------------|--------------:|
| *(all groups)* | 1 |

**Tests**

- all doc-comment and HowTo pins match resolved versions

### File 3: api_chooser_up_to_date_test.dart (2 tests)

| Category (group) | Tests in file |
|------------------|--------------:|
| *(all groups)* | 2 |

**Tests**

- lib/doc/api_chooser.dart is generated and up to date
- skill references/api_chooser.md is generated and up to date

### File 4: guide_howto_memory_test.dart (1 tests)

| Category (group) | Tests in file |
|------------------|--------------:|
| *(all groups)* | 1 |

**Tests**

- every guide snippet compiles and behaves as claimed

### File 5: seam_test.dart (2 tests)

| Category (group) | Tests in file |
|------------------|--------------:|
| *(all groups)* | 2 |

**Tests**

- no testRule: TestCell on any Tissue constructor in example/
- no testRule: TestTissue on a Cell factory in example/

### File 6: test_tissue_test.dart (15 tests)

| Category (group) | Tests in file |
|------------------|--------------:|
| *(all groups)* | 15 |
| TestTissue sentinel policies | |
| TestTissue rule policies | |
| TestTissue.chain pipelines | |
| TestElementRule | |

**Tests**

- allowAll authorises every vector
- allowAll + other delegates to the other rule
- readOnly blocks modifiable actions but allows reads
- readOnly + other delegates to the other rule
- call routes element objects with function arguments to element()
- call falls back to super when arguments are not a Function
- single-rule policy evaluates through element()
- operator + composes policies with short-circuit order
- sync chain evaluates in order and short-circuits
- async chain resumes the remaining rules
- chain strategy overrides sequential evaluation
- evaluates elements with a function action
- bypasses the predicate for non-element objects
- element() delegates to call()
- action-aware element rule receives the mutation function

### File 7: byte_identity_test.dart (0 tests)

| Category (group) | Tests in file |
|------------------|--------------:|
| *(all groups)* | 0 |
| byte identity | |

**Tests**


### File 8: compatibility_test.dart (5 tests)

| Category (group) | Tests in file |
|------------------|--------------:|
| *(all groups)* | 5 |
| 1.0.0 compatibility fixtures | |
| forward compatibility | |

**Tests**

- directory exists and the manifest matches
- $name decodes in strict and lenient mode
- $name re-encodes byte-identically
- $version/$name decodes in strict and lenient mode
- a 1.1.0 wire is rejected with the supported set in the message

### File 9: context_throw_test.dart (8 tests)

| Category (group) | Tests in file |
|------------------|--------------:|
| *(all groups)* | 8 |
| non-encodable context dimension | |

**Tests**

- strict encode throws TissueNucleusNotSerializable(
- lenient encode records context in __skipped__ and stays valid
- PulseContext with a non-encodable payload throws in strict mode
- PulseContext with a non-encodable payload skips in lenient mode
- a clean PulseContext encodes its lineage payload without throwing
- Context.system still encodes as {
- null dimension values are skipped, not treated as failures
- a dimension whose access throws stays a silent omission (both modes)

### File 10: decode_error_test.dart (13 tests)

| Category (group) | Tests in file |
|------------------|--------------:|
| *(all groups)* | 13 |
| decoder cast failures are TissueNucleusDecodeError | |
| wire validation tightening | |

**Tests**

- elements: String where a List is expected (list/set/queue)
- elements: 42 where a Map/List is expected (map)
- decodeTissueNucleus<int> with a String element throws decode error
- decodeTissueNucleus (dynamic E) on mixed elements succeeds
- malformed config raises decode error on field config
- skippedReport remains reachable after a lenient cast drop
- capacity -2 is rejected (was silently accepted)
- lenient mode also rejects capacity -2 (structural)
- capacity 0 is valid (edge pin)
- malformed testRule tag includes the offending value
- version 1.0.1 is rejected (was silently accepted)
- version 1.5.0 is rejected (was silently accepted)
- version 1.0.0 still decodes (compat)

### File 11: fuzz_test.dart (3 tests)

| Category (group) | Tests in file |
|------------------|--------------:|
| *(all groups)* | 3 |
| decode fuzz | |
| encode fuzz | |
| crash isolation | |

**Tests**

- seed $seed: malformed wires fail only as 
- seed $seed: random user values never crash strict or lenient 
- mutated wires never crash an isolate

### File 12: source_pattern_test.dart (3 tests)

| Category (group) | Tests in file |
|------------------|--------------:|
| *(all groups)* | 3 |

**Tests**

- no TissueNucleusNotSerializable is swallowed by a catch-all
- detector self-check: recognizes the swallowed-throw pattern 
- decoder casts all go through _castOrDecodeError (cast gate)

### File 13: isolation_test.dart (4 tests)

| Category (group) | Tests in file |
|------------------|--------------:|
| *(all groups)* | 4 |

**Tests**

- registry tag survives a single register/lookup
- codec round-trip does not leak registry state
- parallel isolates do not share the registry
- main isolate did not inherit the other isolate\

### File 14: ofat_test.dart (5 tests)

| Category (group) | Tests in file |
|------------------|--------------:|
| *(all groups)* | 5 |
| OFAT | |
| OFAT — decode-side perturbations | |

**Tests**

- case count is in the expected range
- registered:missing strict throws, lenient falls back readOnly
- unresolvable bind id decodes as null in both modes
- unresolvable Cell element becomes null for list (both modes)
- unresolvable Cell key for map: strict throws, lenient drops entry

### File 15: pairwise_test.dart (1 tests)

| Category (group) | Tests in file |
|------------------|--------------:|
| *(all groups)* | 1 |
| pairwise | |

**Tests**

- case count is in the expected range

### File 16: property_test.dart (0 tests)

| Category (group) | Tests in file |
|------------------|--------------:|
| *(all groups)* | 0 |
| P1 — round-trip preserves observable state | |
| P2 — byte identity / idempotence | |
| P3 — strictness contract | |
| P4 — decoder error uniformity | |

**Tests**


### File 17: record_round_trip_test.dart (7 tests)

| Category (group) | Tests in file |
|------------------|--------------:|
| *(all groups)* | 7 |
| record round-trip fidelity (documented limitation) | |

**Tests**

- (1,) decodes as [1]
- (1, 2) decodes as [1, 2]
- (1, 2, 3) decodes as [1, 2, 3]
- nested (1, (2, 3)) decodes as [1, [2, 3]]
- a record used as a value element decodes as a List as well
- a List that looks like a record stays a List (no heuristics)
- record-shaped user re-encodes stably as a List (byte identity)

### File 18: registry_test.dart (6 tests)

| Category (group) | Tests in file |
|------------------|--------------:|
| *(all groups)* | 6 |
| resolver prefix convention | |

**Tests**

- resolver receives the full registered: tag
- allowAll/readOnly tags never reach the resolver
- bareKeyOf strips the prefix and is idempotent
- tagOf returns the bare key
- a bareKeyOf-delegating resolver resolves end-to-end
- size reflects register/unregister counts

### File 19: round_trip_test.dart (0 tests)

| Category (group) | Tests in file |
|------------------|--------------:|
| *(all groups)* | 0 |
| baseline round-trip | |

**Tests**


### File 20: sentinels_test.dart (11 tests)

| Category (group) | Tests in file |
|------------------|--------------:|
| *(all groups)* | 11 |
| sentinel semantics | |

**Tests**

- nucleusNullTestRule widens to allowAll; null keeps the wire rule
- nucleusNullBind strips the bind; null keeps the wire bind
- nucleusNullContainer resets growableFalse list to growableTrue
- nucleusNullContainer resets identitySet set to set
- nucleusNullContainer resets identityMap map to map
- nucleusNullContainer on queue and value is an idempotent default
- nucleusNullUser strips metadata; null keeps the wire user
- nucleusNullElements reconstructs empty collections
- nucleusNullCapacity reconstructs an unlimited queue
- nucleusNullValue reconstructs a null value
- every sentinel is distinguishable from null

### File 21: skip_provenance_test.dart (9 tests)

| Category (group) | Tests in file |
|------------------|--------------:|
| *(all groups)* | 9 |
| __decode_skipped__ provenance | |
| skip-wrapper marker | |

**Tests**

- fresh encode → decode → encode: identical, no __decode_skipped__
- lenient encode records __skipped__; re-encode preserves it
- decode-side skip is re-emitted as __decode_skipped__
- decode → encode → decode → encode is byte-identical
- malformed __decode_skipped__ raises a field-scoped decode error
- entries without a field key are ignored (forward-compat)
- user value (1, {wire: 1}) without marker is NOT unwrapped
- a marked wrapper is unwrapped as expected
- the decoder stamps the marker on its wrapper

### File 22: strict_throws_test.dart (15 tests)

| Category (group) | Tests in file |
|------------------|--------------:|
| *(all groups)* | 15 |
| encodeTissueNucleus strict gates | |
| lenient-mode security | |

**Tests**

- custom TissueReceptor throws field: receptor
- anonymous TestTissue throws field: testRule
- EphemeralPolicy throws field: policy
- custom Container throws field: container
- Cell element with empty id throws field: elements
- non-JSON element throws field: elements
- bind with empty id throws field: bind
- non-JSON user throws field: user
- strict encoding has no __skipped__ field
- TissueNucleusNotSerializable.toString names the lenient escape hatch
- default lenientFallbackTestRule is readOnly (fail-closed)
- allowAll requires an explicit opt-in
- strict decode of a lenient encoding does not widen permissions
- skippedReport is present when a rule was substituted
- unresolved registered tag in lenient decode fails closed

### File 23: synapses_test.dart (4 tests)

| Category (group) | Tests in file |
|------------------|--------------:|
| *(all groups)* | 4 |
| synapses closed-enum semantics | |

**Tests**

- Synapses.enabled encodes as enabled
- Synapses.disabled encodes as disabled
- a user-constructed Synapses is normalized to enabled semantics
- enabled and disabled round-trip unchanged

### File 24: tissue_from_json_test.dart (23 tests)

| Category (group) | Tests in file |
|------------------|--------------:|
| *(all groups)* | 23 |
| Tissue.fromJson — decode basics | |
| Tissue.fromJson — rule handling | |
| Tissue.fromJson — overrides | |
| Tissue.fromJson — error surface | |

**Tests**

- decodes a list wire into a generic Tissue with the wire elements
- preserves the wire testRule
- preserves the wire context
- decodes every shape-specific wire kind
- resolves cell elements through the resolver
- unresolved cell elements become null (nullable E)
- a registered rule on the wire resolves and stays usable
- testRule override wins over the wire
- nucleusNullTestRule override widens to allowAll
- strict mode throws on an unresolvable rule
- lenient mode falls back to readOnly and reports the skip
- a custom generic lenient fallback is used and stays identical
- a custom generic lenient fallback works for every wire kind
- overrides suppress the onSkipped report
- context override wins
- elements override replaces the wire elements
- nucleusNullElements reconstructs an empty tissue
- bind overrides decode without errors
- user overrides decode without errors
- a document without __nucleus__ throws TissueNucleusDecodeError
- an unsupported wire version throws TissueNucleusDecodeError
- a non-map json argument is rejected by the parameter type
- a lenient wire carrying __skipped__ decodes and reports it

### File 25: traversal_safety_test.dart (25 tests)

| Category (group) | Tests in file |
|------------------|--------------:|
| *(all groups)* | 25 |
| cycle detection on encode | |
| depth limiting on encode | |
| depth limiting on decode | |

**Tests**

- cyclic List in user throws (strict, field: user)
- cyclic List in user substitutes null with a trail (lenient)
- cyclic Map in user throws (strict)
- cyclic List as a value element throws (field: elements)
- cyclic List in a context dimension throws (field: context)
- shared-but-acyclic values encode with both references
- shared-but-acyclic map values encode with both references
- (1, [2, 3]) record containing a list encodes fine
- (1, cyclicList) detects the cycle through the list
- cyclic input does not crash the isolate
- 10-level nested user encodes fine
- maxDepth: 1 permits one container
- maxDepth: 1 rejects two containers (boundary pin)
- maxDepth: 2 permits two containers
- explicit maxDepth: 5 rejects 6 levels (parameter works)
- lenient records user in __skipped__ on depth failure
- deep value element raises field: elements
- deep context dimension raises field: context
- default limit still throws at 1001 levels (no stack overflow)
- 10-level nested user decodes fine
- maxDepth: 5 + 6-level user raises field: user
- deep elements (value kind) raises field: elements
- deep context value raises field: context
- lenient mode still throws for structural depth
- caller-constructed cycle reaches the depth limit

### File 26: typed_decode_test.dart (11 tests)

| Category (group) | Tests in file |
|------------------|--------------:|
| *(all groups)* | 11 |
| typed decodes | |
| _jsonDecodeValue<E> fast path is pinned | |

**Tests**

- decodeTissueNucleus<int> on [1, 2, 3] returns an int nucleus
- decodeTissueNucleus<int> on [1, 
- decodeTissueNucleus<String> on strings works
- typed map values: decodeTissueNucleus<int> on a map wire works
- typed set, queue, and value decodes work
- dynamic decode is unchanged (regression guard)
- empty element lists work for all five kinds with a concrete E
- decodeTissueNucleus<Never> on empty input succeeds; non-empty throws
- TissueNucleusList.fromJson path works with typed elements
- dynamic E round-trips a nested map deep-equal
- concrete Map E raises TissueNucleusDecodeError (fast path pinned)

### File 27: unmodifiable_test.dart (9 tests)

| Category (group) | Tests in file |
|------------------|--------------:|
| *(all groups)* | 9 |
| unmodifiable rule semantics | |
| deputy and unmodifiable flattening (ported from legacy suite) | |

**Tests**

- .unmodifiable view of an allowAll source encodes as readOnly
- .unmodifiable view flattens an inherited registered rule 
- a local rule on an unmodifiable nucleus throws in strict mode
- a local rule on an unmodifiable nucleus collapses with a trail 
- a local readOnly rule encodes as readOnly without a trail
- decoding a readOnly wire yields TestTissue.readOnly (unchanged)
- serialising a deputy flattens to a standalone tissue
- serialising an unmodifiable view produces a readOnly tissue
- unmodifiable queue round-trips as a standalone readOnly queue

### File 28: batch_metadata_preserved_test.dart (2 tests)

| Category (group) | Tests in file |
|------------------|--------------:|
| *(all groups)* | 2 |
| TissuePulse.batch metadata | |

**Tests**

- priority survives batching
- a batch is a composite of its events

### File 29: dispatch_rejects_unknown_test.dart (2 tests)

| Category (group) | Tests in file |
|------------------|--------------:|
| *(all groups)* | 2 |
| Unmodifiable dispatch rejects unknown functions | |

**Tests**

- unmodifiable value apply with an unknown function does not run it
- unmodifiable list apply with an unknown function does not run it

### File 30: test_tissue_user_propagation_test.dart (3 tests)

| Category (group) | Tests in file |
|------------------|--------------:|
| *(all groups)* | 3 |
| TestTissue metadata propagation | |

**Tests**

- user metadata reaches the rule
- chain preserves parent and user
- composed chain consults both rules

### File 31: tissue_list_create_growable_test.dart (3 tests)

| Category (group) | Tests in file |
|------------------|--------------:|
| *(all groups)* | 3 |
| TissueList growable contracts | |

**Tests**

- TissueListNucleus.create defaults to growable
- Container.list is treated as the growable alias
- growable: false produces a fixed-length list

### File 32: tissue_set_from_nucleus_cast_test.dart (4 tests)

| Category (group) | Tests in file |
|------------------|--------------:|
| *(all groups)* | 4 |
| fromNucleus accepts public nucleus types | |

**Tests**

- TissueSet.fromNucleus accepts a created nucleus
- TissueMap.fromNucleus accepts a created nucleus
- TissueList.fromNucleus accepts a created nucleus
- TissueValue.fromNucleus accepts a created nucleus

### File 33: unmodifiable_is_live_test.dart (8 tests)

| Category (group) | Tests in file |
|------------------|--------------:|
| *(all groups)* | 8 |
| UnmodifiableTissue is live | |

**Tests**

- base .unmodifiable reflects source mutations
- .view with unmodifiableElement: true reflects source mutations
- deep projection: unmodifiableElement projects child cells
- map view reflects source mutations
- set view reflects source mutations
- queue view reflects source mutations
- value view reflects source mutations
- a read-only deputy reflects source mutations

### File 34: test_tissue_chain_test.dart (12 tests)

| Category (group) | Tests in file |
|------------------|--------------:|
| *(all groups)* | 12 |
| TestTissue.chain — null strategy(parent preservation) | |
| TestTissue.chain — strategy variants(chain parity) | |
| TestTissue.chain — composition and edges | |

**Tests**

- chain([r]) validates as r
- chain([r], parent: p) validates as r then p
- chain([r], user: u) keeps the stored user and validates as r
- chain([r], parent: p, user: u) validates as r then p
- chain([r], strategy: s) honors the strategy only
- chain([r], strategy: s, parent: p) evaluates strategy then parent
- chain([r], strategy: s, user: u) passes user to the strategy
- chain([r], strategy: s, parent: p, user: u) preserves all three
- chain([r]) + p composes as r then p (operator path unchanged)
- chain([]) validates as allowAll semantics
- chain([], strategy: s) honors the strategy
- element with an empty chain returns true — allowAll semantics 

### File 35: value_container_test.dart (1 tests)

| Category (group) | Tests in file |
|------------------|--------------:|
| *(all groups)* | 1 |
| ValueContainer.value bypass pin | |

**Tests**

- direct container mutation skips the testRule gate

### File 36: tissue_apply_command_test.dart (4 tests)

| Category (group) | Tests in file |
|------------------|--------------:|
| *(all groups)* | 4 |
| Tissue Apply command model | |

**Tests**

- execute routes through the dispatch engine and returns accepted
- execute stages into a transaction and commits atomically
- execute with compensation rolls back through the command model
- execute on an unmodifiable view returns rejected

### File 37: tissue_async_rule_test.dart (22 tests)

| Category (group) | Tests in file |
|------------------|--------------:|
| *(all groups)* | 22 |
| async TestTissue rules on TissueList | |
| async TestTissue rules on TissueSet | |
| async TestTissue rules on TissueMap | |
| async TestTissue rules on TissueQueue | |
| async TestTissue rules on TissueValue | |

**Tests**

- issue repro: async.add applies the mutation before completing
- async.add rejects elements that fail the async rule
- async.add completes only after the rule resolves
- sync add throws UnsupportedError instead of silently dropping
- sync batch addAll throws before partially applying anything
- async.addAll applies permitted elements in order
- async.remove applies the rule and reports the outcome
- async.removeAt applies the rule before removing
- async.removeAt throws UnsupportedError when the rule rejects
- apply gateway awaits async rules
- txApply commit awaits async rules
- sync setValueAt throws UnsupportedError with an async rule
- async.add applies the rule before completing
- sync add throws UnsupportedError instead of silently dropping
- async.put applies the rule before completing
- sync put throws UnsupportedError instead of silently dropping
- async.update awaits the rule and returns the new value
- async.add applies the rule before completing
- sync add throws UnsupportedError instead of silently dropping
- async.removeFirst awaits the rule and returns the element
- async.set applies the rule before completing
- sync set throws UnsupportedError instead of silently dropping

### File 38: tissue_container_test.dart (5 tests)

| Category (group) | Tests in file |
|------------------|--------------:|
| *(all groups)* | 5 |
| Container strategies | |

**Tests**

- create without elements builds an empty persistent store
- create with elements initialises the persistent store
- init delegates to the strategy create function
- add operates on a transient store
- remove operates on a transient store

### File 39: tissue_list_test.dart (49 tests)

| Category (group) | Tests in file |
|------------------|--------------:|
| *(all groups)* | 49 |
| TissueList factories | |
| TissueList read operations | |
| TissueList mutations | |
| TissueListNucleus factories | |
| TissueList.unmodifiable | |
| TissueList.deputy | |
| ModifiableListAsync | |
| TissueList.apply + Cell.txApply integration | |

**Tests**

- primary factory creates an empty reactive list
- of factory populates from an iterable
- fromNucleus populates elements
- create builds a list from explicit parameters
- growable false creates a fixed-length list
- operator [] and length
- elementAt, contains and indexOf
- first, last and toList
- structural equality, hashCode and toString
- cell metadata
- operator []= and setValueAt update elements
- add and addAll append elements
- remove returns true only when present
- removeWhere and retainWhere filter elements
- clear empties the list
- fillRange overwrites a range
- insert and insertAll shift elements
- removeAt and removeLast return removed elements
- removeRange deletes a range
- replaceRange substitutes elements
- setAll and setRange overwrite positions
- sort orders elements
- shuffle keeps elements
- length setter truncates or expands
- apply gateway dispatches whitelisted functions
- apply rejects non-whitelisted functions
- operator + concatenates two lists
- adding Cell values establishes reactive links
- create returns a reusable blueprint
- clone produces an independent nucleus
- evolve produces a deputy nucleus
- unmodifiable getter returns a read-only view
- unmodifiable view rejects mutations
- standalone UnmodifiableTissueList factory
- view factory with unmodifiableElement false
- fromNucleus populates elements
- create factory
- deputy shares principal storage and equality
- nested deputies
- deputy of an unmodifiable view works
- async setValueAt updates the list
- async mutations mirror the synchronous API
- unmodifiable async facade rejects every mutation
- stages list.add through apply and commits atomically
- apply with tx returns null and does not mutate before commit
- body failure rolls back staged mutations
- compensates unexecuted stages with compensateIfNotExecuted
- rejects functions outside the modifiable whitelist at enqueue
- enqueued compensation commits when the staged apply succeeds

### File 40: tissue_map_test.dart (63 tests)

| Category (group) | Tests in file |
|------------------|--------------:|
| *(all groups)* | 63 |
| TissueMap factories | |
| TissueMap read operations | |
| TissueMap mutations | |
| TissueMapNucleus factories | |
| TissueMap.unmodifiable | |
| TissueMap.deputy | |
| TissueMapBase direct subclass | |
| ModifiableMapAsync | |
| TissueMap.apply + Cell.txApply integration | |

**Tests**

- primary factory creates an empty reactive map
- from factory copies a Dart map
- fromEntries factory ingests entries
- identity factory creates an identity-keyed map
- fromNucleus populates entries
- create builds a map from explicit parameters
- operator [] and containsKey
- containsValue
- keys, values and entries
- structural equality, hashCode and toString
- cell metadata
- operator []= and add associate keys
- operator []= and put replace existing keys
- add remains strict append-only after put
- put and []= emit elementAdded on insert and entryUpdated on replace
- put validates replacements through the test rule
- put replaces Cell values and reports the swap
- put is whitelisted and routable through apply
- addAll adds entries from a map
- addEntries adds entries from an iterable
- putIfAbsent returns existing or inserts missing
- update mutates existing values
- update with ifAbsent inserts missing keys
- updateAll applies a function to every entry
- remove returns the removed value or null
- removeWhere removes matching entries
- clear empties the map
- adding Cell values establishes reactive links
- update on a missing key without ifAbsent throws StateError
- fromNucleus links initial Cell values
- add and remove can be invoked through the apply gateway
- apply rejects functions outside the modifiable whitelist
- create returns a reusable blueprint
- clone produces an independent nucleus
- evolve produces a deputy nucleus
- unmodifiable getter returns a read-only view
- unmodifiable view rejects every mutation
- standalone UnmodifiableTissueMap factory
- view factory with unmodifiableElement false
- fromNucleus populates entries
- fromNucleus with unmodifiableElement false
- create factory
- projects child cells as unmodifiable elements
- deputy shares principal storage and equality
- nested deputies
- deputy of an unmodifiable view works
- deputy put and []= replace through shared storage
- readOnly deputy still rejects mutations
- base deputy member is exercised
- async add and addAll
- async put inserts and replaces
- async addEntries and putIfAbsent
- async remove and removeWhere
- async update and updateAll
- async clear
- unmodifiable async facade rejects every mutation
- stages map.add through apply and commits atomically
- apply with tx returns null and does not mutate before commit
- put stages through apply and commits atomically
- body failure rolls back staged mutations
- compensates unexecuted stages with compensateIfNotExecuted
- rejects functions outside the modifiable whitelist at enqueue
- enqueued compensation commits when the staged apply succeeds

### File 41: tissue_pulse_test.dart (26 tests)

| Category (group) | Tests in file |
|------------------|--------------:|
| *(all groups)* | 26 |
| TissuePulse.batch and CollectiveTissuePulse | |
| TissuePulse evolution | |
| TissuePulse shell | |
| TissuePulse unmodifiable | |
| TissueEvent classification | |
| groupBy utility | |

**Tests**

- batch creates a collective from events
- empty batch remains a collective
- CollectiveTissuePulse.from wraps events
- CollectiveTissuePulse.governed overrides metadata
- plus operator flattens collectives
- plus branches with collective and foreign types
- collective exposes shell, evolution, source, root and unmodifiable
- withStep creates a chain
- evolve creates an evolved event
- evolved plus builds a collective
- chained steps accumulate trace
- evolved events exercise the tissue event mixin
- shell getter returns a TissueEventShell
- shell iterator yields itself
- shell rejects addition, evolution and steps
- shell scrutinize returns the underlying event
- unmodifiable getter returns a read-only projection
- UnmodifiableTissuePulse factory
- unmodifiable derives new events without mutating
- unmodifiable plus builds a collective
- unmodifiable forwards shell and root
- list add emits elementAdded with payload
- list remove emits elementRemoved with payload
- value set emits elementUpdated record
- groups elements by key
- handles empty iterable

### File 42: tissue_queue_test.dart (40 tests)

| Category (group) | Tests in file |
|------------------|--------------:|
| *(all groups)* | 40 |
| TissueQueue factories | |
| TissueQueue read operations | |
| TissueQueue mutations | |
| TissueQueueNucleus factories | |
| TissueQueue.unmodifiable | |
| TissueQueue.deputy | |
| ModifiableQueueAsync | |
| TissueQueue.apply + Cell.txApply integration | |

**Tests**

- primary factory creates an empty reactive queue
- of factory populates from an iterable
- capacity bounds the queue
- fromNucleus populates elements
- create builds a queue from explicit parameters
- first, last, length and contains
- toList preserves FIFO order
- cast converts element type
- structural equality and toString
- cell metadata
- add, addFirst and addLast insert elements
- addAll appends elements
- remove returns true only when present
- removeFirst and removeLast return removed elements
- removeWhere and retainWhere filter elements
- clear empties the queue
- apply gateway dispatches whitelisted functions
- single-element batch mutations notify
- adding Cell values establishes reactive links
- create returns a reusable blueprint
- clone produces an independent nucleus
- evolve produces a deputy nucleus
- unmodifiable getter returns a read-only view
- unmodifiable view cast preserves elements
- unmodifiable view rejects mutations
- standalone UnmodifiableTissueQueue factory
- fromNucleus populates elements
- create factory
- deputy shares principal storage and equality
- nested deputies
- deputy of an unmodifiable view works
- async add and addAll
- async remove and clear
- unmodifiable async facade rejects mutations
- stages queue.add through apply and commits atomically
- apply with tx returns null and does not mutate before commit
- body failure rolls back staged mutations
- compensates unexecuted stages with compensateIfNotExecuted
- accepts functions outside the modifiable whitelist; gate decides
- enqueued compensation commits when the staged apply succeeds

### File 43: tissue_receptor_test.dart (17 tests)

| Category (group) | Tests in file |
|------------------|--------------:|
| *(all groups)* | 17 |
| TissueReceptor.passThrough | |
| TissueReceptor factory | |
| TissueReceptorBase.call | |

**Tests**

- is a const singleton with terminal behaviour
- call forwards the pulse unchanged
- primary factory wraps an instruction
- instruction factory stores user metadata
- pipeline factory wires all stages
- pipeline reaction and error boundaries
- clone produces an unactivated copy
- async getter returns a ReceptorAsync adapter
- returns null when not activated
- forwards non-tissue pulses to the pipeline
- synchronises elementAdded from another tissue
- synchronises elementRemoved from another tissue
- synchronises collective batches
- partial sync returns single applied event
- partial sync returns batch of applied events
- synchronises elementUpdated into a list of cells
- partial sync returns applied events only

### File 44: tissue_resolvers_test.dart (20 tests)

| Category (group) | Tests in file |
|------------------|--------------:|
| *(all groups)* | 20 |
| TissueResolver — class contract | |
| Widening proof — CellResolver accepted everywhere | |
| Element and bind resolution under the new class | |

**Tests**

- TissueResolver is a CellResolver
- TissueResolver delegates to the wrapped function
- TissueResolver.call delegates to resolveCell
- TissueResolver can be constructed from a top-level function
- TissueResolver can be subclassed
- decodeTissueNucleus accepts FunctionCellResolver
- decodeTissueNucleus accepts TissueResolver
- Tissue.fromJson accepts FunctionCellResolver
- TissueList.fromJson accepts FunctionCellResolver
- TissueSet.fromJson accepts FunctionCellResolver
- TissueMap.fromJson accepts FunctionCellResolver
- TissueQueue.fromJson accepts FunctionCellResolver
- TissueValue.fromJson accepts FunctionCellResolver
- one TissueResolver instance serves both factories
- TissueResolver resolves Cell elements (list)
- TissueResolver resolves Map values
- TissueResolver resolves bind
- an unresolved Cell element becomes null (nullable E)
- an unresolved Map value throws in strict, skips in lenient
- an unresolved bind becomes null in both modes

### File 45: tissue_set_test.dart (51 tests)

| Category (group) | Tests in file |
|------------------|--------------:|
| *(all groups)* | 51 |
| TissueSet factories | |
| TissueSet read operations | |
| TissueSet mutations | |
| TissueSetNucleus factories | |
| TissueSet.unmodifiable | |
| TissueSet.deputy | |
| ModifiableSetAsync | |
| TissueSet.apply + Cell.txApply integration | |

**Tests**

- primary factory deduplicates initial elements
- empty factory creates an empty reactive set
- of factory builds from an iterable
- from factory casts dynamic elements
- identity factory creates an identity-based set
- governed testRule is preserved and enforced
- fromNucleus populates elements
- create builds a set from explicit parameters
- create with identity container
- contains and lookup
- containsAll
- toSet returns a plain Set copy
- structural equality, hashCode and toString
- cell metadata
- add returns true for new elements and false for duplicates
- addAll adds valid elements
- remove returns true when present and false otherwise
- removeAll removes contained elements
- removeWhere removes matching elements
- retainAll keeps only contained elements
- retainWhere keeps matching elements
- clear empties the set
- mutations on empty set are safe
- add and remove can be invoked through apply gateway
- apply rejects functions outside the modifiable whitelist
- create returns a reusable blueprint
- clone produces an independent nucleus
- evolve produces a deputy nucleus
- unmodifiable getter returns a live read-only view
- unmodifiable view rejects mutations silently
- standalone UnmodifiableTissueSet factory
- standalone with unmodifiableElement false
- view factory with unmodifiableElement false
- fromNucleus populates elements
- fromNucleus with unmodifiableElement false
- create factory
- projects child cells as unmodifiable elements
- deputy shares principal storage and equality
- nested deputies
- deputy of an unmodifiable view works
- async add and addAll
- async remove and removeAll
- async retain and removeWhere
- async clear
- unmodifiable async facade rejects every mutation
- stages set.add through apply and commits atomically
- apply with tx returns null and does not mutate before commit
- body failure rolls back staged mutations
- compensates unexecuted stages with compensateIfNotExecuted
- rejects functions outside the modifiable whitelist at enqueue
- enqueued compensation commits when the staged apply succeeds

### File 46: tissue_test.dart (35 tests)

| Category (group) | Tests in file |
|------------------|--------------:|
| *(all groups)* | 35 |
| Tissue primary factory | |
| Tissue.governed | |
| Tissue.empty | |
| TissueNever sentinel | |
| Tissue.fromNucleus and Tissue.create | |
| Tissue.deputy | |
| Tissue.unmodifiable (view) | |
| UnmodifiableTissue factories | |
| TissueBase members (direct subclass) | |

**Tests**

- creates a populated iterable tissue
- delegates iterable operations to the container
- exposes cell governance metadata
- unmodifiable of a mutable _Tissue returns itself
- modifiable manifest is empty and async handle is available
- structural equality, hashCode and toString
- auto-links initial elements that are cells
- creates a governed tissue with a custom validation rule
- accepts a custom receptor and synapses
- default empty returns a mutable empty _Tissue
- empty with a bind creates an empty bound tissue
- empty with disabled synapses returns the TissueNever sentinel
- reports terminal and invalidated state
- modifiable is empty and unmodifiable returns itself
- apply is a no-op returning null
- deputy returns itself
- async handle is available
- iterator yields nothing
- operator + returns the other operand
- fromNucleus populates initial elements
- create builds a tissue from explicit parameters
- create without elements builds an empty tissue
- creates a deputy sharing the principal storage
- creates nested deputies
- creates a live read-only projection sharing storage
- projects child cells as unmodifiable elements
- view with unmodifiableElement false still shares storage
- deputy of an unmodifiable view works
- standalone unmodifiable tissue holds fixed elements
- standalone unmodifiable tissue with unmodifiableElement false
- fromNucleus populates elements
- fromNucleus with unmodifiableElement false
- fromNucleus links cells when elements are identical to the bind
- base equality, hashCode, iterator and toString
- unmodifiable branch of base equality is exercised

### File 47: tissue_to_cell_test.dart (2 tests)

| Category (group) | Tests in file |
|------------------|--------------:|
| *(all groups)* | 2 |
| cross-package integration — Tissue → JSON → Cell / Tissue | |

**Tests**

- kind $kind round-trips both ways with one resolver
- an unmodifiable list wire demotes with readOnly semantics

### File 48: tissue_value_test.dart (28 tests)

| Category (group) | Tests in file |
|------------------|--------------:|
| *(all groups)* | 28 |
| TissueValue factories | |
| TissueValue reads and writes | |
| TissueValueNucleus factories | |
| TissueValue.unmodifiable | |
| TissueValue.deputy | |
| TissueValue async | |
| TissueValue transaction | |

**Tests**

- primary factory creates a reactive value
- empty factory creates a null value
- fromNucleus populates value
- create builds a value from explicit parameters
- value setter and getter
- set returns false for identical value
- equality compares underlying value
- numeric comparison operators
- comparisons accept TissueValue operands
- Cell values are linked and unlinked
- cell metadata and apply
- create returns a reusable blueprint
- clone produces an independent nucleus
- evolve produces a deputy nucleus
- unmodifiable getter returns a read-only view
- unmodifiable view rejects mutations
- standalone UnmodifiableTissueValue factory
- view factory
- fromNucleus populates value
- create factory
- deputy shares principal storage and equality
- deputy of an unmodifiable view works
- nested deputies
- async set updates the value
- unmodifiable async set returns false and value is readable
- Cell.transaction treats a TissueValue as a plain cell, 
- commit validation failure leaves the TissueValue unchanged
- unmodifiable TissueValue rejects transaction commits

### File 49: tissue_vs_cell_differential_test.dart (2 tests)

| Category (group) | Tests in file |
|------------------|--------------:|
| *(all groups)* | 2 |
| differential — tissue nucleus vs demoted cell | |

**Tests**

- governance facts match for a bound list
- an unmodifiable view collapses to readOnly on both sides

### File 50: user_ask_acceptance_test.dart (3 tests)

| Category (group) | Tests in file |
|------------------|--------------:|
| *(all groups)* | 3 |
| the original ask — Tissue JSON to Cell | |

**Tests**

- Tissue JSON decodes to Cell via Cell.fromJson
- the same JSON decodes to a Tissue via TissueList.fromJson
- one resolver, two factories — same JSON, both decode

---

## Runtime Verification Status

Working directory: `packages/cell_tissue` (package-relative; host paths omitted).

If tests are named `test_*.dart` instead of `*_test.dart`, `dart test` with
no path finds nothing. Pass explicit files:

```bash
dart pub get
dart test \
  test/ai_guide_examples_test.dart \
  test/ai_preflight_test.dart \
  test/api_chooser_up_to_date_test.dart \
  test/guide_howto_memory_test.dart \
  test/seam_test.dart \
  test/test_tissue_test.dart \
  test/byte_identity_test.dart \
  test/compatibility_test.dart \
  test/context_throw_test.dart \
  test/decode_error_test.dart \
  test/fuzz_test.dart \
  test/source_pattern_test.dart \
  test/isolation_test.dart \
  test/ofat_test.dart \
  test/pairwise_test.dart \
  test/property_test.dart \
  test/record_round_trip_test.dart \
  test/registry_test.dart \
  test/round_trip_test.dart \
  test/sentinels_test.dart \
  test/skip_provenance_test.dart \
  test/strict_throws_test.dart \
  test/synapses_test.dart \
  test/tissue_from_json_test.dart \
  test/traversal_safety_test.dart \
  test/typed_decode_test.dart \
  test/unmodifiable_test.dart \
  test/batch_metadata_preserved_test.dart \
  test/dispatch_rejects_unknown_test.dart \
  test/test_tissue_user_propagation_test.dart \
  test/tissue_list_create_growable_test.dart \
  test/tissue_set_from_nucleus_cast_test.dart \
  test/unmodifiable_is_live_test.dart \
  test/test_tissue_chain_test.dart \
  test/value_container_test.dart \
  test/tissue_apply_command_test.dart \
  test/tissue_async_rule_test.dart \
  test/tissue_container_test.dart \
  test/tissue_list_test.dart \
  test/tissue_map_test.dart \
  test/tissue_pulse_test.dart \
  test/tissue_queue_test.dart \
  test/tissue_receptor_test.dart \
  test/tissue_resolvers_test.dart \
  test/tissue_set_test.dart \
  test/tissue_test.dart \
  test/tissue_to_cell_test.dart \
  test/tissue_value_test.dart \
  test/tissue_vs_cell_differential_test.dart \
  test/user_ask_acceptance_test.dart
```

### Last `dart test`

| Passed | Failed | Skipped | Exit |
|-------:|-------:|--------:|-----:|
| 767 | 43 | 0 | 1 |

Status: **red**.

<details><summary>tail of test log</summary>

```
imal example runs and exits 0                                                                                                               
00:03 +755 -42: test/ai_guide_examples_test.dart: every minimal example runs and exits 0                                                                                                               
00:03 +756 -42: test/ai_guide_examples_test.dart: every minimal example runs and exits 0                                                                                                               
00:03 +757 -42: test/ai_guide_examples_test.dart: every minimal example runs and exits 0                                                                                                               
00:03 +757 -43: test/tissue_value_test.dart: TissueValue async unmodifiable async set returns false and value is readable [E]                                                                          
  NoSuchMethodError: Class '_UnmodifiableModifiableValueAsync<int>' has no instance getter 'snapshot'.
  Receiver: Instance of '_UnmodifiableModifiableValueAsync<int>'
  Tried calling: snapshot
  dart:core                           Object.noSuchMethod
  test\tissue_value_test.dart 286:26  main.<fn>.<fn>
  

To run this test again: D:\opt\flutter\flutter-3.41.9\bin\cache\dart-sdk\bin\dart.exe test test/tissue_value_test.dart -p vm --plain-name "TissueValue async unmodifiable async set returns false and value is readable"

00:03 +758 -43: test/ai_guide_examples_test.dart: every minimal example runs and exits 0                                                                                                               
00:03 +759 -43: test/ai_guide_examples_test.dart: every minimal example runs and exits 0                                                                                                               
00:03 +760 -43: test/ai_guide_examples_test.dart: every minimal example runs and exits 0                                                                                                               
00:03 +761 -43: test/ai_guide_examples_test.dart: every minimal example runs and exits 0                                                                                                               
00:03 +762 -43: test/ai_guide_examples_test.dart: every minimal example runs and exits 0                                                                                                               
00:03 +763 -43: test/ai_guide_examples_test.dart: every minimal example runs and exits 0                                                                                                               
00:03 +764 -43: test/ai_guide_examples_test.dart: every minimal example runs and exits 0                                                                                                               
00:03 +765 -43: test/tissue/codec/fuzz/fuzz_test.dart: encode fuzz seed 2024: random user values never crash strict or lenient encode (2000 iterations)                                                
00:03 +766 -43: test/tissue/codec/fuzz/fuzz_test.dart: encode fuzz seed 2024: random user values never crash strict or lenient encode (2000 iterations)                                                
00:03 +766 -43: test/tissue/codec/fuzz/fuzz_test.dart: crash isolation mutated wires never crash an isolate                                                                                            
00:03 +767 -43: test/tissue/codec/fuzz/fuzz_test.dart: crash isolation mutated wires never crash an isolate                                                                                            
00:03 +767 -43: Some tests failed.                                                                                                                                                                     

Consider enabling the flag chain-stack-traces to receive more detailed exceptions.
For example, 'dart test --chain-stack-traces'.
```

</details>

### Line Coverage (`lib/`)

**Overall: 2395 / 3289 lines = 72.8%**

| File | Hit | Found | Line % |
|------|----:|------:|-------:|
| `lib/src/internal/tissue_container.dart` | 10 | 10 | 100.0 |
| `lib/src/test_tissue.dart` | 33 | 33 | 100.0 |
| `lib/src/tissue.dart` | 8 | 8 | 100.0 |
| `lib/src/tissue_receptor.dart` | 8 | 8 | 100.0 |
| `lib/src/internal/tissue_list.dart` | 440 | 445 | 98.9 |
| `lib/src/internal/tissue_set.dart` | 275 | 279 | 98.6 |
| `lib/src/internal/tissue_map.dart` | 428 | 442 | 96.8 |
| `lib/src/tissue_set.dart` | 22 | 23 | 95.7 |
| `lib/src/internal/tissue_queue.dart` | 313 | 328 | 95.4 |
| `lib/src/internal/tissue_pulse.dart` | 96 | 102 | 94.1 |
| `lib/src/tissue_map.dart` | 14 | 15 | 93.3 |
| `lib/src/tissue_value.dart` | 14 | 15 | 93.3 |
| `lib/src/tissue_queue.dart` | 13 | 14 | 92.9 |
| `lib/src/internal/tissue_receptor.dart` | 59 | 65 | 90.8 |
| `lib/src/tissue_list.dart` | 14 | 16 | 87.5 |
| `lib/src/tissue_nucleus.dart` | 6 | 7 | 85.7 |
| `lib/src/internal/tissue_value.dart` | 172 | 205 | 83.9 |
| `lib/src/internal/tissue.dart` | 132 | 161 | 82.0 |
| `lib/src/internal/test_tissue.dart` | 31 | 40 | 77.5 |
| `lib/src/tissue_container.dart` | 94 | 130 | 72.3 |
| `lib/src/internal/tissue_nucleus.dart` | 189 | 289 | 65.4 |
| `lib/src/tissue_pulse.dart` | 22 | 39 | 56.4 |
| `lib/src/instruction/ai_tissue_command_domain.dart` | 2 | 262 | 0.8 |
| `lib/src/instruction/ai_tissue_command.dart` | 0 | 282 | 0.0 |
| `lib/src/instruction/ai_tissue_command_domain_io.dart` | 0 | 71 | 0.0 |

---

## Recommendations

1. Keep this report generated — do not hand-count `test(`.
2. CI should run the explicit file list below (or `dart test` from the package root) so all reactive collections are exercised.
3. Each reactive collection has a public interface file plus an internal implementation file; the internal files carry most of the `apply`/`modifiable`/deputy logic.
4. Keep the `Tissue*.apply + Cell.txApply integration` groups in sync with `Cell.txApply` changes in `package:cell`.
5. Coverage targets should be tracked per public/internal pair, not just the whole `lib/` average.

---

## Appendix: File Locations

```
test/
├── ai_guide_examples_test.dart  (3 tests, 1.6 KB, 43 lines)
├── ai_preflight_test.dart  (1 tests, 0.8 KB, 22 lines)
├── api_chooser_up_to_date_test.dart  (2 tests, 1.4 KB, 36 lines)
├── guide_howto_memory_test.dart  (1 tests, 6.7 KB, 198 lines)
├── seam_test.dart  (2 tests, 1.9 KB, 52 lines)
├── test_tissue_test.dart  (15 tests, 8.3 KB, 228 lines)
├── byte_identity_test.dart  (0 tests, 0.7 KB, 28 lines)
├── compatibility_test.dart  (5 tests, 3.4 KB, 95 lines)
├── context_throw_test.dart  (8 tests, 4.0 KB, 100 lines)
├── decode_error_test.dart  (13 tests, 5.2 KB, 147 lines)
├── fuzz_test.dart  (3 tests, 3.9 KB, 111 lines)
├── source_pattern_test.dart  (3 tests, 4.8 KB, 131 lines)
├── isolation_test.dart  (4 tests, 2.5 KB, 69 lines)
├── ofat_test.dart  (5 tests, 3.5 KB, 114 lines)
├── pairwise_test.dart  (1 tests, 0.8 KB, 30 lines)
├── property_test.dart  (0 tests, 3.6 KB, 103 lines)
├── record_round_trip_test.dart  (7 tests, 2.9 KB, 79 lines)
├── registry_test.dart  (6 tests, 3.3 KB, 89 lines)
├── round_trip_test.dart  (0 tests, 0.7 KB, 27 lines)
├── sentinels_test.dart  (11 tests, 6.2 KB, 161 lines)
├── skip_provenance_test.dart  (9 tests, 4.6 KB, 130 lines)
├── strict_throws_test.dart  (15 tests, 6.0 KB, 161 lines)
├── synapses_test.dart  (4 tests, 2.0 KB, 53 lines)
├── tissue_from_json_test.dart  (23 tests, 10.8 KB, 278 lines)
├── traversal_safety_test.dart  (25 tests, 9.7 KB, 299 lines)
├── typed_decode_test.dart  (11 tests, 5.1 KB, 143 lines)
├── unmodifiable_test.dart  (9 tests, 5.3 KB, 123 lines)
├── batch_metadata_preserved_test.dart  (2 tests, 1.6 KB, 44 lines)
├── dispatch_rejects_unknown_test.dart  (2 tests, 1.2 KB, 41 lines)
├── test_tissue_user_propagation_test.dart  (3 tests, 1.7 KB, 54 lines)
├── tissue_list_create_growable_test.dart  (3 tests, 1.4 KB, 37 lines)
├── tissue_set_from_nucleus_cast_test.dart  (4 tests, 1.4 KB, 39 lines)
├── unmodifiable_is_live_test.dart  (8 tests, 2.5 KB, 72 lines)
├── test_tissue_chain_test.dart  (12 tests, 5.5 KB, 159 lines)
├── value_container_test.dart  (1 tests, 1.4 KB, 32 lines)
├── tissue_apply_command_test.dart  (4 tests, 2.7 KB, 89 lines)
├── tissue_async_rule_test.dart  (22 tests, 8.9 KB, 247 lines)
├── tissue_container_test.dart  (5 tests, 1.6 KB, 50 lines)
├── tissue_list_test.dart  (49 tests, 17.0 KB, 577 lines)
├── tissue_map_test.dart  (63 tests, 24.5 KB, 773 lines)
├── tissue_pulse_test.dart  (26 tests, 11.0 KB, 368 lines)
├── tissue_queue_test.dart  (40 tests, 14.0 KB, 481 lines)
├── tissue_receptor_test.dart  (17 tests, 9.3 KB, 290 lines)
├── tissue_resolvers_test.dart  (20 tests, 7.6 KB, 202 lines)
├── tissue_set_test.dart  (51 tests, 17.4 KB, 594 lines)
├── tissue_test.dart  (35 tests, 14.3 KB, 464 lines)
├── tissue_to_cell_test.dart  (2 tests, 2.9 KB, 69 lines)
├── tissue_value_test.dart  (28 tests, 10.6 KB, 361 lines)
├── tissue_vs_cell_differential_test.dart  (2 tests, 2.3 KB, 59 lines)
├── user_ask_acceptance_test.dart  (3 tests, 2.0 KB, 52 lines)
```

**Total lines of test code:** 8,204

*Generated 2026-12-01 by generate_test_verification.py*
