import '../models/level_stage.dart';
import 'app_localizations.dart';

/// Model values stay English (logic, Firestore); these are the words shown.
extension LevelStageL10n on LevelStage {
  String text(AppLocalizations l) => switch (this) {
        LevelStage.empty => l.levelStageEmpty,
        LevelStage.low   => l.levelStageLow,
        LevelStage.half  => l.levelStageHalf,
        LevelStage.high  => l.levelStageHigh,
        LevelStage.full  => l.levelStageFull,
      };
}

/// Word for a raw percent (DeviceStatusModel.levelLabel, translated).
String levelWordText(AppLocalizations l, int percent) => switch (percent) {
      0     => l.levelWordEmpty,
      <= 25 => l.levelWordLow,
      <= 50 => l.levelWordHalf,
      <= 75 => l.levelWordGood,
      <= 99 => l.levelWordHigh,
      _     => l.levelWordFull,
    };
