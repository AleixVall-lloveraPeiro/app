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

    // **UPDATED: Use backend validation before enabling blocking**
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
    
    // **UPDATED: Enable app blocking for work sessions with validation**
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

  // **UPDATED: Enhanced app blocking with backend validation**
  void _enableAppBlocking() {
    // **NEW: Filter apps using backend validation before blocking**
    final blockableApps = _appsToBlock.where((appPackageName) => 
        _appBlocker.canBlockApp(appPackageName)
    ).toList();
    
    print('🔒 Enabling app blocking for ${blockableApps.length} blockable apps (${_appsToBlock.length - blockableApps.length} were protected)');
    
    for (var appPackageName in blockableApps) {
      _appBlocker.forceBlockApp(appPackageName);
    }
  }

  // **UPDATED: Enhanced app unblocking**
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

  // **NEW: Get list of actually blocked apps (for debugging/UI)**
  List<String> getActuallyBlockedApps() {
    return _appsToBlock.where((app) => _appBlocker.canBlockApp(app)).toList();
  }

  // **NEW: Get list of protected apps that couldn't be blocked**
  List<String> getProtectedApps() {
    return _appsToBlock.where((app) => !_appBlocker.canBlockApp(app)).toList();
  }

  void dispose() {
    stop();
  }
}