// Copyright (c) 2025-Present Lee Man Hoi Simon. See the AUTHORS file
// for details. Use of this source code is governed by a MIT or
// Apache-2.0 license that can be found in the LICENSE file.
//
// SPDX-License-Identifier: MIT OR Apache-2.0
//
// Phase 0, seams 4.3 / 4.4 / 4.5 — the stop/go probes for the whole
// package. The contract `cell_memory` needs is:
//   synapses.link(source, downstreamCell: memory) delivers the Pulse into
//   the implemented Cell. The tests below encode that contract and record
//   what cell 2.2.0 actually does.

import 'package:cell/cell.dart';
import 'package:cell_memory_seams/stub_cell.dart';
import 'package:test/test.dart';

void main() {
  group('seam 4.3: link delivers into an implemented Cell', () {
    test('record: link accepts an `implements Cell` downstream, delivery '
        'throws', () async {
      final synapses = Synapses();
      final host = Cell(synapses: synapses);
      final stub = StubCell();

      final linked = await synapses.link(host, downstreamCell: stub);
      print('SEAM|link-into-implementer|link-result|$linked');
      expect(linked, isTrue);

      // The stop record, asserted so the seam package stays honest:
      // _broadcast reads `c._nucleus.receptor`; `_nucleus` is
      // library-private, so a foreign implementer throws.
      expect(
        () => synapses.call(Pulse<int>(1)),
        throwsA(isA<NoSuchMethodError>()),
      );
      expect(stub.receivedPayloads, isEmpty);
      print('SEAM|link-into-implementer|stop|delivery throws '
          'NoSuchMethodError on private _nucleus');
    });

    test('record: OpenCell.link accepts the stub, emit throws', () async {
      final open = Cell.open();
      final stub = StubCell();

      final unlink = await open.link(stub);
      print('SEAM|open-cell-link|link-result|unlink=${unlink != null}');
      expect(unlink, isNotNull);

      expect(() => open.emit(Pulse<int>(2)), throwsA(isA<NoSuchMethodError>()));
      print('SEAM|open-cell-link|stop|emit throws NoSuchMethodError on '
          'private _nucleus');
    });

    test('an `implements Cell` source cannot link downstream (egress)', () {
      final synapses = Synapses();
      final recorder = RecorderCell();

      // link reads `cell._nucleus.synapses` on the source; the stub has no
      // library-private `_nucleus`, so this throws before any linking.
      print('SEAM|link-from-implementer|observed|'
          'NoSuchMethodError expected: private _nucleus is un-implementable');
      expect(
        () => synapses.link(StubCell(), downstreamCell: recorder),
        throwsA(isA<NoSuchMethodError>()),
      );
    });

    test('a framework cell bound to an `implements Cell` upstream fails on '
        'first use', () {
      // Construction succeeds (bind wiring is lazy); the first use resolves
      // `bind._nucleus.testRule` and throws NoSuchMethodError.
      final bound = Cell(bind: StubCell());
      print('SEAM|bind-from-implementer|observed|construction ok; first use '
          'throws NoSuchMethodError: bind reads private _nucleus');
      expect(
        () => bound.validate(Pulse<int>(1), host: bound),
        throwsA(isA<NoSuchMethodError>()),
      );
    });

    test('control: an `extends CellBase` downstream receives the pulse',
        () async {
      final synapses = Synapses();
      final host = Cell(synapses: synapses);
      final recorder = RecorderCell();

      final linked = await synapses.link(host, downstreamCell: recorder);
      expect(linked, isTrue);
      synapses.call(Pulse<int>(7));

      expect(recorder.receivedPayloads, [7]);
      print('SEAM|link-into-CellBase|pass|delivery works only for CellBase '
          'subclasses; payload ${recorder.receivedPayloads.single} '
          'has runtime type '
          '${recorder.receivedPayloads.single.runtimeType}');
    });

    test('control: OpenCell delivers into an `extends CellBase` downstream',
        () async {
      final open = Cell.open();
      final recorder = RecorderCell();
      final unlink = await open.link(recorder);
      expect(unlink, isNotNull);
      await open.emit(Pulse<int>(11));
      expect(recorder.receivedPayloads, [11]);
      print('SEAM|open-cell-into-CellBase|pass|OpenCell emit delivers into '
          'a CellBase subclass');
    });

    test('control: Cell.observe is the public ingress for a Cell.state source',
        () async {
      final state = Cell.state<int>(initial: 1);
      final seen = <Object?>[];
      final observer = Cell.observe<Pulse<int>>(
        source: state.cell,
        effect: (pulse) => seen.add(pulse.payload),
      );
      expect(state.update(2), isTrue);
      expect(seen, [2]);
      observer.stop();
      state.update(3);
      expect(seen, [2]);
      print('SEAM|observe-ingress|pass|Cell.observe(source: stateCell) '
          'delivers payloads; stop() detaches');
    });

    test('control: a framework cell can bind an `extends CellBase` source',
        () async {
      // Construction resolves `bind._nucleus.testRule` lazily; a CellBase
      // subclass HAS the private member through inheritance, so binding
      // works where `implements Cell` threw.
      final bound = Cell(bind: RecorderCell());
      expect(bound.id, isNotEmpty);
      print('SEAM|bind-CellBase-upstream|pass|Cell(bind: CellBaseSubclass) '
          'constructs and first use does not throw');
      bound.validate(Pulse<int>(1), host: bound);
    });

    test('control: a CellBase subclass can be a link source via the synapses '
        'it was constructed with', () async {
      final recorderSynapses = Synapses();
      final recorder = RecorderCell(synapses: recorderSynapses);
      final listener = RecorderCell();
      expect(
        await recorderSynapses.link(recorder, downstreamCell: listener),
        isTrue,
      );

      final feedSynapses = Synapses();
      final feedHost = Cell(synapses: feedSynapses);
      await feedSynapses.link(feedHost, downstreamCell: recorder);
      feedSynapses.call(Pulse<int>(8));

      expect(listener.receivedPayloads, [8]);
      print('SEAM|link-from-CellBase|pass|a CellBase subclass with an '
          'explicit Synapses links downstream and re-emits');
    });

    test('control: Cell.transaction commits a CellBase participant through '
        'its receptor', () async {
      final state = Cell.state<int>(initial: 1);
      final recorder = RecorderCell();
      final tx = Cell.transaction();
      await tx.begin([state.cell, recorder]);
      tx.update(state.cell, 2);
      tx.update(recorder, 42);
      await tx.commit();
      expect(state.cell.value, 2);
      expect(recorder.receivedPayloads, [42]);
      print('SEAM|transaction-CellBase|pass|commit delivers the staged value '
          'into the CellBase receptor (payload 42)');
    });
  });

  group('seam 4.4: link rejection', () {
    test('disabled synapses reject the link with false', () async {
      final host = Cell();
      final observer = RecorderCell();
      final result = Synapses.disabled.link(host, downstreamCell: observer);
      expect(result, isFalse);
      print('SEAM|link-rejection|disabled|returns false, does not throw');
    });

    test('a rejecting TestCell on the source returns false', () async {
      final synapses = Synapses();
      final host = Cell(
        synapses: synapses,
        testRule: TestCell((object, {host, arguments, user}) => false),
      );
      final observer = RecorderCell();
      final result = await synapses.link(host, downstreamCell: observer);
      expect(result, isFalse);
      print('SEAM|link-rejection|testRule|returns false, does not throw');
    });

    test('linking the same downstream twice returns false the second time',
        () async {
      final synapses = Synapses();
      final host = Cell(synapses: synapses);
      final observer = RecorderCell();
      expect(await synapses.link(host, downstreamCell: observer), isTrue);
      expect(await synapses.link(host, downstreamCell: observer), isFalse);
      expect(synapses.length, 1);
      print('SEAM|link-duplicate|returns-false|one delivery path, length 1');
    });
  });

  group('seam 4.5: detach', () {
    test('Synapses.unlink removes the downstream; later pulses do not arrive',
        () async {
      final synapses = Synapses();
      final host = Cell(synapses: synapses);
      final recorder = RecorderCell();

      await synapses.link(host, downstreamCell: recorder);
      synapses.call(Pulse<int>(1));
      expect(synapses.unlink(host, downstreamCell: recorder), isTrue);
      synapses.call(Pulse<int>(2));

      expect(recorder.receivedPayloads, [1]);
      print('SEAM|detach|Synapses.unlink(cell, downstreamCell:)'
          '|second update does not arrive');
    });
  });
}
