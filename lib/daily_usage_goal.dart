import 'dart:async';
import 'dart:math';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:screen_state/screen_state.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:app/utils/constants.dart';

/// Manages all logic related to daily usage goals, streaks, and data fetching.
class DailyUsageGoalManager {
  static final DailyUsageGoalManager _instance = DailyUsageGoalManager._internal();
  factory DailyUsageGoalManager() => _instance;
  DailyUsageGoalManager._internal();

  // --- Private State ---
  static const MethodChannel _platform = MethodChannel('aleix/usage');
  final FlutterLocalNotificationsPlugin _notificationsPlugin = FlutterLocalNotificationsPlugin();
  final Screen _screen = Screen();
  StreamSubscription<ScreenStateEvent>? _screenSubscription;
  Timer? _usageTimer;

  Duration _dailyLimit = const Duration(hours: 2);
  Duration _currentUsage = Duration.zero;
  DateTime _lastSystemUpdate = DateTime.now();

  bool _halfwayNotified = false;
  bool _fifteenLeftNotified = false;
  bool _fiveLeftNotified = false;
  bool _limitReachedNotified = false;

  final StreamController<Duration> _usageStreamController = StreamController.broadcast();
  bool _isInitialized = false;

  // --- Public Accessors ---
  Stream<Duration> get usageStream => _usageStreamController.stream;
  Duration get currentUsage => _currentUsage;
  Duration get dailyLimit => _dailyLimit;
  DateTime get lastSystemUpdate => _lastSystemUpdate;

  /// The single entry point to initialize the manager.
  Future<void> initialize() async {
    if (_isInitialized) return;

    await _initializeNotifications();
    await _loadDailyLimit();

    // Check if the day has changed and perform reset/streak logic
    await _checkAndResetDailyUsageIfNeeded();

    // Fetch current usage
    await _updateCurrentUsage();

    // Start background listeners
    _listenToScreenEvents();
    _startUsageTimer();

    _isInitialized = true;
  }

  /// Checks if the last reset was on a different day. If so, triggers the reset and streak calculation.
  Future<void> _checkAndResetDailyUsageIfNeeded() async {
    final prefs = await SharedPreferences.getInstance();
    final now = DateTime.now();
    final lastResetStr = prefs.getString(SharedPreferencesKeys.lastResetDate);

    DateTime? lastResetDate;
    if (lastResetStr != null) {
      lastResetDate = DateTime.tryParse(lastResetStr);
    }

    if (lastResetDate == null || !isSameCalendarDay(now, lastResetDate)) {
      await _performDailyResetAndUpdateStreak(prefs, now, lastResetDate);
    }
  }

  /// Calculates the streak based on the previous day's usage and resets the current day's state.
  Future<void> _performDailyResetAndUpdateStreak(SharedPreferences prefs, DateTime now, DateTime? lastResetDate) async {
    // **CRITICAL FIX: Calculate streak based on PREVIOUS day's usage**
    if (lastResetDate != null) {
      final dailyLimit = Duration(seconds: prefs.getInt(SharedPreferencesKeys.dailyLimit) ?? 7200);

      // **FIX: Calculate the previous day's date range correctly**
      final startOfPreviousDay = DateTime(lastResetDate.year, lastResetDate.month, lastResetDate.day);
      final endOfPreviousDay = startOfPreviousDay.add(const Duration(days: 1)).subtract(const Duration(microseconds: 1));

      // **FIX: Fetch usage for the PREVIOUS day, not current day**
      final Map<dynamic, dynamic> stats = await _platform.invokeMethod('getUsageStats', {
        'start': startOfPreviousDay.millisecondsSinceEpoch,
        'end': endOfPreviousDay.millisecondsSinceEpoch,
      });
      final previousDayUsage = Duration(milliseconds: stats['total'] ?? 0);

      // **FIX: Debug logging to see what's happening**
      debugPrint('🔄 Day Reset - Previous Day Usage: ${_formatDurationForDebug(previousDayUsage)} / ${_formatDurationForDebug(dailyLimit)}');

      // **FIX: Calculate streak based on previous day's usage**
      final previousDayWasSuccessful = previousDayUsage > Duration.zero && previousDayUsage <= dailyLimit;
      
      if (previousDayWasSuccessful) {
        int currentStreak = (prefs.getInt(SharedPreferencesKeys.currentStreak) ?? 0) + 1;
        await prefs.setInt(SharedPreferencesKeys.currentStreak, currentStreak);
        int maxStreak = prefs.getInt(SharedPreferencesKeys.maxStreak) ?? 0;
        if (currentStreak > maxStreak) {
          await prefs.setInt(SharedPreferencesKeys.maxStreak, currentStreak);
        }
        debugPrint('📈 Streak increased to: $currentStreak days');
      } else {
        await prefs.setInt(SharedPreferencesKeys.currentStreak, 0);
        debugPrint('📉 Streak reset to 0 - Previous day usage was over limit or zero');
      }
    } else {
      // First time setup - no previous day to check
      debugPrint('🎯 First time setup - no previous day data');
    }

    // Reset usage for the new day.
    _currentUsage = Duration.zero;
    _resetNotificationFlags();
    await prefs.setString(SharedPreferencesKeys.lastResetDate, now.toIso8601String());
    await _saveCachedUsage();
    _usageStreamController.add(_currentUsage);
  }

