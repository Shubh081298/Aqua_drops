import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:water_level_monitor/features/user/providers/user_device_provider.dart';
import 'package:water_level_monitor/models/device_config_model.dart';

void main() {
  final now = DateTime(2026, 12, 21, 12);
  Map<String, dynamic> n(String id, int rssi, Duration ago) =>
      {'nodeId': id, 'rssi': rssi, 'seenAt': Timestamp.fromDate(now.subtract(ago))};

  test('hides the paired node and old scan results, strongest first', () {
    final list = pairableNodes([
      n('327BAC61', -89, const Duration(seconds: 20)),   // already paired
      n('AAAA0001', -100, const Duration(seconds: 10)),
      n('BBBB0002', -70, const Duration(seconds: 30)),
      n('CCCC0003', -60, const Duration(minutes: 5)),     // old scan
    ], pairedNodeId: '327bac61', now: now);
    expect(list.map((e) => e.nodeId), ['BBBB0002', 'AAAA0001']);
  });

  test('no paired node: all fresh nodes are offered', () {
    final list = pairableNodes([n('327BAC61', -89, const Duration(seconds: 5))], now: now);
    expect(list.single.nodeId, '327BAC61');
  });

  test('ugActive only when UG is on AND the source is the UG tank', () {
    DeviceConfigModel c(String src, bool ug) => DeviceConfigModel(
        operatingMode: 'auto', minLevelPercent: 20, maxLevelPercent: 90,
        motorEnabled: true, cooldownMinutes: 5,
        sourceType: src, ugTankEnabled: ug);
    expect(c('ug_tank', true).ugActive, isTrue);
    expect(c('ug_tank', false).ugActive, isFalse);
    expect(c('municipal', true).ugActive, isFalse);
    expect(c('open_well', true).ugActive, isFalse);
  });
}
