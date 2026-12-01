import 'package:cell_flutter/cell_flutter.dart';
import 'package:cell_flutter/devtools.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('uses devtools through the main barrel', (tester) async {
    CellFlutterDevTools.enable();
    final cell = Cell.state<int>(initial: 1);
    CellFlutterDevTools.register('demo', cell.cell);

    final errors = cell.cell.recordPulses().recordErrorPulses();
    expect(errors, isEmpty);
  });
}