  String _formatDurationForDebug(Duration d) {
    final h = d.inHours;
    final m = d.inMinutes.remainder(60);
    return '${h}h ${m}m';
  }

  /// Fetches the latest usage for the current day (from midnight to now).
  Future<void> _updateCurrentUsage() async {
    try {
      final now = DateTime.now();
      final startOfDay = DateTime(now.year, now.month, now.day);

      final Map<dynamic, dynamic> stats = await _platform.invokeMethod('getUsageStats', {
        'start': startOfDay.millisecondsSinceEpoch,
        'end': now.millisecondsSinceEpoch,
      });
      final newUsage = Duration(milliseconds: stats['total'] ?? 0);

      if (_currentUsage != newUsage) {
        _currentUsage = newUsage;
        _lastSystemUpdate = now;
        await _saveCachedUsage();
        _usageStreamController.add(_currentUsage);
        _handleNotifications();
      }
      
      // Check for day change on every usage update
      await _checkForDayChange();
      
    } catch (e) {
      debugPrint('Error updating usage: $e');
    }
  }

  /// Checks if the day has changed and triggers reset if needed
  Future<void> _checkForDayChange() async {
    final prefs = await SharedPreferences.getInstance();
    final now = DateTime.now();
    final lastResetStr = prefs.getString(SharedPreferencesKeys.lastResetDate);

    DateTime? lastResetDate;
    if (lastResetStr != null) {
      lastResetDate = DateTime.tryParse(lastResetStr);
    }

    if (lastResetDate == null || !isSameCalendarDay(now, lastResetDate)) {
      await _performDailyResetAndUpdateStreak(prefs, now, lastResetDate);
    }
  }

  // --- Helper & Background Methods ---

