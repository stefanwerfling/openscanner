import 'dart:math' as math;

/// Decides when a detected page is held steady enough to capture it.
///
/// Hand-held scanning jitters: a strict frame-to-frame comparison resets
/// on every small jerk. Instead, each new corner set is compared with the
/// *average* of the frames since the steady period began, so jitter around
/// a stable position is tolerated while real movement (more than
/// [tolerance]) starts over. Up to [maxMissed] frames in a row without a
/// detection (e.g. motion blur) are ignored.
class SteadyTracker {
  SteadyTracker({
    this.holdTime = const Duration(milliseconds: 400),
    this.tolerance = 0.04,
    this.maxMissed = 2,
  });

  /// How long the page must stay within [tolerance].
  final Duration holdTime;

  /// Maximum corner deviation from the average, relative to the image size.
  final double tolerance;

  /// Frames without a detection that do not interrupt the steady period.
  final int maxMissed;

  List<double>? _mean;
  int _count = 0;
  DateTime? _since;
  int _missed = 0;

  /// Feeds the corners of the current frame (`null` = no page detected) and
  /// returns the progress from 0 to 1; 1 means: steady long enough.
  double update(List<double>? quad, DateTime now) {
    if (quad == null) {
      if (++_missed > maxMissed) reset();
      return progress(now);
    }
    _missed = 0;
    final mean = _mean;
    if (mean == null || maxCornerDelta(quad, mean) > tolerance) {
      _mean = [...quad];
      _count = 1;
      _since = now;
    } else {
      _count++;
      for (var i = 0; i < 8; i++) {
        mean[i] += (quad[i] - mean[i]) / _count;
      }
    }
    return progress(now);
  }

  /// Progress of the current steady period from 0 to 1.
  double progress(DateTime now) {
    final since = _since;
    if (since == null) return 0;
    return (now.difference(since).inMicroseconds / holdTime.inMicroseconds).clamp(0.0, 1.0);
  }

  bool isSteady(DateTime now) => progress(now) >= 1;

  /// Starts over, e.g. after a capture.
  void reset() {
    _mean = null;
    _count = 0;
    _since = null;
    _missed = 0;
  }
}

/// Largest coordinate difference between two corner sets.
double maxCornerDelta(List<double> a, List<double> b) {
  var m = 0.0;
  for (var i = 0; i < 8; i++) {
    m = math.max(m, (a[i] - b[i]).abs());
  }
  return m;
}
