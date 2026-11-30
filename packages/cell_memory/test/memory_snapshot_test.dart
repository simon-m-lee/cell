import 'package:cell_memory/cell_memory.dart';
import 'package:test/test.dart';

void main() {
  group('MemorySnapshot', () {
    test('defaults describe an unloaded record', () {
      const snapshot = MemorySnapshot(status: MemoryStatus.unloaded);
      expect(snapshot.revision, 0);
      expect(snapshot.generation, isNull);
      expect(snapshot.loaded, isFalse);
      expect(snapshot.dirty, isFalse);
      expect(snapshot.attached, isFalse);
      expect(snapshot.lastError, isNull);
      expect(snapshot.conflict, isNull);
    });

    test('withStatus copies every field and replaces the status', () {
      const original = MemorySnapshot(
        status: MemoryStatus.dirty,
        revision: 3,
        generation: 'g',
        loaded: true,
        dirty: true,
        attached: true,
        lastError: 'err',
      );
      final clean = original.withStatus(MemoryStatus.clean);
      expect(clean.status, MemoryStatus.clean);
      expect(clean.revision, 3);
      expect(clean.generation, 'g');
      expect(clean.loaded, isTrue);
      expect(clean.dirty, isTrue);
      expect(clean.attached, isTrue);
      expect(clean.lastError, 'err');
    });

    test('equality is structural', () {
      const a = MemorySnapshot(status: MemoryStatus.clean, revision: 2);
      const b = MemorySnapshot(status: MemoryStatus.clean, revision: 2);
      const c = MemorySnapshot(status: MemoryStatus.clean, revision: 3);
      expect(a, b);
      expect(a, isNot(c));
    });
  });

  group('MemoryConflictPolicy', () {
    test('the factories produce the four shapes', () {
      expect(MemoryConflictPolicy.fail(), isA<MemoryConflictPolicy>());
      expect(MemoryConflictPolicy.overwrite(), isA<MemoryConflictPolicy>());
      expect(MemoryConflictPolicy.adopt(), isA<MemoryConflictPolicy>());
      final merge = MemoryConflictPolicy.merge((local, remote) => remote);
      expect(merge, isA<MemoryConflictPolicy>());
    });
  });

  group('MemoryResolution', () {
    test('the factories produce the three shapes', () {
      expect(MemoryResolution.keepLocal(), isA<MemoryResolution>());
      expect(MemoryResolution.takeRemote(), isA<MemoryResolution>());
      expect(
        MemoryResolution.merge((local, remote) => remote),
        isA<MemoryResolution>(),
      );
    });
  });

  group('LoadResult', () {
    test('carries the restored value and the applied flag', () {
      const hit = LoadResult<int>(restored: 7, applied: true);
      expect(hit.restored, 7);
      expect(hit.applied, isTrue);

      const miss = LoadResult<int>(restored: null, applied: false);
      expect(miss.restored, isNull);
      expect(miss.applied, isFalse);
    });
  });
}
