import 'package:cell_memory/cell_memory.dart';
import 'package:test/test.dart';

void main() {
  group('ManualScheduler', () {
    test('fires a due timer in order and never early', () {
      final scheduler = ManualScheduler();
      final fired = <String>[];
      scheduler.schedule(const Duration(milliseconds: 300), () {
        fired.add('slow');
      });
      scheduler.schedule(const Duration(milliseconds: 100), () {
        fired.add('fast');
      });

      scheduler.advance(const Duration(milliseconds: 50));
      expect(fired, isEmpty, reason: 'nothing is due yet');

      scheduler.advance(const Duration(milliseconds: 50));
      expect(fired, ['fast'], reason: 'the 100 ms timer is due');
      expect(scheduler.pendingCount, 1);

      scheduler.advance(const Duration(milliseconds: 200));
      expect(fired, ['fast', 'slow']);
      expect(scheduler.isPending, isFalse);
    });

    test('elapse() advances to the earliest pending timer', () {
      final scheduler = ManualScheduler();
      var fired = 0;
      scheduler.schedule(const Duration(milliseconds: 300), () => fired++);

      scheduler.elapse();
      expect(fired, 1);
      expect(scheduler.now, const Duration(milliseconds: 300));
    });

    test('elapse(dt) is advance(dt) and does not fire early', () {
      final scheduler = ManualScheduler();
      var fired = 0;
      scheduler.schedule(const Duration(seconds: 5), () => fired++);

      scheduler.elapse(const Duration(milliseconds: 300));
      expect(fired, 0, reason: 'a 5 s timer is not due after 300 ms');
      expect(scheduler.isPending, isTrue);
    });

    test('several timers due at the same instant fire in schedule order',
        () {
      final scheduler = ManualScheduler();
      final fired = <String>[];
      scheduler.schedule(const Duration(milliseconds: 100), () {
        fired.add('a');
      });
      scheduler.schedule(const Duration(milliseconds: 100), () {
        fired.add('b');
      });

      scheduler.advance(const Duration(milliseconds: 100));
      expect(fired, ['a', 'b']);
    });

    test('a callback scheduling a new timer participates in the advance',
        () {
      final scheduler = ManualScheduler();
      final fired = <String>[];
      scheduler.schedule(Duration.zero, () {
        fired.add('outer');
        scheduler.schedule(const Duration(milliseconds: 100), () {
          fired.add('inner');
        });
      });

      scheduler.advance(const Duration(milliseconds: 50));
      expect(fired, ['outer'], reason: 'the inner timer is not due yet');

      scheduler.advance(const Duration(milliseconds: 100));
      expect(fired, ['outer', 'inner'],
          reason: 'a timer scheduled from a fired callback participates '
              'in later advances');
    });

    test('handles cancel exactly their own timer', () {
      final scheduler = ManualScheduler();
      final fired = <String>[];
      final slow = scheduler.schedule(const Duration(milliseconds: 300), () {
        fired.add('slow');
      });
      scheduler.schedule(const Duration(milliseconds: 100), () {
        fired.add('fast');
      });

      slow.cancel();
      expect(scheduler.pendingCount, 1);

      scheduler.advance(const Duration(milliseconds: 300));
      expect(fired, ['fast']);
    });

    test('cancel drops every pending timer; dispose idempotent', () {
      final scheduler = ManualScheduler();
      var fired = 0;
      scheduler.schedule(const Duration(milliseconds: 100), () => fired++);
      scheduler.schedule(const Duration(milliseconds: 200), () => fired++);

      scheduler.cancel();
      expect(scheduler.isPending, isFalse);

      scheduler.dispose();
      scheduler.dispose();
      final handle = scheduler.schedule(const Duration(milliseconds: 100), () {
        fired++;
      });
      expect(handle.isPending, isFalse);
      scheduler.advance(const Duration(seconds: 1));
      expect(fired, 0);
    });

    test('advance rejects negative durations', () {
      final scheduler = ManualScheduler();
      expect(
        () => scheduler.advance(const Duration(milliseconds: -1)),
        throwsArgumentError,
      );
    });
  });

  group('TimerScheduler', () {
    test('fires a timer on real time and supports handle cancel', () async {
      final scheduler = TimerScheduler();
      var fired = 0;
      final handle = scheduler.schedule(const Duration(milliseconds: 20), () {
        fired++;
      });
      expect(handle.isPending, isTrue);
      handle.cancel();
      expect(handle.isPending, isFalse);

      scheduler.schedule(const Duration(milliseconds: 20), () => fired++);
      await Future<void>.delayed(const Duration(milliseconds: 60));
      expect(fired, 1);
      scheduler.dispose();
    });
  });
}
