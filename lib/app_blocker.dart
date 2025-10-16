import 'dart:async';
import 'package:flutter_foreground_task/flutter_foreground_task.dart';
import 'package:usage_stats/usage_stats.dart';
import 'package:shared_preferences/shared_preferences.dart';

class AppBlocker {
  static final AppBlocker _instance = AppBlocker._internal();
  factory AppBlocker() => _instance;
  AppBlocker._internal();

  Set<String> _blockedAppSettings = {}; // Apps blocked via settings
  Set<String> _forceBlockedApps = {};   // Apps temporarily blocked by Focus Mode
  bool _isActive = false;               // Is the main blocker toggle on?
  Timer? _trackingTimer;

  // Comprehensive list of apps that cannot/should not be blocked
  static const _unblockablePackages = {
    // Android System & Core Services
    'com.android.settings',
    'com.android.phone',
    'com.android.dialer',
    'com.android.contacts',
    'com.android.messaging',
    'com.android.systemui',
    'com.android.launcher',
    'com.android.incallui',
    'com.android.providers.settings',
    'com.android.keyguard',
    'com.android.server.telecom',
    'com.android.cellbroadcastreceiver', // Emergency alerts
    'com.android.vending', // Google Play Store (needed for app management)
    
    // Google Core Services
    'com.google.android.dialer',
    'com.google.android.contacts',
    'com.google.android.apps.messaging',
    'com.google.android.apps.emergencyassist',
    'com.google.android.apps.safetyhub',
    'com.google.android.gms', // Google Play Services
    'com.google.android.gsf', // Google Services Framework
    'com.google.android.permissioncontroller', // Permission manager
    'com.google.android.apps.wellbeing', // Digital Wellbeing
    'com.google.android.apps.nexuslauncher',
    
    // OEM Specific System Apps (Samsung, Xiaomi, OnePlus, etc.)
    'com.sec.android.app.launcher',
    'com.sec.android.app.contacts',
    'com.sec.android.app.dialer',
    'com.sec.android.app.samsungapps',
    'com.samsung.android.messaging',
    'com.samsung.android.app.contacts',
    'com.samsung.android.incallui',
    'com.miui.home', // Xiaomi Launcher
    'com.miui.securitycenter',
    'com.miui.powerkeeper',
    'com.oneplus.launcher',
    'com.oneplus.filemanager',
    'com.huawei.systemmanager',
    'com.huawei.android.launcher',
    'com.coloros.safecenter', // Oppo Security
    'com.coloros.backuprestore', // Oppo Backup
    'com.oppo.launcher',
    'com.realme.launcher',
    
    // Critical Security & Emergency
    'com.android.emergency',
    'com.samsung.android.emergency',
    'com.huawei.emergency',
    'com.miui.securitycore',
    'com.coloros.emergency', // Oppo Emergency
    'com.oneplus.emergency', // OnePlus Emergency
    
    // Carrier Services
    'com.android.stk', // SIM Toolkit
    'com.android.stk2',
    'com.google.android.ims', // Carrier Services
    'com.android.carrierconfig',
    
    // This app itself and common package names
    'com.yourcompany.sumaia',
    'com.example.sumaia',
    'com.sumaia.app',
    'com.sumaia.focusmode',
    
    // Device Management & Setup
    'com.android.providers.media',
    'com.android.documentsui',
    'com.android.downloads.ui',
    'com.android.providers.downloads',
    'com.google.android.setupwizard',
    'com.android.setupwizard',
  };

  static const _unblockableKeywords = [
    // System functionality
    'settings',
    'dialer',
    'phone',
    'emergency',
    'contact',
    'launcher',
    'system ui',
    'incallui',
    'keyguard',
    'security',
    'carrier',
    'operator',
    'sim toolkit',
    'stk',
    
    // Critical services
    'messaging',
    'sms',
    'mms',
    'call',
    'camera', // Often needed for emergencies
    'gallery', // Might be needed for ID/emergencies
    'emergencia', // Spanish emergency
    'notfall', // German emergency
    'urgence', // French emergency
    
    // Device management
    'permission',
    'provider',
    'service',
    'framework',
    'google services',
    'play store',
    'setup',
    'backup',
    'restore',
    'download',
    'media',
    'document',
  ];

