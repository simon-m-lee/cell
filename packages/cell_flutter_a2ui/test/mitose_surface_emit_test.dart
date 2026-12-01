// Copyright (c) 2025-Present Lee Man Hoi Simon. See the AUTHORS file
// for details. Use of this source code is governed by a MIT or
// Apache-2.0 license that can be found in the LICENSE file.
//
// SPDX-License-Identifier: MIT OR Apache-2.0

import 'dart:convert';
import 'dart:io';

import 'package:cell_flutter_a2ui/cell_flutter_a2ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'mitose_fixture/counter-plan.dart';

String _read(String path) => File(path).readAsStringSync();

void main() {
  group('MitoseA2ui.messagesFor', () {
    test('equals the checked-in counter fixture JSON', () {
      final Object? decoded = jsonDecode(
        _read('test/mitose_fixture/counter-SURFACE.json'),
      );
      final List<Object?> expected = decoded! as List<Object?>;

      expect(MitoseA2ui.messagesFor(counterPlan), expected);
    });

    test('emitted cellIds come only from the plan', () {
      final List<Map<String, Object?>> messages = MitoseA2ui.messagesFor(
        counterPlan,
      );
      final Set<String> cellIds = <String>{};
      void visit(Object? value) {
        if (value is Map) {
          final Object? cellId = value['cellId'];
          if (cellId is String) {
            cellIds.add(cellId);
          }
          for (final Object? v in value.values) {
            visit(v);
          }
        } else if (value is List) {
          for (final Object? v in value) {
            visit(v);
          }
        }
      }

      visit(messages);

      expect(cellIds, {'counter', 'commands'});
    });

    test('a CellButton on a value cell throws', () {
      const MitoseSurfacePlan plan = MitoseSurfacePlan(
        stem: 'counter',
        surfaceId: 'main',
        cells: <MitoseCellRef>[
          MitoseCellRef(id: 'counter', kind: MitoseCellKind.value),
        ],
        components: <MitoseComponentSpec>[
          MitoseComponentSpec(
            id: 'inc',
            component: 'CellButton',
            cellId: 'counter',
          ),
        ],
      );

      expect(() => MitoseA2ui.messagesFor(plan), throwsArgumentError);
    });

    test('an unknown cell throws', () {
      const MitoseSurfacePlan plan = MitoseSurfacePlan(
        stem: 'counter',
        surfaceId: 'main',
        cells: <MitoseCellRef>[],
        components: <MitoseComponentSpec>[
          MitoseComponentSpec(
            id: 'count',
            component: 'CellValue',
            cellId: 'missing',
          ),
        ],
      );

      expect(() => MitoseA2ui.messagesFor(plan), throwsArgumentError);
    });

    test('an ingress behind a CellValue throws', () {
      const MitoseSurfacePlan plan = MitoseSurfacePlan(
        stem: 'counter',
        surfaceId: 'main',
        cells: <MitoseCellRef>[
          MitoseCellRef(id: 'commands', kind: MitoseCellKind.ingress),
        ],
        components: <MitoseComponentSpec>[
          MitoseComponentSpec(
            id: 'count',
            component: 'CellValue',
            cellId: 'commands',
          ),
        ],
      );

      expect(() => MitoseA2ui.messagesFor(plan), throwsArgumentError);
    });

    test('duplicate component ids throw', () {
      const MitoseSurfacePlan plan = MitoseSurfacePlan(
        stem: 'counter',
        surfaceId: 'main',
        cells: <MitoseCellRef>[
          MitoseCellRef(id: 'counter', kind: MitoseCellKind.value),
        ],
        components: <MitoseComponentSpec>[
          MitoseComponentSpec(
            id: 'count',
            component: 'CellValue',
            cellId: 'counter',
          ),
          MitoseComponentSpec(
            id: 'count',
            component: 'CellValue',
            cellId: 'counter',
          ),
        ],
      );

      expect(() => MitoseA2ui.messagesFor(plan), throwsArgumentError);
    });

    test('an empty stem throws', () {
      const MitoseSurfacePlan plan = MitoseSurfacePlan(
        stem: '',
        surfaceId: 'main',
        cells: <MitoseCellRef>[],
        components: <MitoseComponentSpec>[],
      );

      expect(() => MitoseA2ui.messagesFor(plan), throwsArgumentError);
    });

    test('field on a CellButton throws', () {
      const MitoseSurfacePlan plan = MitoseSurfacePlan(
        stem: 'counter',
        surfaceId: 'main',
        cells: <MitoseCellRef>[
          MitoseCellRef(id: 'commands', kind: MitoseCellKind.ingress),
        ],
        components: <MitoseComponentSpec>[
          MitoseComponentSpec(
            id: 'inc',
            component: 'CellButton',
            cellId: 'commands',
            field: 'name',
          ),
        ],
      );

      expect(() => MitoseA2ui.messagesFor(plan), throwsArgumentError);
    });
  });

  group('MitoseA2ui.catalogMarkdown', () {
    test('contains the presentation row, not the logic rows', () {
      final String markdown = MitoseA2ui.catalogMarkdown(counterPlan);

      expect(markdown, contains('R3'));
      expect(markdown, contains('CellValue'));
      expect(markdown, contains('CellButton'));
      expect(markdown, contains('counter'));
      expect(markdown, contains('commands'));
      expect(markdown, isNot(contains('| R1 |')));
      expect(markdown, isNot(contains('| R2 |')));
    });

    test('omits the Blocked heading when nothing is blocked', () {
      final String markdown = MitoseA2ui.catalogMarkdown(counterPlan);

      expect(markdown, isNot(contains('## Blocked')));
    });

    test('writes the Blocked heading when lines are given', () {
      final String markdown = MitoseA2ui.catalogMarkdown(
        counterPlan,
        blocked: <String>['no cell id for <noun>'],
      );

      expect(markdown, contains('## Blocked'));
      expect(markdown, contains('- no cell id for <noun>'));
    });
  });

  group('MitoseA2ui.surfaceLibrary', () {
    test('defines the two functions and no policy calls', () {
      final String source = MitoseA2ui.surfaceLibrary(counterPlan);

      expect(source, contains('counterSurfaceMessages'));
      expect(source, contains('counterProcessor'));
      expect(source, isNot(contains('Cell.observe')));
      expect(source, isNot(contains('txApply')));
      expect(source, isNot(contains('Cell.state')));
      expect(source, isNot(contains('Cell.ingress')));
      expect(source, isNot(contains('void main')));
    });

    test('tide-warden becomes tideWarden', () {
      const MitoseSurfacePlan plan = MitoseSurfacePlan(
        stem: 'tide-warden',
        surfaceId: 'main',
        cells: <MitoseCellRef>[],
        components: <MitoseComponentSpec>[],
      );

      expect(MitoseA2ui.surfaceLibrary(plan), contains('tideWarden'));
    });
  });

  group('guide bans', () {
    const String seam =
        'The instruction decides, the chain assembles, the observer glues. '
        'No Tissue writes in the instruction. '
        '`Cell.observe` is the only glue.';

    test('both docs quote the seam sentence', () {
      final String guide = _read('doc/HowTo-Mitose-A2ui.md');
      final String generator = _read('doc/A2UI-SURFACE-AI-Generator.md');

      expect(guide, contains(seam));
      expect(generator, contains(seam));
    });

    test('neither doc adds flutter to a Demo', () {
      final String guide = _read('doc/HowTo-Mitose-A2ui.md');
      final String generator = _read('doc/A2UI-SURFACE-AI-Generator.md');

      expect(guide, isNot(contains('import package:flutter')));
      expect(generator, isNot(contains('import package:flutter')));
    });

    test('neither doc invents policy in a button', () {
      final String guide = _read('doc/HowTo-Mitose-A2ui.md');
      final String generator = _read('doc/A2UI-SURFACE-AI-Generator.md');

      expect(
        guide,
        isNot(contains('just increment the counter in the button')),
      );
      expect(
        generator,
        isNot(contains('just increment the counter in the button')),
      );
    });

    test('the upstream hook continues when the guide is absent', () {
      final String hook = _read('doc/upstream/mitose-ui-hook.md');

      expect(hook, contains('not available, continue'));
      expect(hook, contains(seam));
    });

    test('the generator points at the fixture JSON instead of pasting', () {
      final String generator = _read('doc/A2UI-SURFACE-AI-Generator.md');

      expect(generator, contains('counter-SURFACE.json'));
    });
  });
}
