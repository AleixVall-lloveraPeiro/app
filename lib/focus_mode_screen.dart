import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'focus_mode.dart';
import 'package:device_apps/device_apps.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'app_blocker.dart';

class FocusModeScreen extends StatefulWidget {
  final FocusMode focusMode;

  const FocusModeScreen({super.key, required this.focusMode});

  @override
  State<FocusModeScreen> createState() => _FocusModeScreenState();
}

class _FocusModeScreenState extends State<FocusModeScreen> {
  List<Application> _installedApps = [];
  List<Application> _filteredApps = [];
  List<String> _selectedAppsToBlock = [];
  final ValueNotifier<bool> _isLoadingAppsNotifier = ValueNotifier(true);
  final TextEditingController _searchController = TextEditingController();
  final AppBlocker _appBlocker = AppBlocker();

  // **NEW: Add specific package names to exclude Sumaia app**
  static const _excludedPackages = {
    'com.yourcompany.sumaia', // Replace with your actual package name
    'com.sumaia.app',
    'com.sumaia.focusmode',
    'com.example.sumaia',
  };

  @override
  void initState() {
    super.initState();
    _loadInstalledApps();
    
    // Add listener to handle Pomodoro completion
    widget.focusMode.onPomodoroCompleted = _onPomodoroCompleted;
  }

  void _onPomodoroCompleted() {
    _showCompletionDialog();
  }

