import 'package:flutter_test/flutter_test.dart';
import 'package:water_level_monitor/app_constants.dart';
import 'package:water_level_monitor/features/user/providers/alerts_provider.dart';

void main() {
  test('clearResolvedAlerts touches only resolved, not-yet-cleared alerts', () {
    final docs = <(String, Map<String, dynamic>)>[
      ('a', {'status': AppConstants.alertResolved}),
      ('b', {'status': AppConstants.alertResolved, 'clearedByOwner': true}),
      ('c', {'status': AppConstants.alertActive}),
      ('d', {'status': AppConstants.alertAcknowledged}),
      ('e', {'status': AppConstants.alertResolved, 'clearedByOwner': false}),
    ];
    expect(alertsToClear(docs).toList(), ['a', 'e']);
  });

  test('batch size stays under the Firestore limit of 500', () {
    expect(clearBatchSize <= 500, isTrue);
  });
}
