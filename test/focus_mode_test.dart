111import 'package:flutter_test/flutter_test.dart';
import 'package:fake_async/fake_async.dart';
import 'package:app/focus_mode.dart'; // Corrected import
import 'package:flutter/material.dart';

void main() {
  // Binding is necessary for ValueNotifier to work in tests
  WidgetsFlutterBinding.ensureInitialized();

  group('FocusMode', () {
    late FocusMode focusMode;

    setUp(() {
      focusMode = FocusMode();
    });

    test('Pomodoro session should run through work and rest cycles correctly', () {
      fakeAsync((async) {
        // Configure short durations for testing
        focusMode.workDuration = const Duration(minutes: 25);
        focusMode.restDuration = const Duration(minutes: 5);

        int pomodoroCompletedCount = 0;
        focusMode.onPomodoroCompleted = () {
          pomodoroCompletedCount++;
        };

        // Start a Pomodoro session
        focusMode.start(
          const Duration(), // This duration is ignored in pomodoro mode
          appsToBlock: [],
          isPomodoro: true,
        );

        // Initial state check
        expect(focusMode.isRunning.value, isTrue);
        expect(focusMode.isWorking.value, isTrue);
        expect(focusMode.completedCycles.value, 0);
        expect(focusMode.timeLeft.value, focusMode.workDuration);

        // --- Cycle 1: Work ---
        async.elapse(const Duration(minutes: 25));
        expect(focusMode.isWorking.value, isFalse, reason: "Should be in rest period after work");
        expect(focusMode.timeLeft.value, focusMode.restDuration);
        expect(focusMode.completedCycles.value, 0);

        // --- Cycle 1: Rest ---
        async.elapse(const Duration(minutes: 5));
        expect(focusMode.isWorking.value, isTrue, reason: "Should be in work period after rest");
        expect(focusMode.timeLeft.value, focusMode.workDuration);
        expect(focusMode.completedCycles.value, 1);

        // --- Cycle 2, 3, 4 ---
        // Cycle 2
        async.elapse(const Duration(minutes: 25)); // Work
        async.elapse(const Duration(minutes: 5));  // Rest
        expect(focusMode.completedCycles.value, 2);

        // Cycle 3
        async.elapse(const Duration(minutes: 25)); // Work
        async.elapse(const Duration(minutes: 5));  // Rest
        expect(focusMode.completedCycles.value, 3);

        // Cycle 4
        async.elapse(const Duration(minutes: 25)); // Work
        async.elapse(const Duration(minutes: 5));  // Rest
        
        // After 4 full cycles, the session should stop
        expect(focusMode.completedCycles.value, 4);
        expect(pomodoroCompletedCount, 1, reason: "onPomodoroCompleted callback should be called once");
        expect(focusMode.isRunning.value, isFalse, reason: "Session should be stopped after 4 cycles");
        expect(focusMode.timeLeft.value, Duration.zero);
      });
    });

    test('stop() should terminate the session immediately', () {
      fakeAsync((async) {
        focusMode.workDuration = const Duration(minutes: 25);
        focusMode.start(const Duration(), appsToBlock: [], isPomodoro: true);

        expect(focusMode.isRunning.value, isTrue);

        // Elapse some time, but not the full duration
        async.elapse(const Duration(minutes: 10));
        expect(focusMode.isRunning.value, isTrue);

        // Stop the session
        focusMode.stop();

        // Check that everything is reset
        expect(focusMode.isRunning.value, isFalse);
        expect(focusMode.timeLeft.value, Duration.zero);
        expect(focusMode.completedCycles.value, 0);
        expect(focusMode.isWorking.value, isTrue); // Should reset to default
      });
    });
  });
}