  void _showCompletionDialog() {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        title: Row(
          children: [
            Icon(Icons.celebration, color: Colors.orangeAccent),
            SizedBox(width: 12),
            Text(
              'Session Complete!',
              style: GoogleFonts.playfairDisplay(
                fontWeight: FontWeight.bold,
                fontSize: 20,
              ),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '🎉 Amazing! You completed all 4 Pomodoro cycles.',
              style: TextStyle(fontSize: 16, color: Colors.grey.shade700),
            ),
            SizedBox(height: 16),
            Container(
              padding: EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.orange.shade50,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                children: [
                  Icon(Icons.timer, size: 16, color: Colors.orange.shade700),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'You focused deeply with strategic breaks!',
                      style: TextStyle(
                        fontSize: 14,
                        color: Colors.orange.shade800,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(
              'FINISH',
              style: TextStyle(fontWeight: FontWeight.bold, color: Colors.orangeAccent),
            ),
          ),
        ],
      ),
    );
  }

  @override
  void dispose() {
    _searchController.dispose();
    _isLoadingAppsNotifier.dispose();
    super.dispose();
  }

  // **UPDATED: Enhanced app filtering with Sumaia exclusion**
  bool _shouldExcludeApp(Application app) {
    // **NEW: Comprehensive Sumaia exclusion check**
    final isSumaiaApp = 
        app.packageName.toLowerCase().contains('sumaia') || 
        app.appName.toLowerCase().contains('sumaia') ||
        _excludedPackages.any((package) => app.packageName.contains(package));
    
    return !_appBlocker.canBlockApp(app.packageName) || 
           _appBlocker.isAppNameUnblockable(app.appName) ||
           isSumaiaApp; // **ADD SUMAIA EXCLUSION**
  }

  Future<void> _loadInstalledApps() async {
    try {
      List<Application> apps = await DeviceApps.getInstalledApplications(
        includeAppIcons: true,
        includeSystemApps: true,
        onlyAppsWithLaunchIntent: true,
      );
      
      if (mounted) {
        setState(() {
          // **UPDATED: Use enhanced filtering with Sumaia exclusion**
          _installedApps = apps
              .where((app) => 
                  app.enabled && 
                  !_shouldExcludeApp(app))
              .toList()
            ..sort((a, b) => a.appName.toLowerCase().compareTo(b.appName.toLowerCase()));
          _filteredApps = _installedApps;
        });
        _isLoadingAppsNotifier.value = false;
      }
    } catch (e) {
      if (mounted) {
        _isLoadingAppsNotifier.value = false;
      }
    }
  }

  String _formatDuration(Duration duration) {
    String twoDigits(int n) => n.toString().padLeft(2, '0');
    final hours = duration.inHours;
    final minutes = twoDigits(duration.inMinutes.remainder(60));
    final seconds = twoDigits(duration.inSeconds.remainder(60));
    
    if (hours > 0) {
      return '${twoDigits(hours)}:$minutes:$seconds';
    }
    return '$minutes:$seconds';
  }

  void _showTimePicker({
    required BuildContext context,
    required Duration initialDuration,
    required ValueChanged<Duration> onDurationChanged,
  }) {
    Duration tempDuration = initialDuration;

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
                        onDurationChanged(tempDuration);
                        Navigator.pop(context);
                      },
                      child: const Text('Save', style: TextStyle(fontWeight: FontWeight.bold)),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: CupertinoTimerPicker(
                  initialTimerDuration: initialDuration,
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

  void _showInfoDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Row(
          children: [
            Icon(Icons.timer, color: Colors.blueAccent),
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
                'Maximize your productivity with timed focus sessions:',
                style: TextStyle(fontSize: 14, color: Colors.grey.shade700),
              ),
              SizedBox(height: 20),
              
              _buildInfoItem(
                number: '1',
                title: 'Smart App Blocking',
                description: 'Only truly blockable apps can be selected. Critical system apps and Sumaia are automatically protected for your safety.',
              ),
              
              _buildInfoItem(
                number: '2',
                title: 'Pomodoro Technique',
                description: 'Work in focused 25-minute sessions followed by 5-minute breaks. This scientifically proven method helps maintain concentration and prevent burnout.',
              ),
              
              _buildInfoItem(
                number: '3',
                title: 'Backend Protection',
                description: 'Our advanced backend system ensures essential apps remain accessible even if accidentally selected.',
              ),
              
              _buildInfoItem(
                number: '4',
                title: 'Safe & Controlled',
                description: 'You can stop the session anytime if you need full app access. Break times automatically unblock all apps.',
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
                        Icon(Icons.security, size: 16, color: Colors.blue.shade700),
                        SizedBox(width: 8),
                        Text(
                          'Protected Apps Include:',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            color: Colors.blue.shade800,
                          ),
                        ),
                      ],
                    ),
                    SizedBox(height: 8),
                    Text(
                      '• Phone, Messages, Contacts\n• Settings & System apps\n• Emergency & Security apps\n• Device management apps\n• This app (Sumaia)',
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
              'START FOCUSING',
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

  void _showProtectedAppInfo(Application app) {
    final reason = _appBlocker.debugWhyUnblockable(app.packageName, app.appName);
    
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Protected App', style: GoogleFonts.playfairDisplay()),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '${app.appName} cannot be blocked because:',
              style: TextStyle(fontSize: 14, color: Colors.grey.shade700),
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.orange.shade50,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                reason ?? 'This app is essential for device operation.',
                style: TextStyle(fontSize: 13, color: Colors.orange.shade800),
              ),
            ),
            const SizedBox(height: 12),
            Text(
              'This protection ensures your device remains functional and safe during focus sessions.',
              style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('UNDERSTOOD'),
          ),
        ],
      ),
    );
  }

  void _showConfigurationSheet() {
    Duration selectedDuration = const Duration(minutes: 25);
    List<String> selectedApps = List.from(_selectedAppsToBlock);
    _searchController.clear();
    _filteredApps = _installedApps;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) {
        return StatefulBuilder(
          builder: (BuildContext context, StateSetter setModalState) {
            void filterApps(String query) {
              setModalState(() {
                _filteredApps = _installedApps
                    .where((app) =>
                        app.appName.toLowerCase().contains(query.toLowerCase()))
                    .toList();
              });
            }

            return Container(
              height: MediaQuery.of(context).size.height * 0.9,
              decoration: const BoxDecoration(
                color: Color(0xFFF8F8F8),
                borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
              ),
              child: SafeArea(
                child: Column(
                  children: [
                    // Header
                    Padding(
                      padding: const EdgeInsets.all(20.0),
                      child: Text(
                        'Configure Focus Session',
                        style: GoogleFonts.playfairDisplay(
                            fontSize: 24,
                            fontWeight: FontWeight.w700,
                            color: Colors.black87),
                      ),
                    ),

                    Expanded(
                      child: SingleChildScrollView(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            // Time Configuration
                            _buildSectionCard(
                              title: 'Set Session Duration',
                              subtitle: 'Pomodoro is recommended to be 25-50min',
                              child: _buildTimeConfiguration(
                                      duration: selectedDuration,
                                      onTimeChanged: (newDuration) {
                                        setModalState(() {
                                          selectedDuration = newDuration;
                                        });
                                      },
                                    ),
                            ),

                            // App Blocker
                            _buildSectionCard(
                              title: 'Block Distracting Apps',
                              subtitle: 'Only truly blockable apps are shown. Critical system apps and Sumaia are automatically protected.',
                              child: Column(
                                children: [
                                  TextField(
                                    controller: _searchController,
                                    onChanged: filterApps,
                                    decoration: InputDecoration(
                                      hintText: 'Search apps...',
                                      prefixIcon: const Icon(Icons.search),
                                      border: OutlineInputBorder(
                                        borderRadius: BorderRadius.circular(12),
                                        borderSide: BorderSide.none,
                                      ),
                                      filled: true,
                                      fillColor: Colors.grey.shade200,
                                    ),
                                  ),
                                  const SizedBox(height: 10),
                                  _filteredApps.isEmpty
                                      ? _buildEmptyState()
                                      : _buildAppList(
                                          installedApps: _filteredApps,
                                          selectedApps: selectedApps,
                                          onAppSelected: (packageName, isSelected) {
                                            setModalState(() {
                                              if (isSelected) {
                                                selectedApps.add(packageName);
                                              } else {
                                                selectedApps.remove(packageName);
                                              }
                                            });
                                          },
                                        ),
                                ],
                              ),
                            ),

                            // Protection Info Section
                            _buildSectionCard(
                              title: 'Security Protection',
                              subtitle: 'Your device is always safe',
                              child: Container(
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: Colors.green.shade50,
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Row(
                                  children: [
                                    Icon(Icons.verified_user, size: 16, color: Colors.green.shade700),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        '${_installedApps.length} blockable apps available. Critical system apps and Sumaia are automatically protected.',
                                        style: TextStyle(
                                          fontSize: 12,
                                          color: Colors.green.shade800,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),

                            const SizedBox(height: 20),
                          ],
                        ),
                      ),
                    ),

                    // Start Button
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(16.0),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withOpacity(0.1),
                            blurRadius: 10,
                            offset: const Offset(0, -5),
                          ),
                        ],
                      ),
                      child: ElevatedButton(
                        onPressed: () {
                          Navigator.of(context).pop();
                          setState(() {
                            _selectedAppsToBlock = selectedApps;
                          });
                          
                          // Log backend validation results
                          final actuallyBlocked = selectedApps.where((app) => _appBlocker.canBlockApp(app)).toList();
                          final protectedApps = selectedApps.where((app) => !_appBlocker.canBlockApp(app)).toList();
                          
                          print('🎯 Starting Pomodoro with:');
                          print('   • ${actuallyBlocked.length} apps will be blocked');
                          print('   • ${protectedApps.length} protected apps will remain accessible');
                          
                          widget.focusMode.start(
                            selectedDuration,
                            appsToBlock: selectedApps,
                            isPomodoro: true,
                          );
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.blueAccent,
                          minimumSize: const Size(double.infinity, 50),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        child: Text(
                          'Start Focusing',
                          style: GoogleFonts.playfairDisplay(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                              color: Colors.white),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFFDFDFD),
      appBar: AppBar(
        title: Text('Focus Mode', style: GoogleFonts.playfairDisplay(color: Colors.black87, fontWeight: FontWeight.w700)),
        backgroundColor: Colors.white,
        elevation: 0.5,
        centerTitle: true,
        actions: [
          IconButton(
            icon: Icon(Icons.info_outline, color: Colors.blueAccent),
            onPressed: _showInfoDialog,
            tooltip: 'How Focus Mode works',
          ),
        ],
      ),
      body: Center(
        child: ValueListenableBuilder<bool>(
          valueListenable: widget.focusMode.isRunning,
          builder: (context, isRunning, child) {
            if (isRunning) {
              return _buildTimerUI();
            } else {
              return _buildIdleUI();
            }
          },
        ),
      ),
    );
  }

  // --- UI Builder Widgets ---

  Widget _buildIdleUI() {
    return Padding(
      padding: const EdgeInsets.all(24.0),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(24),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.08),
                  blurRadius: 20,
                  offset: const Offset(0, 10),
                ),
              ],
            ),
            child: Column(
              children: [
                const Icon(LucideIcons.brainCircuit, size: 60, color: Colors.blueAccent),
                const SizedBox(height: 16),
                Text(
                  'Ready to Focus?',
                  style: GoogleFonts.playfairDisplay(
                      fontSize: 28,
                      fontWeight: FontWeight.bold,
                      color: Colors.black87),
                ),
                const SizedBox(height: 8),
                Text(
                  'Block distracting apps while keeping essential services available.',
                  textAlign: TextAlign.center,
                  style: GoogleFonts.playfairDisplay(fontSize: 16, color: Colors.black54),
                ),
                const SizedBox(height: 24),
                ValueListenableBuilder<bool>(
                  valueListenable: _isLoadingAppsNotifier,
                  builder: (context, isLoading, child) {
                    return isLoading
                        ? ElevatedButton.icon(
                            onPressed: null,
                            icon: const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                              ),
                            ),
                            label: Text(
                              'Loading Apps...',
                              style: GoogleFonts.playfairDisplay(
                                fontWeight: FontWeight.bold,
                                color: Colors.white,
                              ),
                            ),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.blueAccent.withOpacity(0.7),
                              padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 12),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                          )
                        : ElevatedButton.icon(
                            onPressed: _showConfigurationSheet,
                            icon: const Icon(Icons.settings, color: Colors.white),
                            label: Text(
                              'Configure Session',
                              style: GoogleFonts.playfairDisplay(
                                fontWeight: FontWeight.bold,
                                color: Colors.white,
                              ),
                            ),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.blueAccent,
                              padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 12),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                          );
                  },
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTimerUI() {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        ValueListenableBuilder<bool>(
          valueListenable: widget.focusMode.isWorking,
          builder: (context, isWorking, child) {
            return Column(
              children: [
                Text(
                  isWorking ? 'WORK TIME' : 'BREAK TIME',
                  style: GoogleFonts.playfairDisplay(
                    fontSize: 32,
                    fontWeight: FontWeight.w700,
                    color: isWorking ? Colors.blueAccent : Colors.green,
                  ),
                ),
                SizedBox(height: 8),
                Text(
                  isWorking ? 'Apps are blocked - Stay focused!' : 'Apps are unlocked - Time to relax!',
                  style: TextStyle(
                    fontSize: 16,
                    color: isWorking ? Colors.blueAccent.withOpacity(0.7) : Colors.green.withOpacity(0.7),
                  ),
                ),
                SizedBox(height: 8),
                if (!isWorking) ...[
                  Container(
                    padding: EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    decoration: BoxDecoration(
                      color: Colors.green.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.lock_open, size: 16, color: Colors.green),
                        SizedBox(width: 8),
                        Text(
                          'You can now access blocked apps',
                          style: TextStyle(
                            fontSize: 14,
                            color: Colors.green,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            );
          },
        ),
        SizedBox(height: 20),
        ValueListenableBuilder<Duration>(
          valueListenable: widget.focusMode.timeLeft,
          builder: (context, timeLeft, child) {
            return Text(
              _formatDuration(timeLeft),
              style: GoogleFonts.robotoMono(
                fontSize: 72,
                fontWeight: FontWeight.bold,
                color: Colors.black87,
              ),
            );
          },
        ),
        SizedBox(height: 20),
        ValueListenableBuilder<int>(
          valueListenable: widget.focusMode.completedCycles,
          builder: (context, completedCycles, child) {
            return Container(
              padding: EdgeInsets.symmetric(horizontal: 20, vertical: 8),
              decoration: BoxDecoration(
                color: Colors.blueAccent.withOpacity(0.1),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Text(
                'Completed Cycles: $completedCycles/4',
                style: GoogleFonts.playfairDisplay(
                  fontSize: 16,
                  color: Colors.blueAccent,
                  fontWeight: FontWeight.w600,
                ),
              ),
            );
          },
        ),
        SizedBox(height: 40),
        ElevatedButton.icon(
          onPressed: _showStopConfirmation,
          icon: Icon(Icons.stop, color: Colors.white),
          label: Text('Stop Session', style: GoogleFonts.playfairDisplay(fontWeight: FontWeight.bold, color: Colors.white)),
          style: ElevatedButton.styleFrom(
            backgroundColor: Colors.redAccent,
            padding: EdgeInsets.symmetric(horizontal: 40, vertical: 15),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          ),
        ),
      ],
    );
  }

  void _showStopConfirmation() {
    bool isWorking = widget.focusMode.isWorking.value;
    int completedCycles = widget.focusMode.completedCycles.value;
    Duration timeLeft = widget.focusMode.timeLeft.value;
    
    showDialog(
      context: context,
      barrierDismissible: true,
      builder: (context) => Dialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        child: Container(
          padding: EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Header
              Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: Colors.red.shade100,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(Icons.pause_circle_filled, color: Colors.redAccent),
                  ),
                  SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'End Focus Session?',
                      style: GoogleFonts.playfairDisplay(
                        fontSize: 22,
                        fontWeight: FontWeight.bold,
                        color: Colors.black87,
                      ),
                    ),
                  ),
                ],
              ),
              
              SizedBox(height: 20),
              
              // Session Summary
              Container(
                padding: EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.grey.shade50,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Column(
                  children: [
                    _buildSummaryRow('Current State', isWorking ? 'Work Session' : 'Break Time', 
                        isWorking ? Colors.blueAccent : Colors.green),
                    _buildSummaryRow('Time Remaining', _formatDuration(timeLeft), Colors.grey.shade700),
                    _buildSummaryRow('Completed Cycles', '$completedCycles/4', 
                        completedCycles > 0 ? Colors.green : Colors.grey),
                  ],
                ),
              ),
              
              SizedBox(height: 16),
              
              // Warning message
              Container(
                padding: EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.orange.shade50,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Colors.orange.shade200),
                ),
                child: Row(
                  children: [
                    Icon(Icons.lightbulb_outline, size: 18, color: Colors.orange.shade700),
                    SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        isWorking
                            ? 'Consider finishing this work session first'
                            : 'Your progress will be saved until next time',
                        style: TextStyle(
                          fontSize: 13,
                          color: Colors.orange.shade800,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              
              SizedBox(height: 24),
              
              // Buttons
              Row(
                children: [
                  // Cancel button
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => Navigator.pop(context),
                      style: OutlinedButton.styleFrom(
                        padding: EdgeInsets.symmetric(vertical: 12),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                        side: BorderSide(color: Colors.grey.shade300),
                      ),
                      child: Text(
                        'CONTINUE',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          color: Colors.grey.shade700,
                        ),
                      ),
                    ),
                  ),
                  
                  SizedBox(width: 12),
                  
                  // Stop button
                  Expanded(
                    child: ElevatedButton(
                      onPressed: () {
                        Navigator.pop(context);
                        widget.focusMode.stop();
                        
                        // Show success feedback
                        _showStopConfirmationFeedback();
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.redAccent,
                        padding: EdgeInsets.symmetric(vertical: 12),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      child: Text(
                        'STOP',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSummaryRow(String label, String value, Color valueColor) {
    return Padding(
      padding: EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: 14,
              color: Colors.grey.shade600,
            ),
          ),
          Text(
            value,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.bold,
              color: valueColor,
            ),
          ),
        ],
      ),
    );
  }

  void _showStopConfirmationFeedback() {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            Icon(Icons.done_all, color: Colors.white, size: 20),
            SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'Session Ended',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 14,
                    ),
                  ),
                  Text(
                    'All apps are now accessible',
                    style: TextStyle(fontSize: 12),
                  ),
                ],
              ),
            ),
          ],
        ),
        backgroundColor: Colors.green,
        duration: Duration(seconds: 3),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
    );
  }

  Widget _buildSectionCard({required String title, String? subtitle, required Widget child}) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 10,
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: GoogleFonts.playfairDisplay(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                color: Colors.black87),
          ),
          if (subtitle != null) ...[
            const SizedBox(height: 4),
            Text(
              subtitle,
              style: const TextStyle(
                fontSize: 12,
                color: Colors.grey,
              ),
            ),
          ],
          const SizedBox(height: 12),
          child,
        ],
      ),
    );
  }

  Widget _buildTimeConfiguration({
    required Duration duration,
    required ValueChanged<Duration> onTimeChanged,
  }) {
    String formattedDuration = '${duration.inHours}H ${duration.inMinutes.remainder(60)}min';
    return ListTile(
      title: Text(
        formattedDuration,
        style: GoogleFonts.robotoMono(
          fontSize: 24,
          fontWeight: FontWeight.bold,
          color: Colors.blueAccent,
        ),
      ),
      trailing: const Icon(Icons.edit, color: Colors.grey),
      onTap: () => _showTimePicker(
        context: context,
        initialDuration: duration,
        onDurationChanged: onTimeChanged,
      ),
    );
  }

  Widget _buildAppList({
    required List<Application> installedApps,
    required List<String> selectedApps,
    required Function(String, bool) onAppSelected,
  }) {
    return SizedBox(
      height: 300,
      child: ListView.builder(
        shrinkWrap: true,
        physics: const AlwaysScrollableScrollPhysics(),
        itemCount: installedApps.length,
        itemBuilder: (context, index) {
          final app = installedApps[index];
          final isSelected = selectedApps.contains(app.packageName);
          final isBlockable = _appBlocker.canBlockApp(app.packageName) && 
                             !_appBlocker.isAppNameUnblockable(app.appName);
          
          return ListTile(
            leading: app is ApplicationWithIcon
                ? Image.memory(app.icon, width: 40, height: 40)
                : const CircleAvatar(child: Icon(Icons.apps)),
            title: Text(
              app.appName,
              style: TextStyle(
                fontWeight: FontWeight.w500,
                color: isBlockable ? Colors.black87 : Colors.grey.shade600,
              ),
              overflow: TextOverflow.ellipsis,
            ),
            subtitle: Text(
              app.packageName,
              style: TextStyle(
                fontSize: 12,
                color: isBlockable ? Colors.grey.shade600 : Colors.orange.shade600,
              ),
              overflow: TextOverflow.ellipsis,
            ),
            trailing: isBlockable
                ? Checkbox(
                    value: isSelected,
                    onChanged: (value) {
                      if (value != null) {
                        onAppSelected(app.packageName, value);
                      }
                    },
                  )
                : IconButton(
                    icon: Icon(Icons.info_outline, size: 20, color: Colors.orange.shade600),
                    onPressed: () => _showProtectedAppInfo(app),
                    tooltip: 'Why is this app protected?',
                  ),
            onTap: isBlockable
                ? () => onAppSelected(app.packageName, !isSelected)
                : () => _showProtectedAppInfo(app),
          );
        },
      ),
    );
  }

  Widget _buildEmptyState() {
    return Container(
      height: 200,
      padding: const EdgeInsets.all(20),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(Icons.search_off, size: 50, color: Colors.grey),
          const SizedBox(height: 16),
          Text(
            'No blockable apps found',
            style: GoogleFonts.playfairDisplay(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: Colors.grey,
            ),
          ),
          const SizedBox(height: 8),
          const Text(
            'Try adjusting your search terms',
            textAlign: TextAlign.center,
            style: TextStyle(color: Colors.grey),
          ),
        ],
      ),
    );
  }
}