import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'focus_mode.dart';
import 'package:device_apps/device_apps.dart';
import 'dart:typed_data';
import 'package:lucide_icons/lucide_icons.dart';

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

  @override
  void initState() {
    super.initState();
    _loadInstalledApps();
  }

  @override
  void dispose() {
    _searchController.dispose();
    _isLoadingAppsNotifier.dispose();
    super.dispose();
  }

  Future<void> _loadInstalledApps() async {
    List<Application> apps = await DeviceApps.getInstalledApplications(
      includeAppIcons: true,
      includeSystemApps: true,
      onlyAppsWithLaunchIntent: true,
    );
    if (mounted) {
      setState(() {
        _installedApps = apps
            .where((app) =>
                app.appName != "Sumaia" && // Explicitly exclude Sumaia
                app.enabled // Only enabled apps
            )
            .toList()
          ..sort((a, b) => a.appName.toLowerCase().compareTo(b.appName.toLowerCase()));
        _filteredApps = _installedApps;
      });
      _isLoadingAppsNotifier.value = false;
    }
  }

  String _formatDuration(Duration duration) {
    String twoDigits(int n) => n.toString().padLeft(2, '0');
    final minutes = twoDigits(duration.inMinutes.remainder(60));
    final seconds = twoDigits(duration.inSeconds.remainder(60));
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

  void _showConfigurationSheet() {
    // Temporary state for the modal sheet
    Duration selectedDuration = const Duration(minutes: 25);
    bool isPomodoro = true;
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
                child: SingleChildScrollView( 
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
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

                      // Time Configuration
                      _buildSectionCard(
                        title: 'Choose your session interval',
                        child: isPomodoro
                            ? _buildPomodoroInfo()
                            : _buildTimeConfiguration(
                                duration: selectedDuration,
                                onTimeChanged: (newDuration) {
                                  setModalState(() {
                                    selectedDuration = newDuration;
                                  });
                                },
                              ),
                      ),

                      // Mode Switch
                      _buildSectionCard(
                        title: 'Mode',
                        child: SwitchListTile(
                          title: Text('Pomodoro Mode', style: GoogleFonts.playfairDisplay(fontWeight: FontWeight.bold)),
                          subtitle: const Text('Or follow the Pomodoro method (25 min work, 5 min break cycles).'),
                          value: isPomodoro,
                          onChanged: (value) {
                            setModalState(() {
                              isPomodoro = value;
                              selectedDuration = Duration(minutes: value ? 25 : 30);
                            });
                          },
                          activeColor: Colors.blueAccent,
                        ),
                      ),

                      // App Blocker
                      _buildSectionCard(
                        title: 'Block Apps',
                        child: Column(
                                children: [
                                  TextField(
                                    controller: _searchController,
                                    onChanged: filterApps,
                                    decoration: InputDecoration(
                                      hintText: 'Search apps...',
                                      prefixIcon: Icon(Icons.search),
                                      border: OutlineInputBorder(
                                        borderRadius: BorderRadius.circular(12),
                                        borderSide: BorderSide.none,
                                      ),
                                      filled: true,
                                      fillColor: Colors.grey.shade200,
                                    ),
                                  ),
                                  const SizedBox(height: 10),
                                  _buildAppList(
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

                      // Start Button
                      Padding(
                        padding: const EdgeInsets.all(16.0),
                        child: ElevatedButton(
                          onPressed: () {
                            Navigator.of(context).pop();
                            setState(() {
                              _selectedAppsToBlock = selectedApps;
                            });
                            widget.focusMode.start(
                              selectedDuration,
                              appsToBlock: _selectedAppsToBlock,
                              isPomodoro: isPomodoro,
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
                  'Configure your session and block distractions to get in the zone.',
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
            return Text(
              isWorking ? 'Work Time' : 'Break Time',
              style: GoogleFonts.playfairDisplay(
                  fontSize: 32,
                  fontWeight: FontWeight.w700,
                  color: isWorking ? Colors.blueAccent : Colors.green),
            );
          },
        ),
        ValueListenableBuilder<Duration>(
          valueListenable: widget.focusMode.timeLeft,
          builder: (context, timeLeft, child) {
            return Text(
              _formatDuration(timeLeft),
              style: GoogleFonts.robotoMono(
                  fontSize: 72,
                  fontWeight: FontWeight.bold,
                  color: Colors.black87),
            );
          },
        ),
        ValueListenableBuilder<int>(
          valueListenable: widget.focusMode.completedCycles,
          builder: (context, completedCycles, child) {
            return Text(
              'Completed Cycles: $completedCycles',
              style: GoogleFonts.playfairDisplay(fontSize: 18, color: Colors.black54),
            );
          },
        ),
        const SizedBox(height: 40),
        ElevatedButton.icon(
          onPressed: () => widget.focusMode.stop(),
          icon: const Icon(Icons.stop, color: Colors.white),
          label: Text('Stop Session', style: GoogleFonts.playfairDisplay(fontWeight: FontWeight.bold, color: Colors.white)),
          style: ElevatedButton.styleFrom(
            backgroundColor: Colors.redAccent,
            padding: const EdgeInsets.symmetric(horizontal: 40, vertical: 15),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildSectionCard({required String title, required Widget child, bool expandChild = false}) {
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
                color: Colors.black54),
          ),
          const SizedBox(height: 12),
          if (expandChild) Expanded(child: child) else child,
        ],
      ),
    );
  }

  Widget _buildPomodoroInfo() {
    return const ListTile(
      leading: Icon(LucideIcons.brain, color: Colors.blueAccent),
      title: Text('Standard Pomodoro'),
      subtitle: Text('25 min work, 5 min break'),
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
    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: ListView.builder(
        shrinkWrap: true, // <-- FIX: Allow list to size itself within the scroll view
        physics: const NeverScrollableScrollPhysics(), // <-- FIX: Delegate scrolling to parent
        itemCount: installedApps.length,
        itemBuilder: (context, index) {
          final app = installedApps[index];
          final isSelected = selectedApps.contains(app.packageName);
          return CheckboxListTile(
            value: isSelected,
            onChanged: (value) {
              if (value != null) {
                onAppSelected(app.packageName, value);
              }
            },
            title: Text(app.appName, style: const TextStyle(fontWeight: FontWeight.w500)),
            secondary: app is ApplicationWithIcon
                ? Image.memory(app.icon, width: 40, height: 40)
                : const CircleAvatar(child: Icon(Icons.apps)),
            controlAffinity: ListTileControlAffinity.trailing,
          );
        },
      ),
    );
  }
}

