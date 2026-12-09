import 'package:freezed_annotation/freezed_annotation.dart';

part 'filter_count_state.freezed.dart';

/// How many products the filter sheet's draft would show.
@freezed
sealed class FilterCountState with _$FilterCountState {
  const factory initial() = FilterCountInitial;

  /// Counting the latest draft; [last] is the previous count, kept on the
  /// button so it does not flicker.
  const factory counting({int? last}) = FilterCountCounting;

  const factory counted(int total) = FilterCountCounted;

  /// No count (offline, an error, or the server sent no total): the button
  /// falls back to "عرض النتائج".
  const factory unavailable() = FilterCountUnavailable;
}