  Future<void> initialize() async {
    await _loadSettings();
    if (_isActive) {
      _startAppUsageTracking();
    }
  }

  Future<void> _loadSettings() async {
    final prefs = await SharedPreferences.getInstance();
    final savedApps = prefs.getStringList('blockedAppSettings') ?? [];
    
    // **FIXED: Filter out any unblockable apps that might have been saved previously**
    _blockedAppSettings = savedApps
        .where((packageName) => !_isUnblockableApp(packageName))
        .toSet();
    
    _isActive = prefs.getBool('appBlockerActive') ?? false;
    
    // Save filtered list back to preferences
    if (savedApps.length != _blockedAppSettings.length) {
      await _saveSettings();
    }
  }

  Future<void> _saveSettings() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList('blockedAppSettings', _blockedAppSettings.toList());
    await prefs.setBool('appBlockerActive', _isActive);
  }

  /// **FIXED: Enhanced unblockable app detection**
  bool _isUnblockableApp(String packageName) {
    // Convert to lowercase for case-insensitive comparison
    final packageLower = packageName.toLowerCase();

    // Check against package name blacklist (exact match or prefix)
    if (_unblockablePackages.any((package) {
      final pattern = package.replaceAll('.*', '');
      return packageLower == package.toLowerCase() || 
             packageLower.startsWith(pattern.toLowerCase());
    })) {
      return true;
    }

    // Check against keyword blacklist in package name
    if (_unblockableKeywords.any((keyword) => packageLower.contains(keyword.toLowerCase()))) {
      return true;
    }

    // Exclude this app itself and any variations
    if (packageLower.contains('sumaia')) {
      return true;
    }

    return false;
  }

  void _startAppUsageTracking() {
    // If the timer is already running, don't start another one.
    if (_trackingTimer?.isActive ?? false) return;

    _trackingTimer = Timer.periodic(const Duration(milliseconds: 500), (timer) async {
      // Stop the timer if no blocking is active.
      if (!_isActive && _forceBlockedApps.isEmpty) {
        _stopAppUsageTracking();
        return;
      }

      try {
        final usageStats = await UsageStats.queryUsageStats(
          DateTime.now().subtract(const Duration(seconds: 2)),
          DateTime.now(),
        );

        if (usageStats.isNotEmpty) {
          usageStats.sort((a, b) => b.lastTimeUsed!.compareTo(a.lastTimeUsed!));
          final currentApp = usageStats.first.packageName!;

          // Skip blocking if it's an unblockable app
          if (_isUnblockableApp(currentApp)) {
            return;
          }

          final isBlocked = _forceBlockedApps.contains(currentApp) || 
                            (_isActive && _blockedAppSettings.contains(currentApp));

          if (isBlocked) {
            // Bring the app back to the foreground overlay.
            FlutterForegroundTask.launchApp('/inspirationalBlockingOverlay');
          }
        }
      } catch (e) {
        // Handle potential errors from the usage stats plugin.
        print('App usage tracking error: $e');
      }
    });
  }

  void _stopAppUsageTracking() {
    _trackingTimer?.cancel();
    _trackingTimer = null;
  }

  // --- Public API ---

  bool get isActive => _isActive;
  List<String> get blockedApps => _blockedAppSettings.toList();

  /// **FIXED: Enhanced check if an app can be blocked**
  bool canBlockApp(String packageName) {
    return !_isUnblockableApp(packageName);
  }

  /// **NEW: Filter list of apps to only return blockable ones**
  List<String> filterBlockableApps(List<String> allApps) {
    return allApps.where((app) => canBlockApp(app)).toList();
  }

  /// **NEW: Check if app name contains unblockable keywords**
  bool isAppNameUnblockable(String appName) {
    final nameLower = appName.toLowerCase();
    return _unblockableKeywords.any((keyword) => nameLower.contains(keyword.toLowerCase()));
  }

  /// Get list of unblockable apps for UI display
  List<String> getUnblockableApps() {
    return _unblockablePackages.toList();
  }

  /// **NEW: Get unblockable app patterns for debugging**
  Map<String, dynamic> getUnblockablePatterns() {
    return {
      'packages': _unblockablePackages.toList(),
      'keywords': _unblockableKeywords,
    };
  }

  Future<void> toggleBlocker(bool active) async {
    _isActive = active;
    await _saveSettings();
    if (_isActive) {
      _startAppUsageTracking();
    } else {
      // Only stop tracking if no force-blocked apps are active
      if (_forceBlockedApps.isEmpty) {
        _stopAppUsageTracking();
      }
    }
  }

  /// **FIXED: Enhanced add with validation**
  Future<void> addBlockedApp(String packageName) async {
    // Only add if the app is blockable
    if (canBlockApp(packageName)) {
      _blockedAppSettings.add(packageName);
      await _saveSettings();
      
      // Ensure tracking is running if blocker is active
      if (_isActive) {
        _startAppUsageTracking();
      }
    } else {
      print('⚠️ Attempted to block unblockable app: $packageName');
    }
  }

  Future<void> removeBlockedApp(String packageName) async {
    _blockedAppSettings.remove(packageName);
    await _saveSettings();
  }

  /// **FIXED: Enhanced force block with validation**
  void forceBlockApp(String packageName) {
    // Only block if the app is blockable
    if (canBlockApp(packageName)) {
      _forceBlockedApps.add(packageName);
      _startAppUsageTracking(); // Ensure the tracker is running.
    } else {
      print('⚠️ Attempted to force-block unblockable app: $packageName');
    }
  }

  /// Called by FocusMode to stop temporarily blocking an app.
  void forceUnblockApp(String packageName) {
    _forceBlockedApps.remove(packageName);
    
    // Stop tracking if no blocking is active at all
    if (_forceBlockedApps.isEmpty && !_isActive) {
      _stopAppUsageTracking();
    }
  }

  /// Clear all force-blocked apps (useful when focus mode ends)
  void clearForceBlockedApps() {
    _forceBlockedApps.clear();
    
    // Stop tracking if no blocking is active
    if (!_isActive) {
      _stopAppUsageTracking();
    }
  }

  /// **FIXED: Enhanced validation and cleanup**
  Future<void> validateBlockedApps() async {
    final invalidApps = _blockedAppSettings.where((app) => !canBlockApp(app)).toSet();
    if (invalidApps.isNotEmpty) {
      print('🔄 Removing invalid blocked apps: $invalidApps');
      _blockedAppSettings.removeAll(invalidApps);
      await _saveSettings();
    }
    
    // Also clean force-blocked apps
    final invalidForceApps = _forceBlockedApps.where((app) => !canBlockApp(app)).toSet();
    if (invalidForceApps.isNotEmpty) {
      print('🔄 Removing invalid force-blocked apps: $invalidForceApps');
      _forceBlockedApps.removeAll(invalidForceApps);
    }
  }

  /// **NEW: Debug method to check why an app is unblockable**
  String? debugWhyUnblockable(String packageName, String? appName) {
    final packageLower = packageName.toLowerCase();
    final nameLower = appName?.toLowerCase() ?? '';
    
    // Check package name patterns
    for (final package in _unblockablePackages) {
      final pattern = package.replaceAll('.*', '').toLowerCase();
      if (packageLower == package.toLowerCase() || packageLower.startsWith(pattern)) {
        return 'Package matches unblockable pattern: $package';
      }
    }
    
    // Check package name keywords
    for (final keyword in _unblockableKeywords) {
      if (packageLower.contains(keyword.toLowerCase())) {
        return 'Package contains unblockable keyword: $keyword';
      }
    }
    
    // Check app name keywords
    if (appName != null) {
      for (final keyword in _unblockableKeywords) {
        if (nameLower.contains(keyword.toLowerCase())) {
          return 'App name contains unblockable keyword: $keyword';
        }
      }
    }
    
    // Check if it's this app itself
    if (packageLower.contains('sumaia')) {
      return 'Package belongs to this app';
    }
    
    return null; // App is blockable
  }

  void dispose() {
    _stopAppUsageTracking();
  }
}