  Future<void> _saveCachedUsage() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(SharedPreferencesKeys.cachedUsage, _currentUsage.inSeconds);
  }

  void _listenToScreenEvents() {
    _screenSubscription = _screen.screenStateStream?.listen((event) {
      if (event == ScreenStateEvent.SCREEN_ON) {
        _startUsageTimer();
      } else if (event == ScreenStateEvent.SCREEN_OFF) {
        _stopUsageTimer();
      }
    });
  }

  void _startUsageTimer() {
    _usageTimer?.cancel();
    // Update every second for real-time feel
    _usageTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      _updateCurrentUsage();
    });
  }

  void _stopUsageTimer() {
    _usageTimer?.cancel();
  }

  Future<void> _loadDailyLimit() async {
    final prefs = await SharedPreferences.getInstance();
    final seconds = prefs.getInt(SharedPreferencesKeys.dailyLimit);
    _dailyLimit = Duration(seconds: seconds ?? 7200);
  }

  Future<void> updateDailyLimit(Duration newLimit) async {
    _dailyLimit = newLimit;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(SharedPreferencesKeys.dailyLimit, newLimit.inSeconds);
    _resetNotificationFlags();
    _usageStreamController.add(_currentUsage);
  }

  Future<int> getCurrentStreak() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getInt(SharedPreferencesKeys.currentStreak) ?? 0;
  }

  Future<int> getMaxStreak() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getInt(SharedPreferencesKeys.maxStreak) ?? 0;
  }

  bool isSameCalendarDay(DateTime a, DateTime b) {
    return a.year == b.year && a.month == b.month && a.day == b.day;
  }

  void _resetNotificationFlags() {
    _halfwayNotified = false;
    _fifteenLeftNotified = false;
    _fiveLeftNotified = false;
    _limitReachedNotified = false;
  }

  void _handleNotifications() {
    final timeLeft = _dailyLimit - _currentUsage;
    
    if (!_halfwayNotified && _currentUsage >= _dailyLimit ~/ 2) {
      _halfwayNotified = true;
      _sendNotification(1, 'Halfway There!', 'You\'ve used half of your daily screen time limit.');
    }
    
    if (!_fifteenLeftNotified && timeLeft <= const Duration(minutes: 15) && timeLeft > const Duration(minutes: 5)) {
      _fifteenLeftNotified = true;
      _sendNotification(2, '15 Minutes Left', 'You have 15 minutes remaining in your daily screen time.');
    }
    
    if (!_fiveLeftNotified && timeLeft <= const Duration(minutes: 5) && timeLeft > Duration.zero) {
      _fiveLeftNotified = true;
      _sendNotification(3, '5 Minutes Left', 'You have 5 minutes remaining in your daily screen time.');
    }
    
    if (!_limitReachedNotified && _currentUsage >= _dailyLimit) {
      _limitReachedNotified = true;
      _sendNotification(4, 'Limit Reached', 'You\'ve reached your daily screen time limit.');
    }
  }

  Future<void> _initializeNotifications() async {
    const AndroidInitializationSettings androidSettings = AndroidInitializationSettings('@mipmap/ic_launcher');
    const DarwinInitializationSettings iosSettings = DarwinInitializationSettings();
    const InitializationSettings settings = InitializationSettings(android: androidSettings, iOS: iosSettings);
    
    await _notificationsPlugin.initialize(settings);
  }

  Future<void> _sendNotification(int id, String title, String body) async {
    const AndroidNotificationDetails androidDetails = AndroidNotificationDetails(
      'daily_usage_channel',
      'Daily Usage Notifications',
      channelDescription: 'Notifications for daily screen time usage',
      importance: Importance.high,
      priority: Priority.high,
    );
    
    const DarwinNotificationDetails iosDetails = DarwinNotificationDetails();
    const NotificationDetails details = NotificationDetails(android: androidDetails, iOS: iosDetails);
    
    await _notificationsPlugin.show(id, title, body, details);
  }

  void dispose() {
    _usageTimer?.cancel();
    _screenSubscription?.cancel();
    _usageStreamController.close();
  }
}

// --- UI WIDGET ---

class DailyUsageGoalScreen extends StatefulWidget {
  const DailyUsageGoalScreen({super.key});

  @override
  State<DailyUsageGoalScreen> createState() => _DailyUsageGoalScreenState();
}

class _DailyUsageGoalScreenState extends State<DailyUsageGoalScreen> {
  final DailyUsageGoalManager _manager = DailyUsageGoalManager();
  Duration _currentUsage = Duration.zero;
  Duration _dailyLimit = const Duration(hours: 2);
  int _currentStreak = 0;
  int _maxStreak = 0;
  StreamSubscription<Duration>? _usageSubscription;
  bool _isLoading = true;
  
  // Real-time counting variables
  Timer? _uiTimer;
  Duration _displayUsage = Duration.zero;
  DateTime _lastSystemUpdate = DateTime.now();

  @override
  void initState() {
    super.initState();
    _initializeAndLoadData();
    _startRealTimeCounter();
  }

  @override
  void dispose() {
    _usageSubscription?.cancel();
    _uiTimer?.cancel();
    super.dispose();
  }

