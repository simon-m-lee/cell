// Copyright (c) 2025-Present Lee Man Hoi Simon. See the AUTHORS file
// for details. Use of this source code is governed by a MIT or
// Apache-2.0 license that can be found in the LICENSE file.
//
// SPDX-License-Identifier: MIT OR Apache-2.0

import 'package:cell/cell.dart';
import 'package:test/test.dart';

TestCell _rule() => TestCell<Cell>((v, {host, arguments, user}) => true);

void main() {
  setUp(() => CellNucleusGovernanceRegistry.forceReset());

  group('CellNucleusGovernanceRegistry', () {
    test('is empty after forceReset', () {
      expect(CellNucleusGovernanceRegistry.size, 0);
    });

    test('register increments size', () {
      CellNucleusGovernanceRegistry.register('a', _rule());
      expect(CellNucleusGovernanceRegistry.size, 1);
    });

    test('registering the same tag replaces the previous rule', () {
      final ruleA = _rule();
      final ruleB = _rule();
      CellNucleusGovernanceRegistry.register('a', ruleA);
      CellNucleusGovernanceRegistry.register('a', ruleB);
      expect(CellNucleusGovernanceRegistry.size, 1);
      expect(CellNucleusGovernanceRegistry.lookup('registered:a'), same(ruleB));
    });

    test('registering different tags accumulates', () {
      final rA = _rule();
      final rB = _rule();
      CellNucleusGovernanceRegistry.register('a', rA);
      CellNucleusGovernanceRegistry.register('b', rB);
      expect(CellNucleusGovernanceRegistry.size, 2);
      expect(CellNucleusGovernanceRegistry.lookup('registered:a'), same(rA));
      expect(CellNucleusGovernanceRegistry.lookup('registered:b'), same(rB));
    });

    test('unregister removes', () {
      CellNucleusGovernanceRegistry.register('a', _rule());
      CellNucleusGovernanceRegistry.unregister('a');
      expect(CellNucleusGovernanceRegistry.size, 0);
      expect(CellNucleusGovernanceRegistry.lookup('registered:a'), isNull);
    });

    test('unregistering a missing tag is a no-op', () {
      CellNucleusGovernanceRegistry.unregister('missing');
      expect(CellNucleusGovernanceRegistry.size, 0);
    });

    test('lookup resolves a prefixed tag to the identical rule', () {
      final rA = _rule();
      CellNucleusGovernanceRegistry.register('a', rA);
      expect(CellNucleusGovernanceRegistry.lookup('registered:a'), same(rA));
    });

    test('lookup rejects unprefixed tags', () {
      final rA = _rule();
      CellNucleusGovernanceRegistry.register('a', rA);
      expect(CellNucleusGovernanceRegistry.lookup('a'), isNull);
    });

    test('lookup returns null for a missing key', () {
      expect(
          CellNucleusGovernanceRegistry.lookup('registered:missing'), isNull);
    });

    test('lookup on an empty registry returns null', () {
      expect(CellNucleusGovernanceRegistry.lookup('registered:a'), isNull);
    });

    test('bareKeyOf strips the prefix', () {
      expect(CellNucleusGovernanceRegistry.bareKeyOf('registered:foo'), 'foo');
    });

    test('bareKeyOf passes through unprefixed tags', () {
      expect(CellNucleusGovernanceRegistry.bareKeyOf('foo'), 'foo');
    });

    test('bareKeyOf on a bare prefix yields the empty key', () {
      expect(CellNucleusGovernanceRegistry.bareKeyOf('registered:'), '');
    });

    test('tagOf returns the key of a registered rule', () {
      final rA = _rule();
      CellNucleusGovernanceRegistry.register('a', rA);
      expect(CellNucleusGovernanceRegistry.tagOf(rA), 'a');
    });

    test('tagOf returns null for an unregistered rule', () {
      expect(CellNucleusGovernanceRegistry.tagOf(_rule()), isNull);
    });

    test('tagOf returns null for allowAll even when registered', () {
      CellNucleusGovernanceRegistry.register('builtin', TestCell.allowAll);
      expect(CellNucleusGovernanceRegistry.tagOf(TestCell.allowAll), isNull);
    });

    test('tagOf returns null for readOnly even when registered', () {
      CellNucleusGovernanceRegistry.register('builtin', TestCell.readOnly);
      expect(CellNucleusGovernanceRegistry.tagOf(TestCell.readOnly), isNull);
    });

    test('tagOf uses identity, not equality', () {
      final rA = _rule();
      CellNucleusGovernanceRegistry.register('a', rA);
      // A structurally equal but not identical rule does not resolve.
      final rAClone = _rule();
      expect(CellNucleusGovernanceRegistry.tagOf(rAClone), isNull);
    });

    test('tagOf distinguishes rules registered under different tags', () {
      final rA = _rule();
      final rB = _rule();
      CellNucleusGovernanceRegistry.register('a', rA);
      CellNucleusGovernanceRegistry.register('b', rB);
      expect(CellNucleusGovernanceRegistry.tagOf(rA), 'a');
      expect(CellNucleusGovernanceRegistry.tagOf(rB), 'b');
    });

    test('a rule registered under two tags maps to one of them', () {
      final rA = _rule();
      CellNucleusGovernanceRegistry.register('a', rA);
      CellNucleusGovernanceRegistry.register('b', rA);
      expect(CellNucleusGovernanceRegistry.size, 2);
      // Iteration order is unspecified: either key is correct.
      expect(
        CellNucleusGovernanceRegistry.tagOf(rA),
        anyOf('a', 'b'),
      );
    });

    test('forceReset clears', () {
      CellNucleusGovernanceRegistry.register('a', _rule());
      CellNucleusGovernanceRegistry.forceReset();
      expect(CellNucleusGovernanceRegistry.size, 0);
      expect(CellNucleusGovernanceRegistry.lookup('registered:a'), isNull);
    });

    test('register accepts a TestCell<Cell> subtype instance', () {
      // Proves the supertype contract: any TestCell<C extends Cell> instance
      // is accepted. The cross-package TestTissue proof (TestTissue extends
      // TestCell) is covered by the cell_tissue integration suite.
      final typed = TestCell<Cell>((v, {host, arguments, user}) => true);
      CellNucleusGovernanceRegistry.register('typed', typed);
      expect(CellNucleusGovernanceRegistry.lookup('registered:typed'),
          same(typed));
    });
  });

  group('CellNucleusGovernanceResolver', () {
    test('is a function type', () {
      TestCell? myFn(String tag) => CellNucleusGovernanceRegistry.lookup(tag);
      expect(myFn, isA<CellNucleusGovernanceResolver>());
    });

    test('composes with CellNucleusGovernanceRegistry.lookup', () {
      CellNucleusGovernanceResolver? makeResolver() =>
          (String tag) => CellNucleusGovernanceRegistry.lookup(tag);
      final rA = _rule();
      CellNucleusGovernanceRegistry.register('a', rA);
      expect(makeResolver()?.call('registered:a'), same(rA));
      expect(makeResolver()?.call('registered:missing'), isNull);
    });
  });
}
