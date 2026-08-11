enum WasteType { metal, plastic, paper, other }

extension WasteTypeBinMapping on WasteType {
  int get binNumber => switch (this) {
    WasteType.metal => 1,
    WasteType.plastic => 2,
    WasteType.paper => 3,
    WasteType.other => 4,
  };

  static WasteType forBin(int binNumber) => switch (binNumber) {
    1 => WasteType.metal,
    2 => WasteType.plastic,
    3 => WasteType.paper,
    4 => WasteType.other,
    _ => throw ArgumentError.value(binNumber, 'binNumber', 'Must be 1–4'),
  };
}

class BinStatus {
  const BinStatus({required this.type, required this.fillPercent});
  final WasteType type;
  final int fillPercent;
  int get number => type.binNumber;
}

class WasteEvent {
  WasteEvent({
    required this.type,
    required this.binNumber,
    required this.confidencePercent,
    required this.minutesAgo,
  }) : assert(
         binNumber == type.binNumber,
         'Waste events must use the canonical WISBIN category-to-bin mapping.',
       );

  final WasteType type;
  final int binNumber;
  final int confidencePercent;
  final int minutesAgo;
}
