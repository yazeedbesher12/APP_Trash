import '../domain/waste.dart';

abstract final class MockRepository {
  static const bins = <BinStatus>[
    BinStatus(type: WasteType.metal, fillPercent: 42),
    BinStatus(type: WasteType.plastic, fillPercent: 76),
    BinStatus(type: WasteType.paper, fillPercent: 58),
    BinStatus(type: WasteType.other, fillPercent: 84),
  ];

  static final events = <WasteEvent>[
    WasteEvent(
      type: WasteType.metal,
      binNumber: 1,
      confidencePercent: 98,
      minutesAgo: 3,
    ),
    WasteEvent(
      type: WasteType.plastic,
      binNumber: 2,
      confidencePercent: 94,
      minutesAgo: 8,
    ),
    WasteEvent(
      type: WasteType.paper,
      binNumber: 3,
      confidencePercent: 91,
      minutesAgo: 14,
    ),
    WasteEvent(
      type: WasteType.other,
      binNumber: 4,
      confidencePercent: 73,
      minutesAgo: 21,
    ),
    WasteEvent(
      type: WasteType.plastic,
      binNumber: 2,
      confidencePercent: 96,
      minutesAgo: 29,
    ),
    WasteEvent(
      type: WasteType.metal,
      binNumber: 1,
      confidencePercent: 89,
      minutesAgo: 37,
    ),
  ];

  static const distribution = <WasteType, int>{
    WasteType.metal: 24,
    WasteType.plastic: 38,
    WasteType.paper: 26,
    WasteType.other: 12,
  };
}
