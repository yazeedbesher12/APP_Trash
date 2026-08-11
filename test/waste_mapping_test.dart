import 'package:flutter_test/flutter_test.dart';
import 'package:wisbin/data/mock_repository.dart';
import 'package:wisbin/domain/waste.dart';

void main() {
  test('canonical category-to-bin mapping is exact', () {
    expect(WasteType.values, hasLength(4));
    expect(WasteType.metal.binNumber, 1);
    expect(WasteType.plastic.binNumber, 2);
    expect(WasteType.paper.binNumber, 3);
    expect(WasteType.other.binNumber, 4);
    expect(WasteTypeBinMapping.forBin(1), WasteType.metal);
    expect(WasteTypeBinMapping.forBin(4), WasteType.other);
  });

  test('Glass is not a standalone waste category', () {
    expect(WasteType.values.map((type) => type.name), isNot(contains('glass')));
  });

  test('all deterministic mock events use their canonical bin', () {
    for (final event in MockWisbinRepository.events) {
      expect(
        event.binNumber,
        event.type.binNumber,
        reason: '${event.type.name} was routed incorrectly',
      );
    }
  });

  test('all bins are ordered and mapped canonically', () {
    expect(MockWisbinRepository.bins.map((bin) => bin.number), [1, 2, 3, 4]);
    expect(MockWisbinRepository.bins.map((bin) => bin.type), WasteType.values);
  });
}
