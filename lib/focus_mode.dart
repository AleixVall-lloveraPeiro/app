import 'dart:async';
import 'package:flutter/material.dart';
import 'app_blocker.dart';

class FocusMode {
  final ValueNotifier<Duration> timeLeft = ValueNotifier(Duration.zero);
  final ValueNotifier<bool> isRunning = ValueNotifier(false);
  final ValueNotifier<bool> isWorking = ValueNotifier(true);
  final ValueNotifier<int> completedCycles = ValueNotifier(0);

  final AppBlocker _appBlocker = AppBlocker();
  List<String> _appsToBlock = [];
  Timer? _timer;

  Duration workDuration = const Duration(minutes: 25);
  Duration restDuration = const Duration(minutes: 5);
  VoidCallback? onPomodoroCompleted;

  bool _isPomodoroMode = false;

  void start(Duration duration, {required List<String> appsToBlock, bool isPomodoro = false}) {
    if (isRunning.value) return;

    _appsToBlock = appsToBlock;
    _isPomodoroMode = isPomodoro;

    if (isPomodoro) {
      workDuration = duration;
    }

    for (var appPackageName in _appsToBlock) {
      _appBlocker.forceBlockApp(appPackageName);
    }

    isRunning.value = true;
    _timer?.cancel();

    if (isPomodoro) {
      _startPomodoro();
    } else {
      _startStandardTimer(duration);
    }
  }

  void _startPomodoro() {
    isWorking.value = true;
    completedCycles.value = 0;
    _runPomodoroCycle();
  }

  void _runPomodoroCycle() {
    if (completedCycles.value >= 4) {
      _completePomodoro();
      return;
    }

    isWorking.value = true;
    timeLeft.value = workDuration;
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (timeLeft.value.inSeconds > 0) {
        timeLeft.value = timeLeft.value - const Duration(seconds: 1);
      } else {
        timer.cancel();
        _startRest();
      }
    });
  }

  void _startRest() {
    isWorking.value = false;
    timeLeft.value = restDuration;
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (timeLeft.value.inSeconds > 0) {
        timeLeft.value = timeLeft.value - const Duration(seconds: 1);
      } else {
        timer.cancel();
        completedCycles.value++;
        _runPomodoroCycle();
      }
    });
  }

  void _completePomodoro() {
    _timer?.cancel();
    _timer = null;
    isRunning.value = false;

    for (var appPackageName in _appsToBlock) {
      _appBlocker.forceUnblockApp(appPackageName);
    }

    WidgetsBinding.instance.addPostFrameCallback((_) {
      onPomodoroCompleted?.call();
    });
  }

  void _startStandardTimer(Duration duration) {
    timeLeft.value = duration;
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (timeLeft.value.inSeconds > 0) {
        timeLeft.value = timeLeft.value - const Duration(seconds: 1);
      } else {
        timer.cancel();
        stop();
      }
    });
  }

  void stop() {
    _timer?.cancel();
    _timer = null;
    isRunning.value = false;
    timeLeft.value = Duration.zero;
    isWorking.value = true;
    completedCycles.value = 0;

    for (var appPackageName in _appsToBlock) {
      _appBlocker.forceUnblockApp(appPackageName);
    }
  }

  void dispose() {
    stop();
  }
}