  /// Start a timer that makes the display count up in real-time
  void _startRealTimeCounter() {
    _uiTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) {
        setState(() {
          // Add one second to the display usage for real-time counting
          _displayUsage = _displayUsage + const Duration(seconds: 1);
        });
      }
    });
  }

  /// Initialize the manager and load all data for the UI
  Future<void> _initializeAndLoadData() async {
    setState(() { _isLoading = true; });

    try {
      await _manager.initialize();
      await _refreshAllData();

      // Listen for real-time usage updates from the manager
      _usageSubscription = _manager.usageStream.listen((usage) {
        if (mounted) {
          setState(() { 
            _currentUsage = usage;
            _displayUsage = usage; // Reset display to actual system usage
            _lastSystemUpdate = DateTime.now();
            // **FIX: Also refresh streaks when usage updates to catch day changes**
            _refreshStreaks();
          });
        }
      });

    } catch (e) {
      if (mounted) {
        setState(() { _isLoading = false; });
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Failed to load usage data.'))
        );
      }
    }
  }

  /// **NEW METHOD: Refresh only streak data**
  Future<void> _refreshStreaks() async {
    final currentStreak = await _manager.getCurrentStreak();
    final maxStreak = await _manager.getMaxStreak();
    
    if (mounted) {
      setState(() {
        _currentStreak = currentStreak;
        _maxStreak = maxStreak;
      });
    }
  }

  void _showInfoDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Row(
          children: [
            Icon(Icons.trending_up, color: Colors.blueAccent),
            SizedBox(width: 12),
            Text(
              'How does it work?',
              style: GoogleFonts.playfairDisplay(
                fontWeight: FontWeight.bold,
                fontSize: 20,
              ),
            ),
          ],
        ),
        content: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Track and manage your screen time with streaks:',
                style: TextStyle(fontSize: 14, color: Colors.grey.shade700),
              ),
              SizedBox(height: 20),
              
              _buildInfoItem(
                number: '1',
                title: 'Real-Time Tracking',
                description: 'Your screen time is tracked in real-time, updating every second. The progress circle shows exactly how much time you\'ve used versus your daily limit.',
              ),
              
              _buildInfoItem(
                number: '2',
                title: 'Streak System',
                description: 'Build streaks by staying under your daily limit. Your current streak shows consecutive successful days, while max streak tracks your personal best.',
              ),
              
              _buildInfoItem(
                number: '3',
                title: 'Smart Notifications',
                description: 'Get notified when you\'re halfway through your limit, have 15 minutes left, 5 minutes left, and when you reach your daily limit.',
              ),
              
              _buildInfoItem(
                number: '4',
                title: 'Daily Reset',
                description: 'Your usage automatically resets at midnight each day. Streaks are calculated based on the previous day\'s usage compared to your limit.',
              ),
              
              SizedBox(height: 16),
              Container(
                padding: EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.blue.shade50,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(Icons.lightbulb_outline, size: 16, color: Colors.blue.shade700),
                        SizedBox(width: 8),
                        Text(
                          'Usage Tips:',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            color: Colors.blue.shade800,
                          ),
                        ),
                      ],
                    ),
                    SizedBox(height: 8),
                    Text(
                      '• Set realistic limits based on your daily routine\n• Use streaks as motivation to build better habits\n• Combine with Focus Mode for productive sessions\n• Check progress regularly to stay aware of your usage\n• Adjust your limit as your needs change over time',
                      style: TextStyle(fontSize: 12, color: Colors.blue.shade700),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(
              'GOT IT',
              style: TextStyle(fontWeight: FontWeight.bold, color: Colors.blueAccent),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInfoItem({required String number, required String title, required String description}) {
    return Container(
      margin: EdgeInsets.only(bottom: 16),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 24,
            height: 24,
            decoration: BoxDecoration(
              color: Colors.blueAccent,
              shape: BoxShape.circle,
            ),
            child: Center(
              child: Text(
                number,
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ),
          SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 14,
                    color: Colors.black87,
                  ),
                ),
                SizedBox(height: 4),
                Text(
                  description,
                  style: TextStyle(
                    fontSize: 12,
                    color: Colors.grey.shade600,
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// Refresh all data including streaks
  Future<void> _refreshAllData() async {
    final currentStreak = await _manager.getCurrentStreak();
    final maxStreak = await _manager.getMaxStreak();
    
    if (mounted) {
      setState(() {
        _currentUsage = _manager.currentUsage;
        _displayUsage = _manager.currentUsage;
        _dailyLimit = _manager.dailyLimit;
        _currentStreak = currentStreak;
        _maxStreak = maxStreak;
        _lastSystemUpdate = _manager.lastSystemUpdate;
        _isLoading = false;
      });
    }
  }

  void _openTimePicker() {
    Duration tempDuration = _dailyLimit;

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) {
        return SizedBox(
          height: 280,
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    TextButton(
                      onPressed: () => Navigator.pop(context),
                      child: const Text('Cancel', style: TextStyle(color: Colors.grey)),
                    ),
                    TextButton(
                      onPressed: () {
                        _manager.updateDailyLimit(tempDuration);
                        setState(() {
                          _dailyLimit = tempDuration;
                        });
                        Navigator.pop(context);
                      },
                      child: const Text('Save', style: TextStyle(fontWeight: FontWeight.bold)),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: CupertinoTimerPicker(
                  initialTimerDuration: _dailyLimit,
                  mode: CupertinoTimerPickerMode.hm,
                  onTimerDurationChanged: (Duration newDuration) {
                    tempDuration = newDuration;
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  String _formatDuration(Duration d) {
    final h = d.inHours;
    final m = d.inMinutes.remainder(60);
    final s = d.inSeconds.remainder(60);
    
    // Show seconds in real-time for a live feel
    return '${h}h ${m}m ${s}s';
  }

  String _formatDurationShort(Duration d) {
    final h = d.inHours;
    final m = d.inMinutes.remainder(60);
    if (h > 0) {
      return '${h}H ${m}min';
    }
    return '${m}min';
  }

  @override
  Widget build(BuildContext context) {
    final double percent = _dailyLimit.inSeconds > 0 ? min(_displayUsage.inSeconds / _dailyLimit.inSeconds, 1.0) : 0.0;
    final Duration timeLeft = _dailyLimit - _displayUsage;
    final bool isOverLimit = _displayUsage > _dailyLimit;

    return Scaffold(
      backgroundColor: const Color(0xFFFDFDFD),
      appBar: AppBar(
        title: Text(
          'Daily Usage Goal', 
          style: GoogleFonts.playfairDisplay(
            fontSize: 22, 
            fontWeight: FontWeight.w700, 
            color: Colors.black87
          )
        ),
        backgroundColor: Colors.white,
        elevation: 0.5,
        centerTitle: true,
        actions: [
          IconButton(
            icon: Icon(Icons.info_outline, color: Colors.blueAccent),
            onPressed: _showInfoDialog,
            tooltip: 'How Daily Usage Goals work',
          ),
        ],
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24.0, vertical: 16),
          child: _isLoading
              ? const Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    CircularProgressIndicator(),
                    SizedBox(height: 16),
                    Text('Loading usage data...'),
                  ],
                )
              : SingleChildScrollView(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.start,
                    children: [
                      const SizedBox(height: 20),

                      // Streak cards
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceAround,
                        children: [
                          _buildStreakCard('Current Streak', _currentStreak),
                          _buildStreakCard('Max Streak', _maxStreak),
                        ],
                      ),
                      const SizedBox(height: 30),
                      
                      // Progress circle - Updates every second in real-time
                      Container(
                        height: 240,
                        child: Stack(
                          alignment: Alignment.center,
                          children: [
                            SizedBox(
                              width: 200,
                              height: 200,
                              child: CircularProgressIndicator(
                                value: percent,
                                strokeWidth: 14,
                                backgroundColor: Colors.blue.shade100,
                                valueColor: AlwaysStoppedAnimation<Color>(
                                  isOverLimit ? Colors.redAccent : Colors.blueAccent
                                ),
                                strokeCap: StrokeCap.round,
                              ),
                            ),
                            Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                // This updates EVERY SECOND showing real-time counting
                                Text(
                                  _formatDuration(_displayUsage), 
                                  style: GoogleFonts.playfairDisplay(
                                    fontSize: 20,
                                    fontWeight: FontWeight.bold, 
                                    color: isOverLimit ? Colors.redAccent : Colors.blueAccent
                                  ),
                                  textAlign: TextAlign.center,
                                ),
                                Text(
                                  'of ${_formatDurationShort(_dailyLimit)}', 
                                  style: GoogleFonts.playfairDisplay(
                                    fontSize: 12,
                                    color: Colors.black54
                                  ),
                                  textAlign: TextAlign.center,
                                ),
                                const SizedBox(height: 8),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                                  decoration: BoxDecoration(
                                    color: isOverLimit ? Colors.red.shade50 : Colors.green.shade50,
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Text(
                                    isOverLimit 
                                        ? 'Over by ${_formatDurationShort(_displayUsage - _dailyLimit)}'
                                        : '${_formatDurationShort(timeLeft)} left',
                                    style: TextStyle(
                                      fontSize: 11,
                                      color: isOverLimit ? Colors.red : Colors.green,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      
                      // Set Daily Limit Button
                      const SizedBox(height: 30),
                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton(
                          onPressed: _openTimePicker,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.blueAccent, 
                            padding: const EdgeInsets.symmetric(horizontal: 40, vertical: 16), 
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16))
                          ),
                          child: Text(
                            'Set Daily Limit', 
                            style: GoogleFonts.playfairDisplay(
                              fontSize: 18, 
                              fontWeight: FontWeight.w600, 
                              color: Colors.white
                            )
                          ),
                        ),
                      ),
                      
                      const SizedBox(height: 20),
                    ],
                  ),
                ),
        ),
      ),
    );
  }

  Widget _buildStreakCard(String title, int value) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.1),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        children: [
          Text(
            title,
            style: GoogleFonts.playfairDisplay(
              fontSize: 14,
              color: Colors.black54,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            '$value days',
            style: GoogleFonts.playfairDisplay(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: Colors.blueAccent,
            ),
          ),
        ],
      ),
    );
  }
}