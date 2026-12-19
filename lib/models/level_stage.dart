/// Tank level stage, decided by WHICH FLOAT is wet — not by the raw percent.
///
/// The hub reports the percent of the highest wet float (0 when no float is wet).
/// Floats come from config: OHT `levelPercentages` (3 or 4 floats),
/// UG `ugLevelPercentages` (always 3 floats).
///
///   no float wet           → empty   (below the bottom float)
///   bottom float only      → low
///   middle float(s)        → half (3 floats) / half, high (4 floats)
///   top float              → full
///
/// Logic only. Colours / wording on screen belong to the UI.
enum LevelStage { empty, low, half, high, full }

extension LevelStageText on LevelStage {
  String get label => switch (this) {
        LevelStage.empty => 'Empty',
        LevelStage.low   => 'Low',
        LevelStage.half  => 'Half',
        LevelStage.high  => 'High',
        LevelStage.full  => 'Full',
      };

  /// Empty or Low: the bottom float is the last one wet, or none is.
  bool get isEmptyOrLow => this == LevelStage.empty || this == LevelStage.low;
}

/// Stage for [percent] given the float positions [floats] (ascending, bottom first).
LevelStage levelStageFor(int percent, List<int> floats) {
  if (percent <= 0 || floats.isEmpty) return LevelStage.empty;
  // highest float at or below the reported percent
  var idx = -1;
  for (var i = 0; i < floats.length; i++) {
    if (percent >= floats[i]) idx = i;
  }
  final n = floats.length;
  if (idx < 0)      return LevelStage.low;    // above 0 but under the bottom float value
  if (idx == n - 1) return LevelStage.full;   // top float
  if (idx == 0)     return LevelStage.low;    // bottom float only
  if (n >= 4 && idx == n - 2) return LevelStage.high;
  return LevelStage.half;
}
