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

    // Enable app blocking when starting (for work sessions)
    _enableAppBlocking();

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
    
    // Enable app blocking for work sessions
    _enableAppBlocking();
    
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
    
    // Disable app blocking during breaks
    _disableAppBlocking();
    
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

    // Completely disable app blocking when session ends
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

  // New method to enable app blocking
  void _enableAppBlocking() {
    print('🔒 Enabling app blocking for ${_appsToBlock.length} apps');
    for (var appPackageName in _appsToBlock) {
      _appBlocker.forceBlockApp(appPackageName);
    }
  }

  // New method to disable app blocking (for breaks)
  void _disableAppBlocking() {
    print('🔓 Disabling app blocking for break time');
    for (var appPackageName in _appsToBlock) {
      _appBlocker.forceUnblockApp(appPackageName);
    }
  }

  void stop() {
    _timer?.cancel();
    _timer = null;
    isRunning.value = false;
    timeLeft.value = Duration.zero;
    isWorking.value = true;
    completedCycles.value = 0;

    // Completely disable app blocking when session stops
    for (var appPackageName in _appsToBlock) {
      _appBlocker.forceUnblockApp(appPackageName);
    }
  }

  void dispose() {
    stop();
  }
}