import 'body.dart';
import 'models.dart';
import 'store.dart';

/// Gym numbers for a date range: sessions, and how often each muscle was hit
/// (from the tags you pick when you log a session).
class GymStats {
  GymStats(AppStore s, {int? from, int? to}) : to = to ?? todayKey() {
    final gyms = s.habits.where(isGymHabit).toList();
    final ids = {for (final h in gyms) h.id};
    for (final h in gyms) {
      for (final t in h.tags) {
        muscles.putIfAbsent(t, () => 0);
      }
    }
    final done = <int>{};
    final all = <int>{};
    for (final h in gyms) {
      for (final e in s.entriesFor(h.id)) {
        if (!e.done || e.day > this.to) continue;
        all.add(e.day);
        for (final t in e.tags) {
          final prev = lastHit[t];
          if (prev == null || e.day > prev) lastHit[t] = e.day;
        }
        if (from != null && e.day < from) continue;
        done.add(e.day);
        for (final t in e.tags) {
          muscles[t] = (muscles[t] ?? 0) + 1;
        }
      }
    }
    this.from = from ?? (all.isEmpty ? this.to : all.reduce((a, b) => a < b ? a : b));
    sessions = done.length;
    lastSession = all.isEmpty ? null : all.reduce((a, b) => a > b ? a : b);
    tagged = done.where((d) => ids.any((id) => s.entry(id, d)?.tags.isNotEmpty ?? false)).length;
  }

  late final int from;
  final int to;
  late final int sessions, tagged;
  int? lastSession;

  /// Muscle tag -> sessions in range (every tag on a gym habit is listed, even at 0).
  final Map<String, int> muscles = {};

  /// Muscle tag -> last day it was hit (any time up to [to]).
  final Map<String, int> lastHit = {};

  int get days => to - from + 1;
  double get perWeek => days <= 0 ? 0 : sessions / days * 7;

  /// Muscles sorted most hit first.
  List<MapEntry<String, int>> get ranked => muscles.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
}
