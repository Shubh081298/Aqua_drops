import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../models/history_entry_model.dart';
import '../../../app_constants.dart';
import '../../../l10n/l10n.dart';

final _db = FirebaseFirestore.instance;

enum HistoryRange { h24, d7, d30 }

extension HistoryRangeExt on HistoryRange {
  String get label => switch (this) {
    HistoryRange.h24 => l10nNow.historyRange24h,
    HistoryRange.d7  => l10nNow.historyRange7d,
    HistoryRange.d30 => l10nNow.historyRange30d,
  };
  Duration get duration => switch (this) {
    HistoryRange.h24 => const Duration(hours: 24),
    HistoryRange.d7  => const Duration(days: 7),
    HistoryRange.d30 => const Duration(days: 30),
  };
  int get limitDocs => switch (this) {
    HistoryRange.h24 => 288,  // every 5 min for 24h
    HistoryRange.d7  => 336,  // every 30 min for 7d
    HistoryRange.d30 => 360,  // every 2h for 30d
  };
}

final historyRangeProvider =
    StateProvider<HistoryRange>((_) => HistoryRange.h24);

final deviceHistoryProvider =
    FutureProvider.family<List<HistoryEntryModel>, ({String deviceId, HistoryRange range})>(
  (ref, args) async {
    final since = DateTime.now().subtract(args.range.duration);
    final snap = await _db
        .collection(AppConstants.colDevices)
        .doc(args.deviceId)
        .collection(AppConstants.colHistory)
        .where('timestamp', isGreaterThan: Timestamp.fromDate(since))
        .orderBy('timestamp', descending: false)
        .limit(args.range.limitDocs)
        .get();
    return snap.docs
        .map((d) => HistoryEntryModel.fromFirestore(
            d as DocumentSnapshot<Map<String, dynamic>>))
        .toList();
  },
);
