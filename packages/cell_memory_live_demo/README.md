# Kiosk Twins — the cell_memory live demo

A two-kiosk coffee counter where `cell_memory` (and `cell_memory_firebase`)
is the boundary layer for the Mitosis stack: **Cell** state, **Flow**
pipelines, **Tissue** governance, and — from Phase E — a **Skin** membrane
over a Mock MCP transport.

Current phase: **E — Skin membrane + Mock MCP + receipts + replay
overlay**. Phases A–D built the books, the memory boundary, and the
Firebase race; the skin now exposes the three tools
(`reserve.brew`, `reserve.restock`, `drawer.settle`) to a scripted
Mock MCP agent (the real `McpAdapter` seam, in-process, no network),
whose accepted calls land in the forensic ledger and whose governance
denials surface as real `ApplyRejected`s. The Replay pane replays the
ledger into a fresh graph with zero divergences.
The books (stock, cash, orders) are governed domain cells; a
`MemoryBoundary` attaches one `remember()` per book over either a
`FileMemoryStore` (default) or a `FirebaseMemoryStore`.

## Run it

```bash
cd packages/cell_memory_live_demo
flutter run -d windows          # local file store, kiosk_state/
flutter run -d chrome           # in-memory store (no dart:io on web)
```

All dependencies resolve from the monorepo via `pubspec_overrides.yaml`.

## The restart drill (file store)

1. From the package directory, launch the app on desktop.
2. Brew a flat white (stock 24 → 23, cash $2.50, orders 1). Quit.
3. Relaunch from the same directory: the kiosk shows stock 23, cash
   $2.50, orders 1 — restored from `kiosk_state/`.
4. `rm -rf kiosk_state` (or delete the directory) for a fresh cold boot.

The CI-shape version of the drill is `test/restart_test.dart`: it boots
a first "process", brews twice, settles and closes the owned store, then
boots a second "process" against the same directory and asserts every
book — including the governed Tissue books — restored its latest value,
that the restored value was not echoed back as a fresh write, and that a
stored value violating the governance rule fails the open instead of
being adopted.

## The network boundary: two kiosks race the last cup (Firestore)

Both windows sign in as the **same fixed user** (`kiosk@example.com` on
the emulator) — two anonymous sign-ins would be two different accounts
and two Firestore paths. The shipped `firestore.rules` are the boundary;
the Dart CAS (revision + generation) closes the ABA hole between the two
processes.

```bash
# Terminal 1 — start the emulators (firestore 127.0.0.1:8088, auth 9099)
cd packages/cell_memory_firebase
firebase emulators:start --only firestore,auth --project demo-cell-memory

# Terminal 2 — kiosk A
cd packages/cell_memory_live_demo
flutter run -d windows --dart-define=STORE=firebase --dart-define=KIOSK=A

# Terminal 3 — kiosk B (the twin)
cd packages/cell_memory_live_demo
flutter run -d windows --dart-define=STORE=firebase --dart-define=KIOSK=B
```

The drill: A brews a flat white and presses **Sync books (save)**; B
launches (it loads A's row), presses **Sync books (save)** to settle, then
**removes** its stock record (call `stockMemory.remove()` — a debug
button lands with Phase F; until then the acceptance test below exercises
the remove) and brews the last cup. When A brews and syncs again, its
stale generation is a `MemoryConflict`: the banner reports the winner's
revision and generation, and A adopts the winner. Both kiosks then agree
on the same row — generation G2, never the reused G1.

The rules smoke test (a wrong-uid store gets `MemoryIoException`) and the
full remove-and-recreate race run automatically in
`integration_test/race_test.dart`, on a device:

```bash
# Windows desktop (Developer Mode required for plugin symlinks)
flutter test integration_test/race_test.dart -d windows

# Chrome: needs a chromedriver matching your Chrome version on port 4444
flutter drive --driver=test_driver/integration_test.dart \
  --target=integration_test/race_test.dart -d chrome
```

The test skips itself when `FIRESTORE_EMULATOR_HOST` is unset; CI must
fail on that skip.

## Tests

```bash
flutter test
```

`test/widget_test.dart` covers the UI beats (brew, pipeline feed, drain
denial) with the memory boundary attached; `test/restart_test.dart` runs
the file-store persistence assertions in a real async zone (widget tests
run in a FakeAsync zone where real IO futures never complete). The
Firebase race lives in `integration_test/race_test.dart` because the
Firebase plugins need a real device runner — the VM `flutter test`
harness has no platform channels for them.

## Recording the animated GIF (DEMO_MODE)

DEMO_MODE plays the fixed beats by itself — cold boot, the Mock MCP
script (three brews, restock, settlement, the governance denial), sync,
verify & replay with the zero-divergence banner, and the receipts
finale — with a beat banner in the kiosk tab. No mouse choreography.

```bash
flutter run -d windows --dart-define=STORE=file --dart-define=DEMO_MODE=true
```

Then, from `tool/gif`:

```bash
DURATION=30 OUT=demo_capture.mp4 ./record.sh   # ffmpeg gdigrab by title
./make_gif.sh demo_capture.mp4                 # 960 px, 12 fps, two-pass palette
```

Ship the result as `packages/cell_memory/doc/live-demo.gif` (with a
static `live-demo.png` fallback frame) and embed it in the
`cell_memory` README with alt text and a link to the live demo at
`https://simon-m-lee.github.io/cell/kiosk-twins/`.

The manual race drill's missing piece is now a button: **Remove stock
record** deletes the stock row so the next write mints a fresh
generation — the other kiosk's stale sync then conflicts visibly.

## The architecture guide

[ARCHITECTURE.md](ARCHITECTURE.md) is the comprehensive guide: the
demo's design, how each layer is built from the Mitosis packages
(cell, cell_tissue, cell_flow, cell_skin, cell_memory,
cell_memory_firebase, cell_flutter), the boot assembly order, the
end-to-end causal chains (accepted tool call, governance denial, and
the two-kiosk race), the replay story, the engineering lessons, and the
test map.

## The skin panes (Phase E)

- **Mock MCP** tab: "Run mock MCP script" drives three brews, a
  restock, a settlement, and a below-zero restock denial through the
  real `SkinClient` with `SkinPulseTypes.mcpToolsCall` pulses. The
  Mock label is on screen at all times.
- **Receipts** tab: the tool-level provenance (receipt id, ledger
  sequence, memory revision + generation snapshot after each settled
  call) beside the live forensic ledger rows.
- **Replay** tab: "Verify & replay" verifies the hash chain, rebuilds
  the same graph fresh, and runs the real `ReplayEngine` — a zero
  divergence banner is the causal-integrity claim, live.

`test/skin_mcp_test.dart` and `test/replay_test.dart` pin these
behaviours without a device.

## Roadmap

- **Done**: phases A–F — books, memory boundary, Firestore race,
  Skin membrane + Mock MCP + receipts, the replay overlay, `DEMO_MODE`,
  and the remove button.
- **Pending**: the recorded `live-demo.gif` in
  `packages/cell_memory/doc/` (see the recording section above), and
  the optional cross-process race beat in the recording.
