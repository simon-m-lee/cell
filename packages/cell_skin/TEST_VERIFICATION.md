# cell_skin package - Test Verification Report

**Generated:** 2026-11-30
**Package:** cell_skin (v1.1.0)
**Test Files Analyzed:** 45
**Total Tests:** 288 (0 skipped)

---

## Table of contents

- [Executive Summary](#executive-summary)
  - [Snapshot](#snapshot)
  - [Quick Stats](#quick-stats)
- [Test File Inventory](#test-file-inventory)
- [Source Under Test (`lib/`)](#source-under-test-lib)
- [Detailed Test Coverage](#detailed-test-coverage)
  - [api_chooser_up_to_date_test.dart](#file-1-api_chooser_up_to_date_test.dart-4-tests)
  - [authorization_test.dart](#file-2-authorization_test.dart-6-tests)
  - [binding_table_test.dart](#file-3-binding_table_test.dart-3-tests)
  - [code_review_fixes_test.dart](#file-4-code_review_fixes_test.dart-12-tests)
  - [code_review_grok_test.dart](#file-5-code_review_grok_test.dart-11-tests)
  - [code_review_test.dart](#file-6-code_review_test.dart-7-tests)
  - [cursor_test.dart](#file-7-cursor_test.dart-1-tests)
  - [egress_cell_test.dart](#file-8-egress_cell_test.dart-3-tests)
  - [error_table_produced_test.dart](#file-9-error_table_produced_test.dart-13-tests)
  - [exposure_gate_test.dart](#file-10-exposure_gate_test.dart-1-tests)
  - [file_idempotency_test.dart](#file-11-file_idempotency_test.dart-9-tests)
  - [idempotency_store_test.dart](#file-12-idempotency_store_test.dart-5-tests)
  - [idempotency_test.dart](#file-13-idempotency_test.dart-9-tests)
  - [ledger_scope_test.dart](#file-14-ledger_scope_test.dart-8-tests)
  - [ledger_sse_test.dart](#file-15-ledger_sse_test.dart-9-tests)
  - [mcp_names_test.dart](#file-16-mcp_names_test.dart-9-tests)
  - [provenance_test.dart](#file-17-provenance_test.dart-10-tests)
  - [public_api_test.dart](#file-18-public_api_test.dart-7-tests)
  - [ready_test.dart](#file-19-ready_test.dart-8-tests)
  - [receipt_identity_test.dart](#file-20-receipt_identity_test.dart-7-tests)
  - [replay_integration_test.dart](#file-21-replay_integration_test.dart-1-tests)
  - [request_log_test.dart](#file-22-request_log_test.dart-1-tests)
  - [rest_conformance_test.dart](#file-23-rest_conformance_test.dart-1-tests)
  - [rest_host_cors_test.dart](#file-24-rest_host_cors_test.dart-10-tests)
  - [router_cell_test.dart](#file-25-router_cell_test.dart-4-tests)
  - [router_queue_test.dart](#file-26-router_queue_test.dart-13-tests)
  - [schema_enforcement_test.dart](#file-27-schema_enforcement_test.dart-8-tests)
  - [schema_validator_test.dart](#file-28-schema_validator_test.dart-10-tests)
  - [security_pass_test.dart](#file-29-security_pass_test.dart-5-tests)
  - [composition_test.dart](#file-30-composition_test.dart-4-tests)
  - [construction_test.dart](#file-31-construction_test.dart-2-tests)
  - [deputy_test.dart](#file-32-deputy_test.dart-7-tests)
  - [framework_probes_test.dart](#file-33-framework_probes_test.dart-6-tests)
  - [gateway_test.dart](#file-34-gateway_test.dart-7-tests)
  - [identity_test.dart](#file-35-identity_test.dart-6-tests)
  - [integration_audit_test.dart](#file-36-integration_audit_test.dart-5-tests)
  - [lifecycle_test.dart](#file-37-lifecycle_test.dart-5-tests)
  - [nucleus_test.dart](#file-38-nucleus_test.dart-5-tests)
  - [receptor_test.dart](#file-39-receptor_test.dart-7-tests)
  - [remote_cell_test.dart](#file-40-remote_cell_test.dart-6-tests)
  - [skin_client_test.dart](#file-41-skin_client_test.dart-3-tests)
  - [whitelist_warning_test.dart](#file-42-whitelist_warning_test.dart-4-tests)
  - [wire_golden_test.dart](#file-43-wire_golden_test.dart-8-tests)
  - [wire_message_test.dart](#file-44-wire_message_test.dart-9-tests)
  - [wire_schema_test.dart](#file-45-wire_schema_test.dart-9-tests)
- [Runtime Verification Status](#runtime-verification-status)
  - [Last `dart test`](#last-dart-test)
  - [Line Coverage (`lib/`)](#line-coverage-lib)
- [Recommendations](#recommendations)
- [Appendix: File Locations](#appendix-file-locations)

---

## Executive Summary

The cell_skin test suite contains **288 unit tests** across **45 files** in `test/`. Counts are `test(` declarations.

The library under test is **34 source files** in `lib/`: **4** in top-level barrels (`cell_skin.dart`, `cell_skin_rest.dart`); **9** in `lib/src/wire/` — wire vocabulary and JSON codecs; **5** in `lib/src/cells/` — the four-cell membrane; **2** in `lib/src/binding/` — binding table and whitelist; **1** in `lib/src/manifest/` — tool catalogue and schemas; **3** in `lib/src/adapters/` — REST and MCP seams; **6** in `lib/src/client/` — in-process and remote clients; **4** in `lib/src/security/` — auth SPI and context bridges.

This file is **generated**. Edit the script flags or the stub sections at the bottom; do not hand-count `test(`.

### Snapshot

Last `dart test` is **green**: **288 passed**, 0 failed (exit 0).

`lib/` line coverage is **90.5%** (1666 / 1840).

Below 70%: `lib/src/client/skin_error.dart`, `lib/src/client/skin_client.dart`.

### Quick Stats

| Metric | Value |
|--------|-------|
| **Total Test Files** | 45 |
| **Total Tests** | 288 |
| **Skipped** | 0 |
| **Last full run** | 288 passed, 0 failed, 0 skipped (exit 0) |
| **Test Groups** | 0 (`group(` declarations) |
| **Async-ish tests** | ~226 (heuristic) |
| **Line coverage (`lib/`)** | **90.5%** (1666 / 1840) |

---

## Test File Inventory

| # | File | Lines | Tests | Size | Focus |
|---|------|------:|------:|------:|-------|
| 1 | api_chooser_up_to_date_test.dart | 55 | 4 | 2.1 KB | api chooser up to date |
| 2 | authorization_test.dart | 237 | 6 | 7.2 KB | authorization |
| 3 | binding_table_test.dart | 60 | 3 | 2.0 KB | binding table |
| 4 | code_review_fixes_test.dart | 379 | 12 | 12.0 KB | code review fixes |
| 5 | code_review_grok_test.dart | 329 | 11 | 10.5 KB | code review grok |
| 6 | code_review_test.dart | 277 | 7 | 9.2 KB | code review |
| 7 | cursor_test.dart | 96 | 1 | 3.1 KB | cursor |
| 8 | egress_cell_test.dart | 106 | 3 | 3.8 KB | egress cell |
| 9 | error_table_produced_test.dart | 467 | 13 | 14.2 KB | error table produced |
| 10 | exposure_gate_test.dart | 50 | 1 | 1.6 KB | exposure gate |
| 11 | file_idempotency_test.dart | 392 | 9 | 13.4 KB | file idempotency |
| 12 | idempotency_store_test.dart | 98 | 5 | 3.2 KB | idempotency store |
| 13 | idempotency_test.dart | 475 | 9 | 14.6 KB | idempotency |
| 14 | ledger_scope_test.dart | 330 | 8 | 11.1 KB | ledger scope |
| 15 | ledger_sse_test.dart | 436 | 9 | 15.3 KB | ledger sse |
| 16 | mcp_names_test.dart | 145 | 9 | 4.8 KB | mcp names |
| 17 | provenance_test.dart | 608 | 10 | 19.5 KB | provenance |
| 18 | public_api_test.dart | 173 | 7 | 5.9 KB | public api |
| 19 | ready_test.dart | 377 | 8 | 12.0 KB | ready |
| 20 | receipt_identity_test.dart | 381 | 7 | 13.7 KB | receipt identity |
| 21 | replay_integration_test.dart | 57 | 1 | 1.9 KB | replay integration |
| 22 | request_log_test.dart | 128 | 1 | 4.4 KB | request log |
| 23 | rest_conformance_test.dart | 101 | 1 | 3.2 KB | rest conformance |
| 24 | rest_host_cors_test.dart | 426 | 10 | 13.9 KB | rest host cors |
| 25 | router_cell_test.dart | 114 | 4 | 4.2 KB | router cell |
| 26 | router_queue_test.dart | 735 | 13 | 22.7 KB | router queue |
| 27 | schema_enforcement_test.dart | 452 | 8 | 14.7 KB | schema enforcement |
| 28 | schema_validator_test.dart | 110 | 10 | 3.8 KB | schema validator |
| 29 | security_pass_test.dart | 351 | 5 | 12.4 KB | security pass |
| 30 | composition_test.dart | 99 | 4 | 3.2 KB | composition |
| 31 | construction_test.dart | 66 | 2 | 2.8 KB | construction |
| 32 | deputy_test.dart | 242 | 7 | 8.6 KB | deputy |
| 33 | framework_probes_test.dart | 350 | 6 | 11.6 KB | framework probes |
| 34 | gateway_test.dart | 180 | 7 | 6.0 KB | gateway |
| 35 | identity_test.dart | 127 | 6 | 4.4 KB | identity |
| 36 | integration_audit_test.dart | 227 | 5 | 7.7 KB | integration audit |
| 37 | lifecycle_test.dart | 182 | 5 | 6.2 KB | lifecycle |
| 38 | nucleus_test.dart | 126 | 5 | 5.0 KB | nucleus |
| 39 | receptor_test.dart | 228 | 7 | 7.8 KB | receptor |
| 40 | remote_cell_test.dart | 155 | 6 | 5.4 KB | remote cell |
| 41 | skin_client_test.dart | 67 | 3 | 2.1 KB | skin client |
| 42 | whitelist_warning_test.dart | 120 | 4 | 4.1 KB | whitelist warning |
| 43 | wire_golden_test.dart | 215 | 8 | 7.6 KB | wire golden |
| 44 | wire_message_test.dart | 153 | 9 | 5.3 KB | wire message |
| 45 | wire_schema_test.dart | 108 | 9 | 4.3 KB | wire schema |
| **Total** | | **10,590** | **288** | **352.6 KB** | |

---

## Source Under Test (`lib/`)

The whole membrane is inventoried: the top-level barrels, the wire vocabulary, the four cells, the binding/manifest layer, the adapters, the clients, and the security SPI.

| Area | Files | Lines | Size |
|------|------:|------:|-----:|
| top-level barrels (`cell_skin.dart`, `cell_skin_rest.dart`) | 4 | 270 | 23.3 KB |
| `lib/src/wire/` — wire vocabulary and JSON codecs | 9 | 4,312 | 186.7 KB |
| `lib/src/cells/` — the four-cell membrane | 5 | 1,851 | 74.5 KB |
| `lib/src/binding/` — binding table and whitelist | 2 | 778 | 31.7 KB |
| `lib/src/manifest/` — tool catalogue and schemas | 1 | 368 | 15.7 KB |
| `lib/src/adapters/` — REST and MCP seams | 3 | 1,820 | 72.5 KB |
| `lib/src/client/` — in-process and remote clients | 6 | 1,636 | 59.9 KB |
| `lib/src/security/` — auth SPI and context bridges | 4 | 726 | 33.1 KB |

| File | Lines | Size |
|------|------:|-----:|
| `lib/cell_skin.dart` | 121 | 4.9 KB |
| `lib/cell_skin_io.dart` | 20 | 0.6 KB |
| `lib/cell_skin_rest.dart` | 64 | 2.7 KB |
| `lib/doc/api_chooser.dart` | 65 | 15.1 KB |
| `lib/src/adapters/mcp/mcp_adapter.dart` | 463 | 21.0 KB |
| `lib/src/adapters/rest/rest_adapter.dart` | 1,292 | 48.6 KB |
| `lib/src/adapters/rest/skin_request_log.dart` | 65 | 2.8 KB |
| `lib/src/binding/skin_binding.dart` | 678 | 27.7 KB |
| `lib/src/binding/skin_whitelist.dart` | 100 | 4.0 KB |
| `lib/src/cells/egress_cell.dart` | 194 | 7.3 KB |
| `lib/src/cells/inbound_cell.dart` | 96 | 3.9 KB |
| `lib/src/cells/mux_cell.dart` | 127 | 6.0 KB |
| `lib/src/cells/router_cell.dart` | 731 | 28.8 KB |
| `lib/src/cells/skin_membrane.dart` | 703 | 28.6 KB |
| `lib/src/client/composition_cells.dart` | 118 | 3.9 KB |
| `lib/src/client/remote_cell.dart` | 205 | 6.8 KB |
| `lib/src/client/skin_client_cell.dart` | 973 | 35.8 KB |
| `lib/src/client/skin_client_cell_deputy.dart` | 135 | 5.0 KB |
| `lib/src/client/skin_command.dart` | 99 | 3.5 KB |
| `lib/src/client/skin_error.dart` | 106 | 4.9 KB |
| `lib/src/manifest/skin_manifest.dart` | 368 | 15.7 KB |
| `lib/src/security/context_bridge.dart` | 167 | 7.7 KB |
| `lib/src/security/skin_auth.dart` | 302 | 14.9 KB |
| `lib/src/security/skin_call.dart` | 194 | 7.6 KB |
| `lib/src/security/skin_policy.dart` | 63 | 2.9 KB |
| `lib/src/wire/correlation_id.dart` | 38 | 1.4 KB |
| `lib/src/wire/file_idempotency_store.dart` | 423 | 14.5 KB |
| `lib/src/wire/idempotency_store.dart` | 242 | 8.8 KB |
| `lib/src/wire/wire_ledger.dart` | 46 | 2.0 KB |
| `lib/src/wire/wire_message.dart` | 2,406 | 114.8 KB |
| `lib/src/wire/wire_outcome.dart` | 261 | 10.0 KB |
| `lib/src/wire/wire_receipt.dart` | 222 | 8.8 KB |
| `lib/src/wire/wire_schema.dart` | 601 | 23.7 KB |
| `lib/src/wire/wire_version.dart` | 73 | 2.8 KB |

---

## Detailed Test Coverage

Generated from `group(` / `test(` names. Tighten the prose by hand if needed.

### File 1: api_chooser_up_to_date_test.dart (4 tests)

| Category (group) | Tests in file |
|------------------|--------------:|
| *(all groups)* | 4 |

**Tests**

- lib/doc/api_chooser.dart is generated and up to date
- skill references/api_chooser.md is generated and up to date
- package skill has the install line and the elevator matrix
- every parsed block is pinned at cell_skin: 1.1.0

### File 2: authorization_test.dart (6 tests)

| Category (group) | Tests in file |
|------------------|--------------:|
| *(all groups)* | 6 |

**Tests**

- a hook that refuses does not apply and does not move the ledger
- a hook that allows still runs the domain gate
- a hidden tool stays unknown_tool and skips the hook
- REST sees the token principal and refuses without echoing it
- a hook throw is transport_error with the runtime type only
- a denial is not sticky: the same client id can be allowed later

### File 3: binding_table_test.dart (3 tests)

| Category (group) | Tests in file |
|------------------|--------------:|
| *(all groups)* | 3 |

**Tests**

- SkinBindingTable registers and looks up bindings
- toApplyCommand decodes positional and named wire arguments
- whitelist gates exposure declaratively

### File 4: code_review_fixes_test.dart (12 tests)

| Category (group) | Tests in file |
|------------------|--------------:|
| *(all groups)* | 12 |

**Tests**

- correlation ids are unique across many mints
- two clients in the same microsecond keep their own results
- an empty correlation id is replaced and never shared
- a post-commit strict-receipt violation never applies twice
- named: {} behaves like omitted named on a state binding
- non-empty named on a state binding is bad_arguments
- the authorizer stays command-only: reads are auth-gated
- close gates the router: a queued request never applies
- expired idempotency records are swept, not only on touch
- a 405 carries the Allow header
- a durable-store replay with only outcomeJson is an honest error
- a principal snapshot with non-string claim keys does not throw

### File 5: code_review_grok_test.dart (11 tests)

| Category (group) | Tests in file |
|------------------|--------------:|
| *(all groups)* | 11 |

**Tests**

- a rejected apply never masquerades as an accepted egress
- concurrent requests with distinct ids never cross-complete
- a WireResponse JSON round-trip preserves the outcome
- WireMessage.fromJson throws FormatException on malformed fields
- REST accepts a positional JSON array
- a timeout surfaces 504 and a same-id retry does not double-apply
- SSE streams a frame and releases the subscription on disconnect
- a request carries its own PulseContext, not system
- the inbound gate rejects non-wire pulses
- SkinMembrane.request rejects notifications instead of timing out
- a binding whose target is not the registered cell is rejected

### File 6: code_review_test.dart (7 tests)

| Category (group) | Tests in file |
|------------------|--------------:|
| *(all groups)* | 7 |

**Tests**

- H1: each egress state change pairs with its own receipt
- H1: egress carries no correlation id
- H6: a duplicate server correlation id never re-applies
- H6: a non-JSON result is omitted, never a transport 500
- H3/H4: the REST surface enforces exposure, methods, content 
- H9: close() stops observers and fails pending requests
- H3: whitelist entries with no binding produce a policy warning

### File 7: cursor_test.dart (1 tests)

| Category (group) | Tests in file |
|------------------|--------------:|
| *(all groups)* | 1 |

**Tests**

- a stale lastSeenSeq conflicts before the target apply runs

### File 8: egress_cell_test.dart (3 tests)

| Category (group) | Tests in file |
|------------------|--------------:|
| *(all groups)* | 3 |

**Tests**

- ledgered egress pairs each change with its own receipt
- unledgered egress marks every change pendingReceipt
- the ledger stream appears as skin.ledger.entry pulses

### File 9: error_table_produced_test.dart (13 tests)

| Category (group) | Tests in file |
|------------------|--------------:|
| *(all groups)* | 13 |

**Tests**

- unknown_tool: applying a function that is not bound
- bad_arguments: breaking the declared schema
- cursor_required: a strictCursor binding without lastSeenSeq
- conflict: strictCursor with lastSeenSeq behind the head
- idempotency_conflict: same client id, different body
- forbidden: the authorizer returns false
- queue_timeout: maxQueueWait passed while the router is held
- outcome_unknown: REST requestTimeout shorter than the apply
- queue_full: maxQueued 1 while one apply is blocked
- verify_failed: the tampered-store shape; status stays 500
- host_not_allowed: a foreign Host
- origin_not_allowed: an Origin not in the allow list
- transport_error: a binding that throws

### File 10: exposure_gate_test.dart (1 tests)

| Category (group) | Tests in file |
|------------------|--------------:|
| *(all groups)* | 1 |

**Tests**

- a whitelisted set hides bound functions from the wire

### File 11: file_idempotency_test.dart (9 tests)

| Category (group) | Tests in file |
|------------------|--------------:|
| *(all groups)* | 9 |

**Tests**

- a completed record replays after a second store opens
- a replayed record does not call the function or move the ledger
- the same key with a different body is a conflict, log unchanged
- an expired in-flight lease is taken by the next store
- a live in-flight lease waits within one store
- the TTL boundary is the memory rule: 59 minutes replays, 60 gone
- a strict-receipt failure persists its errorCode across a restart
- a restart against the same ledger file replays the stored seq
- the ledger SSE reopens from a file and honors Last-Event-ID

### File 12: idempotency_store_test.dart (5 tests)

| Category (group) | Tests in file |
|------------------|--------------:|
| *(all groups)* | 5 |

**Tests**

- single flight: own, wait, replay
- abort frees the key for a new owner
- an in-flight key is never the eviction victim
- a record past its ttl is claimed anew
- a maxEntries below one is refused

### File 13: idempotency_test.dart (9 tests)

| Category (group) | Tests in file |
|------------------|--------------:|
| *(all groups)* | 9 |

**Tests**

- the same body replays with the current server id
- a reused client id with a different body is 409 and does not apply
- a different cell under the same client id is 409
- a domain rejection is not sticky
- a cursor miss is not sticky
- different actors do not share keys
- an immediate retry waits for the in-flight attempt
- a record past its ttl runs again
- the store cap evicts the oldest completed record

### File 14: ledger_scope_test.dart (8 tests)

| Category (group) | Tests in file |
|------------------|--------------:|
| *(all groups)* | 8 |

**Tests**

- REST apply replays
- two REST applies append two rows
- in-process apply still records once
- a rejection appends nothing
- a same-body retry appends nothing
- a strict cursor sees the REST head
- an unledgered membrane does not record and egress stays pending
- a mismatched ledger fails at open

### File 15: ledger_sse_test.dart (9 tests)

| Category (group) | Tests in file |
|------------------|--------------:|
| *(all groups)* | 9 |

**Tests**

- Last-Event-ID resumes exclusively, without a query
- ?since=0 stays inclusive
- no cursor is live-only
- a row committed during the snapshot is delivered exactly once
- a bad since query is 400; a bad Last-Event-ID is ignored
- frames after detach are real HTTP chunks
- observe frames carry the ledger id and resume with Last-Event-ID
- a poison payload emits an error frame and keeps the subscription
- a hidden cell stays out of the ledger stream

### File 16: mcp_names_test.dart (9 tests)

| Category (group) | Tests in file |
|------------------|--------------:|
| *(all groups)* | 9 |

**Tests**

- both forms round-trip a dotted cell id
- other unsafe characters are replaced too
- repeated underscores are not collapsed
- dot-free parts work in both forms
- an unknown name resolves to null and produces the unknown result
- a collision throws before a list is returned
- a dotted collision is caught too
- a name longer than 64 characters throws
- a hidden binding is not a spec and resolves to null

### File 17: provenance_test.dart (10 tests)

| Category (group) | Tests in file |
|------------------|--------------:|
| *(all groups)* | 10 |

**Tests**

- a REST apply stores actor skin:alice on the ledger pulse
- the domain gate sees the principal before the body
- the SkinCall zone survives an await inside the binding
- an in-process context carries the actor but no principal
- anonymous callers store skin:anonymous
- the system context bridge does not bypass the domain gate
- a cached retry does not re-enter the gate
- inner command rows carry the caller
- a raw bare pulse is not stamped and the door gate still refuses
- an unledgered membrane still exposes the caller to the gate

### File 18: public_api_test.dart (7 tests)

| Category (group) | Tests in file |
|------------------|--------------:|
| *(all groups)* | 7 |

**Tests**

- every exported name is in exactly one list
- no list names a symbol the barrels do not export
- the lists are sorted and overlap-free
- every parsed guide block is pinned at cell_skin: 1.1.0
- every guided block stability matches its catalog list
- FEATURES-Skin.md §3 names every golden error code
- the migration guide carries the three rc sentences

### File 19: ready_test.dart (8 tests)

| Category (group) | Tests in file |
|------------------|--------------:|
| *(all groups)* | 8 |

**Tests**

- an open membrane with a healthy ledger is ready
- a failing verify is 503 not_ready with exactly {ok, code}
- /ready without a token is 401
- a closed membrane is 503 not_ready
- a foreign Host is 403 on /ready and still 200 on /health
- a missing file-store directory is 503 not_ready
- a verify() that throws is 503 not_ready and logged
- POST /ready is 405 with Allow: GET

### File 20: receipt_identity_test.dart (7 tests)

| Category (group) | Tests in file |
|------------------|--------------:|
| *(all groups)* | 7 |

**Tests**

- state id and seq: the wire receipt is the ledger row
- egress carries the same receipt with the binding name
- a retry replays the same receipt id and seq
- setColor writes the color cell
- a command binding reports its inner rows as ledgerSeqs
- a raw update() binding is refused under strict receipts
- a rejection carries no ledgerSeqs and appends nothing

### File 21: replay_integration_test.dart (1 tests)

| Category (group) | Tests in file |
|------------------|--------------:|
| *(all groups)* | 1 |

**Tests**

- membrane-driven applies replay with zero divergences

### File 22: request_log_test.dart (1 tests)

| Category (group) | Tests in file |
|------------------|--------------:|
| *(all groups)* | 1 |

**Tests**

- samples carry the six fields and never the token

### File 23: rest_conformance_test.dart (1 tests)

| Category (group) | Tests in file |
|------------------|--------------:|
| *(all groups)* | 1 |

**Tests**

- REST adapter shares the same four cells as MCP

### File 24: rest_host_cors_test.dart (10 tests)

| Category (group) | Tests in file |
|------------------|--------------:|
| *(all groups)* | 10 |

**Tests**

- a non-loopback bind without allowedHosts is refused
- a foreign Host is 403 host_not_allowed
- a missing Host header is 403
- the host comparison is case-insensitive
- an explicit allowedHosts replaces the loopback defaults
- an unlisted origin is 403 without CORS headers
- a listed origin gets a preflight before auth
- a listed origin is echoed on the real response
- a disallowed preflight method is 405 with the real verbs
- a verify failure is redacted to ok:false + verify_failed

### File 25: router_cell_test.dart (4 tests)

| Category (group) | Tests in file |
|------------------|--------------:|
| *(all groups)* | 4 |

**Tests**

- accepted dispatch carries the target receipt
- rejected dispatch carries the real ApplyRejected
- unknown tool produces a WireError with no receipt
- manifest request returns the tool catalogue

### File 26: router_queue_test.dart (13 tests)

| Category (group) | Tests in file |
|------------------|--------------:|
| *(all groups)* | 13 |

**Tests**

- a request whose deadline passed does not apply
- a request whose deadline is in the future applies
- maxQueueWait zero disables the queue limit
- the waiter behind a slow command is refused and does not run
- a stored outcome still replays past its deadline
- a queue refusal is not sticky
- dispatch is serial: routerInFlight never exceeds one
- the two 504s: queue_timeout versus outcome_unknown
- maxQueued: 1 refuses the waiter while the apply finishes
- a queue_full refusal never claims the client id
- maxQueued: 0 and -1 throw ArgumentError
- a closed membrane answers closed; the pane getters work
- REST: the flooded caller gets 429 while the apply finishes

### File 27: schema_enforcement_test.dart (8 tests)

| Category (group) | Tests in file |
|------------------|--------------:|
| *(all groups)* | 8 |

**Tests**

- a missing required argument is 422 and appends nothing
- a closed object and enum reject unknown and off values
- a typed null is 422
- a non-index schema demands positionalNames
- an index-keyed schema validates positionals without names
- an out-of-range value stops at the schema, before the gate
- a wrong arity is bad_arguments; a body throw stays transport_error
- an open failure: a positional name outside the closed schema

### File 28: schema_validator_test.dart (10 tests)

| Category (group) | Tests in file |
|------------------|--------------:|
| *(all groups)* | 10 |

**Tests**

- a permissive schema accepts anything
- integer is exactly is int
- minimum and maximum are inclusive
- enum allows exactly the listed scalars
- a closed object enforces required, null, and extras
- a nested required failure carries the full path
- items validates every element
- explicit additionalProperties true allows unknown keys
- a 33-deep map hits the depth cap
- an unknown type string fails closed

### File 29: security_pass_test.dart (5 tests)

| Category (group) | Tests in file |
|------------------|--------------:|
| *(all groups)* | 5 |

**Tests**

- no Authorization is 401 and never echoes the auth throw
- a forged principal in the JSON body cannot replace the auth id
- oversized, broken, and untyped bodies are adapter rejections
- a listed-origin preflight needs no Authorization
- a non-null authorizer filters manifest, observe, and ledger

### File 30: composition_test.dart (4 tests)

| Category (group) | Tests in file |
|------------------|--------------:|
| *(all groups)* | 4 |

**Tests**

- ManifestCell.bindTo reflects the latest manifest the client fetched
- ManifestCell ignores non-manifest pulses
- LedgerCell.bindTo sees ledger entries and stops cleanly
- EgressCell.bindTo sees only pulses for its cell id

### File 31: construction_test.dart (2 tests)

| Category (group) | Tests in file |
|------------------|--------------:|
| *(all groups)* | 2 |

**Tests**

- SkinClient.open constructs a live cell through fromNucleus
- a fresh nucleus is stored as-is; an activated one is silently 

### File 32: deputy_test.dart (7 tests)

| Category (group) | Tests in file |
|------------------|--------------:|
| *(all groups)* | 7 |

**Tests**

- default-argument deputy returns the receiver, on the principal and 
- a non-descendant DeputyContext throws StateError and creates no 
- a narrowed deputy shares the principal identity and runtime; the 
- deputy of a deputy only shrinks — a wider set stays rejected
- a deputy action writes once and reaches both registries exactly 
- the unmodifiable view seals every mutating method before the gate
- the view reads the shared runtime and its registry never hears 

### File 33: framework_probes_test.dart (6 tests)

| Category (group) | Tests in file |
|------------------|--------------:|
| *(all groups)* | 6 |

**Tests**

- the membrane installs the SkinCall zone
- the step wrapper hides the command runtime type; pulse.type 
- a Receptor<Cell> host serves an inherited framework deputy
- the dispatcher token is null inside the one-stage chain
- an async validate.action is awaited before Function.apply
- forbidden-pattern marker: returning AND resuming delivers twice

### File 34: gateway_test.dart (7 tests)

| Category (group) | Tests in file |
|------------------|--------------:|
| *(all groups)* | 7 |

**Tests**

- every mutating tear-off is in modifiable and maps to its action
- a rejected tear-off surfaces as policy_rejected with zero I/O
- an allowed tear-off runs the membrane and resolves the reply
- instruction failures keep their original types
- the narrowing rule tolerates a foreign host
- observers only ever see event pulses — never commands
- manifest and verify go through the same gate

### File 35: identity_test.dart (6 tests)

| Category (group) | Tests in file |
|------------------|--------------:|
| *(all groups)* | 6 |

**Tests**

- two opens have distinct runtimes; a write on one leaves the other 
- the inherited deputy with default arguments returns this
- unmodifiable is a cached view
- Cell.id is non-empty and never the membrane string identity
- the public surface matches SkinClient exactly
- SkinClient throws SkinError for exposure misses, like SkinClient

### File 36: integration_audit_test.dart (5 tests)

| Category (group) | Tests in file |
|------------------|--------------:|
| *(all groups)* | 5 |

**Tests**

- the package-wide drive: principal, deputy, view, transaction, 
- the SkinCall zone is visible only inside the target gate — never 
- pulse identity: command pulses never appear on the membrane stream
- error fidelity: a membrane rejection is a Future.error(SkinError), 
- dual visibility: membrane responses and cell synapses carry 

### File 37: lifecycle_test.dart (5 tests)

| Category (group) | Tests in file |
|------------------|--------------:|
| *(all groups)* | 5 |

**Tests**

- Cell.transaction commit through the principal adopts the value
- a commit through a narrowed deputy or the unmodifiable view raises 
- close is idempotent, flushes pending replies once with 
- an invalidated governed deputy drops the next command before any 
- a public apply and a concurrent manifest share one chain and one 

### File 38: nucleus_test.dart (5 tests)

| Category (group) | Tests in file |
|------------------|--------------:|
| *(all groups)* | 5 |

**Tests**

- two constructions with different membranes have distinct runtimes 
- clone shares the principal runtime and membrane but allocates its 
- evolve shares the principal runtime; synapses defaults to enabled 
- SkinClientNucleus.evolve is a named constructor
- the runtime turn chain is created once, in the constructor

### File 39: receptor_test.dart (7 tests)

| Category (group) | Tests in file |
|------------------|--------------:|
| *(all groups)* | 7 |

**Tests**

- one apply + one observer → exactly one resumed Pulse<WireMessage> 
- two observers → one callback each
- manifest resolves the reply and emits one secondary manifest event
- an echoed event pulse is silenced: no re-adopt, no broadcast
- a governed commit runs only the adopt action
- two overlapping applies serialize on the turn chain in issue order
- a drop completes the command before any observer and never resumes

### File 40: remote_cell_test.dart (6 tests)

| Category (group) | Tests in file |
|------------------|--------------:|
| *(all groups)* | 6 |

**Tests**

- RemoteClient.inProcess behaves like RemoteClient.inProcess
- apply routes through the transport closure — never a membrane 
- manifest and verify are sealed; ledger is unsupported
- modifiable is narrowed to the apply action
- observe returns the bound observation stream exactly
- a narrowed RemoteClient deputy still rejects the disallowed action

### File 41: skin_client_test.dart (3 tests)

| Category (group) | Tests in file |
|------------------|--------------:|
| *(all groups)* | 3 |

**Tests**

- SkinClient applies through the membrane and reads the manifest
- SkinClient throws SkinError for exposure misses
- RemoteClient calls and observes a remote cell in-process

### File 42: whitelist_warning_test.dart (4 tests)

| Category (group) | Tests in file |
|------------------|--------------:|
| *(all groups)* | 4 |

**Tests**

- hide is quiet about the bindings it omits
- expose warns about what it will expose — and means it
- the typo warning is identical in both modes
- a duplicate registration still throws

### File 43: wire_golden_test.dart (8 tests)

| Category (group) | Tests in file |
|------------------|--------------:|
| *(all groups)* | 8 |

**Tests**

- every message golden round-trips byte-for-byte (canonical)
- the error directory and skinErrorStatus are the same table
- version behavior: absent and 
- manifest correlation ids are optional and omitted when null
- a deadline is queue metadata and stays off the wire
- the fingerprint is unchanged after a round-trip that added wire
- REST: wire 
- the ledger-entry codecs round-trip through LedgerEntry

### File 44: wire_message_test.dart (9 tests)

| Category (group) | Tests in file |
|------------------|--------------:|
| *(all groups)* | 9 |

**Tests**

- WireRequest round-trips through JSON
- a WireRequest deadline is queue metadata and drops on the wire
- WireNotification and WireError round-trip
- manifest messages round-trip
- ledger entry message round-trips through the canonical JSON
- unknown kind throws FormatException
- result pulse types follow the taxonomy
- WireResponse round-trips ledgerSeqs
- a Pulse result encodes as its payload

### File 45: wire_schema_test.dart (9 tests)

| Category (group) | Tests in file |
|------------------|--------------:|
| *(all groups)* | 9 |

**Tests**

- schema derivation widens to types, never narrows to one value
- merging widens instead of narrows
- merging same-key objects intersects required keys
- merging different types falls back to permissive
- integer merged with number widens to number
- an absent bound is unconstrained, never inherited
- SchemaObserver accumulates shapes per argument
- JsonSchema JSON round-trip preserves keywords
- JsonSchema.fromJson tolerates array types and schema objects

---

## Runtime Verification Status

Working directory: `packages/cell_skin` (package-relative; host paths omitted).

`dart test` discovers `*_test.dart` automatically; the explicit list is kept for the report and for CI (it excludes shared helpers such as `test/skin_fixture.dart` that have no `main()`).

```bash
dart pub get
dart test \
  test/api_chooser_up_to_date_test.dart \
  test/authorization_test.dart \
  test/binding_table_test.dart \
  test/code_review_fixes_test.dart \
  test/code_review_grok_test.dart \
  test/code_review_test.dart \
  test/cursor_test.dart \
  test/egress_cell_test.dart \
  test/error_table_produced_test.dart \
  test/exposure_gate_test.dart \
  test/file_idempotency_test.dart \
  test/idempotency_store_test.dart \
  test/idempotency_test.dart \
  test/ledger_scope_test.dart \
  test/ledger_sse_test.dart \
  test/mcp_names_test.dart \
  test/provenance_test.dart \
  test/public_api_test.dart \
  test/ready_test.dart \
  test/receipt_identity_test.dart \
  test/replay_integration_test.dart \
  test/request_log_test.dart \
  test/rest_conformance_test.dart \
  test/rest_host_cors_test.dart \
  test/router_cell_test.dart \
  test/router_queue_test.dart \
  test/schema_enforcement_test.dart \
  test/schema_validator_test.dart \
  test/security_pass_test.dart \
  test/skin_client_cell/composition_test.dart \
  test/skin_client_cell/construction_test.dart \
  test/skin_client_cell/deputy_test.dart \
  test/skin_client_cell/framework_probes_test.dart \
  test/skin_client_cell/gateway_test.dart \
  test/skin_client_cell/identity_test.dart \
  test/skin_client_cell/integration_audit_test.dart \
  test/skin_client_cell/lifecycle_test.dart \
  test/skin_client_cell/nucleus_test.dart \
  test/skin_client_cell/receptor_test.dart \
  test/skin_client_cell/remote_cell_test.dart \
  test/skin_client_test.dart \
  test/whitelist_warning_test.dart \
  test/wire_golden_test.dart \
  test/wire_message_test.dart \
  test/wire_schema_test.dart
```

### Last `dart test`

| Passed | Failed | Skipped | Exit |
|-------:|-------:|--------:|-----:|
| 288 | 0 | 0 | 0 |

Status: **green**.

<details><summary>tail of test log</summary>

```
0:21 +282: test/rest_host_cors_test.dart: an unlisted origin is 403 without CORS headers                                                                                                              
00:22 +282: test/rest_host_cors_test.dart: an unlisted origin is 403 without CORS headers                                                                                                              
00:22 +283: test/security_pass_test.dart: a non-null authorizer filters manifest, observe, and ledger                                                                                                  
00:23 +283: test/security_pass_test.dart: a non-null authorizer filters manifest, observe, and ledger                                                                                                  
00:24 +283: test/security_pass_test.dart: a non-null authorizer filters manifest, observe, and ledger                                                                                                  
00:25 +283: test/security_pass_test.dart: a non-null authorizer filters manifest, observe, and ledger                                                                                                  
00:26 +283: test/security_pass_test.dart: a non-null authorizer filters manifest, observe, and ledger                                                                                                  
00:27 +283: test/security_pass_test.dart: a non-null authorizer filters manifest, observe, and ledger                                                                                                  
00:27 +284: test/security_pass_test.dart: a non-null authorizer filters manifest, observe, and ledger                                                                                                  
00:27 +285: test/security_pass_test.dart: a non-null authorizer filters manifest, observe, and ledger                                                                                                  
00:28 +285: test/security_pass_test.dart: a non-null authorizer filters manifest, observe, and ledger                                                                                                  
00:28 +286: test/rest_host_cors_test.dart: a disallowed preflight method is 405 with the real verbs                                                                                                    
00:29 +286: test/rest_host_cors_test.dart: a disallowed preflight method is 405 with the real verbs                                                                                                    
00:30 +286: test/rest_host_cors_test.dart: a disallowed preflight method is 405 with the real verbs                                                                                                    
00:31 +286: test/rest_host_cors_test.dart: a disallowed preflight method is 405 with the real verbs                                                                                                    
00:32 +286: test/rest_host_cors_test.dart: a disallowed preflight method is 405 with the real verbs                                                                                                    
00:32 +287: test/rest_host_cors_test.dart: a disallowed preflight method is 405 with the real verbs                                                                                                    
00:32 +287: test/rest_host_cors_test.dart: a verify failure is redacted to ok:false + verify_failed                                                                                                    
00:32 +288: test/rest_host_cors_test.dart: a verify failure is redacted to ok:false + verify_failed                                                                                                    
00:32 +288: All tests passed!
```

</details>

### Line Coverage (`lib/`)

**Overall: 1666 / 1840 lines = 90.5%**

| File | Hit | Found | Line % |
|------|----:|------:|-------:|
| `lib/src/adapters/rest/skin_request_log.dart` | 3 | 3 | 100.0 |
| `lib/src/cells/inbound_cell.dart` | 9 | 9 | 100.0 |
| `lib/src/cells/mux_cell.dart` | 8 | 8 | 100.0 |
| `lib/src/security/context_bridge.dart` | 7 | 7 | 100.0 |
| `lib/src/security/skin_auth.dart` | 5 | 5 | 100.0 |
| `lib/src/wire/idempotency_store.dart` | 48 | 48 | 100.0 |
| `lib/src/wire/wire_ledger.dart` | 4 | 4 | 100.0 |
| `lib/src/wire/wire_version.dart` | 6 | 6 | 100.0 |
| `lib/src/cells/skin_membrane.dart` | 163 | 165 | 98.8 |
| `lib/src/wire/wire_message.dart` | 137 | 139 | 98.6 |
| `lib/src/wire/wire_receipt.dart` | 66 | 68 | 97.1 |
| `lib/src/cells/egress_cell.dart` | 32 | 33 | 97.0 |
| `lib/src/cells/router_cell.dart` | 173 | 183 | 94.5 |
| `lib/src/wire/wire_schema.dart` | 149 | 161 | 92.5 |
| `lib/src/wire/file_idempotency_store.dart` | 152 | 165 | 92.1 |
| `lib/src/manifest/skin_manifest.dart` | 64 | 71 | 90.1 |
| `lib/src/adapters/mcp/mcp_adapter.dart` | 44 | 49 | 89.8 |
| `lib/src/binding/skin_binding.dart` | 103 | 116 | 88.8 |
| `lib/src/client/remote_cell.dart` | 14 | 16 | 87.5 |
| `lib/src/wire/wire_outcome.dart` | 61 | 71 | 85.9 |
| `lib/src/wire/correlation_id.dart` | 6 | 7 | 85.7 |
| `lib/src/binding/skin_whitelist.dart` | 11 | 13 | 84.6 |
| `lib/src/adapters/rest/rest_adapter.dart` | 345 | 416 | 82.9 |
| `lib/src/security/skin_call.dart` | 32 | 40 | 80.0 |
| `lib/src/client/skin_client.dart` | 23 | 34 | 67.6 |
| `lib/src/client/skin_error.dart` | 1 | 3 | 33.3 |

---

## Recommendations

1. Keep this report generated — do not hand-count `test(`.
2. CI should run `dart test` from the package root (the explicit file list above excludes shared helpers without a `main()`).
3. The egress pairing tests (`egress_cell_test.dart`) are the receipt-provenance contract: every state change must pair with its own ledger entry's receipt — never a borrowed one.
4. The REST conformance tests run over real sockets; keep the security posture assertions (auth, method, content-type, origin, body cap) in sync with `lib/src/adapters/rest/rest_adapter.dart`.
5. The in-process acceptance test (`replay_integration_test.dart`) is the membrane/replay contract: membrane-driven applies must replay into a fresh graph with zero divergences.
6. The two review-regression suites (`code_review_test.dart`, `code_review_grok_test.dart`) encode the findings of the external reviews — extend them when a new review lands.
7. The example's widget tests are Flutter tests in `example/test/` and are tracked separately from this report (`cd example && flutter test`).

---

## Appendix: File Locations

```
test/
├── api_chooser_up_to_date_test.dart  (4 tests, 2.1 KB, 55 lines)
├── authorization_test.dart  (6 tests, 7.2 KB, 237 lines)
├── binding_table_test.dart  (3 tests, 2.0 KB, 60 lines)
├── code_review_fixes_test.dart  (12 tests, 12.0 KB, 379 lines)
├── code_review_grok_test.dart  (11 tests, 10.5 KB, 329 lines)
├── code_review_test.dart  (7 tests, 9.2 KB, 277 lines)
├── cursor_test.dart  (1 tests, 3.1 KB, 96 lines)
├── egress_cell_test.dart  (3 tests, 3.8 KB, 106 lines)
├── error_table_produced_test.dart  (13 tests, 14.2 KB, 467 lines)
├── exposure_gate_test.dart  (1 tests, 1.6 KB, 50 lines)
├── file_idempotency_test.dart  (9 tests, 13.4 KB, 392 lines)
├── idempotency_store_test.dart  (5 tests, 3.2 KB, 98 lines)
├── idempotency_test.dart  (9 tests, 14.6 KB, 475 lines)
├── ledger_scope_test.dart  (8 tests, 11.1 KB, 330 lines)
├── ledger_sse_test.dart  (9 tests, 15.3 KB, 436 lines)
├── mcp_names_test.dart  (9 tests, 4.8 KB, 145 lines)
├── provenance_test.dart  (10 tests, 19.5 KB, 608 lines)
├── public_api_test.dart  (7 tests, 5.9 KB, 173 lines)
├── ready_test.dart  (8 tests, 12.0 KB, 377 lines)
├── receipt_identity_test.dart  (7 tests, 13.7 KB, 381 lines)
├── replay_integration_test.dart  (1 tests, 1.9 KB, 57 lines)
├── request_log_test.dart  (1 tests, 4.4 KB, 128 lines)
├── rest_conformance_test.dart  (1 tests, 3.2 KB, 101 lines)
├── rest_host_cors_test.dart  (10 tests, 13.9 KB, 426 lines)
├── router_cell_test.dart  (4 tests, 4.2 KB, 114 lines)
├── router_queue_test.dart  (13 tests, 22.7 KB, 735 lines)
├── schema_enforcement_test.dart  (8 tests, 14.7 KB, 452 lines)
├── schema_validator_test.dart  (10 tests, 3.8 KB, 110 lines)
├── security_pass_test.dart  (5 tests, 12.4 KB, 351 lines)
├── skin_client_cell/composition_test.dart  (4 tests, 3.2 KB, 99 lines)
├── skin_client_cell/construction_test.dart  (2 tests, 2.8 KB, 66 lines)
├── skin_client_cell/deputy_test.dart  (7 tests, 8.6 KB, 242 lines)
├── skin_client_cell/framework_probes_test.dart  (6 tests, 11.6 KB, 350 lines)
├── skin_client_cell/gateway_test.dart  (7 tests, 6.0 KB, 180 lines)
├── skin_client_cell/identity_test.dart  (6 tests, 4.4 KB, 127 lines)
├── skin_client_cell/integration_audit_test.dart  (5 tests, 7.7 KB, 227 lines)
├── skin_client_cell/lifecycle_test.dart  (5 tests, 6.2 KB, 182 lines)
├── skin_client_cell/nucleus_test.dart  (5 tests, 5.0 KB, 126 lines)
├── skin_client_cell/receptor_test.dart  (7 tests, 7.8 KB, 228 lines)
├── skin_client_cell/remote_cell_test.dart  (6 tests, 5.4 KB, 155 lines)
├── skin_client_test.dart  (3 tests, 2.1 KB, 67 lines)
├── whitelist_warning_test.dart  (4 tests, 4.1 KB, 120 lines)
├── wire_golden_test.dart  (8 tests, 7.6 KB, 215 lines)
├── wire_message_test.dart  (9 tests, 5.3 KB, 153 lines)
├── wire_schema_test.dart  (9 tests, 4.3 KB, 108 lines)
```

**Total lines of test code:** 10,590

*Generated 2026-11-30 by generate_test_verification.py*
