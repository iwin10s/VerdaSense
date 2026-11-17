import 'dart:developer' as developer;

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';
import 'package:flutter/scheduler.dart';
import 'package:wound_repository/wound_repository.dart';

/// TEMPORARY timing log (release checklist → Performance, image signing).
/// Debug builds only; does nothing in profile or release. Removed in the
/// cleanup step after the performance work.
///
/// [start] begins a trace for a screen. Until the trace settles it collects:
/// - **data**: the first getWounds() update that finished signing;
/// - **first image / all shown**: from Flutter's debug-only
///   `debugOnPaintImage`, counting wound-sized images (shortest side over
///   44pt, so the 40pt avatar and the 36pt logo are skipped) painted per
///   frame; "all shown" is when that count last went up;
/// - **sign requests / files** by repository method, and getWounds()
///   streams opened.
/// A trace prints one `[perf]` line once nothing new has painted for 1.5 s
/// (or after 20 s), or when the next trace starts.
class PerfLog {
  PerfLog._();

  static bool get enabled => kDebugMode;

  /// Set by [install] (main() only), so widget tests never start traces.
  static bool _installed = false;

  static _Trace? _trace;
  static int _paintsThisFrame = 0;
  static bool _frameCallbackScheduled = false;

  /// Hooks the repository and image painting. Call once from main().
  static void install() {
    if (!enabled) return;
    _installed = true;
    SupabaseWoundsRepo.debugOnSign = (op, files) => _trace?.sign(op, files);
    SupabaseWoundsRepo.debugOnWoundsSubscribed = () => _trace?.streams++;
    SupabaseWoundsRepo.debugOnWoundsEmitted = (checks) => _trace?.data(checks);
    debugOnPaintImage = _onPaint;
  }

  /// Starts timing [screen] (ends the previous trace first).
  static void start(String screen) {
    if (!_installed) return;
    _trace?.finish('next screen opened');
    _trace = _Trace(screen);
  }

  static void _onPaint(ImageSizeInfo info) {
    final trace = _trace;
    if (trace == null) return;
    final ratio = PlatformDispatcher.instance.implicitView?.devicePixelRatio ?? 1;
    if (info.displaySize.shortestSide / ratio <= 44) return;
    _paintsThisFrame++;
    if (!_frameCallbackScheduled) {
      _frameCallbackScheduled = true;
      SchedulerBinding.instance.addPostFrameCallback((_) {
        _frameCallbackScheduled = false;
        _trace?.frame(_paintsThisFrame);
        _paintsThisFrame = 0;
      });
    }
  }

  static void _print(String line) {
    debugPrint(line);
    developer.log(line, name: 'perf');
  }
}

class _Trace {
  _Trace(this.screen) {
    _restartQuietTimer();
    Future<void>.delayed(const Duration(seconds: 20), () => finish('20 s limit'));
  }

  final String screen;
  final Stopwatch _clock = Stopwatch()..start();
  bool _done = false;
  int? _dataMs;
  int _dataChecks = 0;
  int? _firstImageMs;
  int? _allShownMs;
  int _maxImages = 0;
  int streams = 0;
  int _requests = 0;
  int _files = 0;
  final Map<String, int> _byOp = {};
  int _quietToken = 0;

  void _restartQuietTimer() {
    final token = ++_quietToken;
    Future<void>.delayed(const Duration(milliseconds: 1500), () {
      // Settled: something arrived (data or images) and nothing new for 1.5 s.
      if (token == _quietToken && (_dataMs != null || _firstImageMs != null)) finish('settled');
    });
  }

  void sign(String op, int files) {
    if (_done) return;
    _requests++;
    _files += files;
    _byOp[op] = (_byOp[op] ?? 0) + 1;
  }

  void data(int checks) {
    if (_done || _dataMs != null) return;
    _dataMs = _clock.elapsedMilliseconds;
    _dataChecks = checks;
    _restartQuietTimer();
  }

  void frame(int images) {
    if (_done || images == 0) return;
    if (_firstImageMs == null) {
      _firstImageMs = _clock.elapsedMilliseconds;
      _restartQuietTimer();
    }
    if (images > _maxImages) {
      _maxImages = images;
      _allShownMs = _clock.elapsedMilliseconds;
      _restartQuietTimer();
    }
  }

  void finish(String why) {
    if (_done) return;
    _done = true;
    String ms(int? v) => v == null ? '—' : '$v ms';
    final ops = _byOp.entries.map((e) => '${e.key} ${e.value}').join(', ');
    PerfLog._print('[perf] $screen: data ${ms(_dataMs)} ($_dataChecks checks) · first image ${ms(_firstImageMs)}'
        ' · all shown ${ms(_allShownMs)} ($_maxImages images) · $_requests sign requests ($_files files)'
        '${ops.isEmpty ? '' : ' [$ops]'} · $streams wound streams opened · ended: $why');
  }
}
