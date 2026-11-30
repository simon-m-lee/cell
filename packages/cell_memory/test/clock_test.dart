import 'package:cell_memory/cell_memory.dart';
import 'package:test/test.dart';

void main() {
  group('ManualMemoryClock', () {
    test('starts at the Unix epoch and only moves when told', () {
      final clock = ManualMemoryClock();
      expect(clock.now(), DateTime.fromMillisecondsSinceEpoch(0));

      clock.advance(const Duration(seconds: 3));
      expect(clock.now(), DateTime.fromMillisecondsSinceEpoch(3000));

      clock.advance(const Duration(seconds: 1));
      expect(clock.now(), DateTime.fromMillisecondsSinceEpoch(4000));
    });

    test('set moves the instant to an arbitrary point', () {
      final clock = ManualMemoryClock();
      final instant = DateTime.utc(2026, 11, 30, 12, 0, 0);
      clock.set(instant);
      expect(clock.now(), instant);
    });
  });

  group('SystemMemoryClock', () {
    test('tracks the wall clock', () {
      final clock = const SystemMemoryClock();
      final before = DateTime.now();
      final now = clock.now();
      final after = DateTime.now();
      expect(now.isBefore(before) || now.isAtSameMomentAs(before), isTrue);
      expect(now.isAfter(after) || now.isAtSameMomentAs(after), isTrue);
    });
  });
}
