import 'package:flutter_test/flutter_test.dart';
import 'package:wisbin/data/mock_repository.dart';
import 'package:wisbin/domain/waste.dart';
import 'package:wisbin/l10n/app_localizations_ar.dart';
import 'package:wisbin/l10n/app_localizations_en.dart';
import 'package:wisbin/l10n/l10n.dart';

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

  test('activity time changes from minutes to hours, days, and months', () {
    final english = AppLocalizationsEn();
    expect(english.relativeTimeFromMinutes(59), '59 minutes ago');
    expect(english.relativeTimeFromMinutes(60), '1 hour ago');
    expect(english.relativeTimeFromMinutes(1500), '1 day ago');
    expect(english.relativeTimeFromMinutes(99999), '2 months ago');
  });

  test('Arabic station overview uses the requested shorter title', () {
    expect(AppLocalizationsAr().stationOverview, 'نظرة عامة');
  });
}
