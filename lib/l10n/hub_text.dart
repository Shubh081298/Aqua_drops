import 'app_localizations.dart';

/// The hub writes alert messages and motor fault reasons in English
/// (firmware control.ino, motor_health.ino, ug_tank.ino). This turns each
/// known sentence into the app language, keeping its numbers. A sentence
/// that matches no pattern (older or newer firmware) is returned unchanged.
String localizeHubText(AppLocalizations l, String raw) {
  final s = raw.trim();
  for (final r in _rules) {
    final m = r.re.firstMatch(s);
    if (m != null) return r.build(l, m);
  }
  return raw.replaceAll(' — ', ' · ');
}

class _Rule {
  const _Rule(this.re, this.build);
  final RegExp re;
  final String Function(AppLocalizations l, RegExpMatch m) build;
}

// "—" in the firmware; also accept a plain hyphen.
const _d = r'\s*[—–-]\s*';

String _g(RegExpMatch m, int i) => m.group(i) ?? '';

String _levelState(AppLocalizations l, String v) => switch (v) {
  'unknown' => l.hubLevelUnknown,
  'stale'   => l.hubLevelStale,
  'fault'   => l.hubLevelFault,
  _         => v,
};

final _rules = <_Rule>[
  // control.ino: alerts
  _Rule(RegExp(r'^Motor started automatically at (\d+)%$'),
      (l, m) => l.hubMsgAutoStart(_g(m, 1))),
  _Rule(RegExp(r'^Motor running but the hub relay is OFF \(([\d.]+) A\)'),
      (l, m) => l.hubMsgRelayOff(_g(m, 1))),
  _Rule(RegExp('^Tank full \\((\\d+)%\\)${_d}motor stopped\$'),
      (l, m) => l.hubMsgTankFull(_g(m, 1))),
  _Rule(RegExp(r'^Water level (\d+)% \(alert at (\d+)%\)$'),
      (l, m) => l.hubMsgLowWater(_g(m, 1), _g(m, 2))),
  _Rule(RegExp(r'^No signal from tank node for (\d+) min$'),
      (l, m) => l.hubMsgNodeSilent(_g(m, 1))),
  _Rule(RegExp('^Tank level (\\w+) near full${_d}motor stopped\$'),
      (l, m) => l.hubMsgLevelBadNearFull(_levelState(l, _g(m, 1)))),
  _Rule(RegExp('^Tank level (\\w+) for 2 min${_d}motor stopped\$'),
      (l, m) => l.hubMsgLevelBad2Min(_levelState(l, _g(m, 1)))),
  // motor_health.ino
  _Rule(RegExp(r'^Motor started (\d+) times in the last hour'),
      (l, m) => l.hubMsgShortCycle(_g(m, 1))),
  _Rule(RegExp(r'^Phase currents unbalanced (\d+)%'),
      (l, m) => l.hubMsgImbalanceWarn(_g(m, 1))),
  _Rule(RegExp(r'^Running current rising \((\d+)% of normal\)'),
      (l, m) => l.hubMsgDrift(_g(m, 1))),
  // ug_tank.ino
  _Rule(RegExp('^UG tank empty${_d}motor stopped\$'), (l, m) => l.hubMsgUgEmptyStopped),
  _Rule(RegExp('^UG tank empty${_d}motor blocked\$'), (l, m) => l.hubMsgUgEmptyBlocked),
  // control.ino: motor fault reasons (alert message and status.faultReason)
  _Rule(RegExp(r'^phase missing at start \(L(\d)\)$'),
      (l, m) => l.hubMsgPhaseMissingStart(_g(m, 1))),
  _Rule(RegExp(r'^no current after start$'), (l, m) => l.hubMsgNoCurrent),
  _Rule(RegExp(r'^max runtime (\d+) min reached$'),
      (l, m) => l.hubMsgMaxRuntime(_g(m, 1))),
  _Rule(RegExp(r'^overload ([\d.]+) A > ([\d.]+) A$'),
      (l, m) => l.hubMsgOverload(_g(m, 1), _g(m, 2))),
  _Rule(RegExp(r'^current lost while running$'), (l, m) => l.hubMsgCurrentLost),
  _Rule(RegExp(r'^phase loss on L(\d)$'), (l, m) => l.hubMsgPhaseLoss(_g(m, 1))),
  _Rule(RegExp(r'^phase imbalance (\d+)%$'),
      (l, m) => l.hubMsgPhaseImbalanceStop(_g(m, 1))),
  _Rule(RegExp(r'^dry run: ([\d.]+) A < 60% of ([\d.]+) A$'),
      (l, m) => l.hubMsgDryRunCurrent(_g(m, 1), _g(m, 2))),
  _Rule(RegExp('^No water at inlet for (\\d+) s$_d'),
      (l, m) => l.hubMsgInletDry(_g(m, 1))),
  _Rule(RegExp('^Tank level not rising for (\\d+) min$_d'),
      (l, m) => l.hubMsgNoRise(_g(m, 1))),
];
