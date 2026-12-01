import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

/// Decides from vertical scrolling whether the bottom navigation bar should be compact.
///
/// Scrolling down by more than [threshold] logical pixels in one run makes it compact; scrolling up by more than
/// [threshold] expands it again. The state is kept when scrolling stops. Tiny movements and direction changes reset the
/// run, so the bar never flickers. Near the top of a page, and while a bounce is overscrolling, it stays expanded /
/// unchanged. Pages too short to scroll meaningfully never go compact. Only the page's own vertical scroll view (depth
/// 0) counts: nested horizontal lists and other nested scrollables are ignored.
class NavCompactController extends ChangeNotifier {
  NavCompactController({this.threshold = 24, this.topZone = 8, this.minScrollable = 120});

  final double threshold;
  final double topZone;
  final double minScrollable;

  bool _compact = false;
  double _run = 0;

  bool get compact => _compact;

  /// Back to the full-size bar (for example when another tab is selected).
  void reset() {
    _run = 0;
    _set(false);
  }

  /// Use as `NotificationListener<ScrollNotification>.onNotification`. Never consumes the notification.
  bool onScroll(ScrollNotification n) {
    if (n.depth != 0 || n.metrics.axis != Axis.vertical) return false;
    if (n is ScrollUpdateNotification) {
      consume(n.metrics, n.scrollDelta ?? 0);
    } else if (n is ScrollEndNotification) {
      _run = 0; // the next gesture starts a fresh run; the current state stays as it is
    }
    return false;
  }

  @visibleForTesting
  void consume(ScrollMetrics m, double delta) {
    // bounce / overscroll at either end: ignore, it is not a real direction change
    if (m.pixels < m.minScrollExtent || m.pixels > m.maxScrollExtent) return;
    if (m.maxScrollExtent - m.minScrollExtent < minScrollable) {
      _run = 0;
      _set(false);
      return;
    }
    if (m.pixels <= m.minScrollExtent + topZone) {
      _run = 0;
      _set(false);
      return;
    }
    if (delta == 0) return;
    if (_run != 0 && _run.sign != delta.sign) _run = 0;
    _run = (_run + delta).clamp(-threshold * 2, threshold * 2).toDouble();
    if (_run >= threshold) {
      _set(true);
    } else if (_run <= -threshold) {
      _set(false);
    }
  }

  void _set(bool v) {
    if (_compact == v) return;
    _compact = v;
    notifyListeners();
  }
}
