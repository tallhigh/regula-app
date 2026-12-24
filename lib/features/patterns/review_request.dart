import 'package:regula/domain/day.dart';

/// How often the stores may be asked for a rating in [reviewRequestPeriod].
const maxReviewRequests = 3;

/// A year in days. It moves along with today, so there are never more than
/// [maxReviewRequests] in any year.
const reviewRequestPeriod = 365;

/// No request on a day with this much pain or more, from 0 to 5.
const reviewRequestPainLimit = 4;

/// Whether the user may be asked for a rating in the store.
///
/// Nothing calls it yet, see `docs/patterns-screen.md`. [earlierRequests] are
/// the days on which somebody was asked. A day after [today] counts too: then
/// the clock of the phone was set back. [painToday] is null if nothing is
/// recorded.
bool mayRequestReview({
  required bool hasOpenedSummary,
  required bool hasSharedReport,
  required Iterable<Day> earlierRequests,
  required Day today,
  required int? painToday,
}) {
  if (!hasOpenedSummary && !hasSharedReport) return false;
  if (painToday != null && painToday >= reviewRequestPainLimit) return false;
  final recent = earlierRequests.where(
    (day) => today.difference(day) < reviewRequestPeriod,
  );
  return recent.length < maxReviewRequests;
}
