import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'focus_mode.dart';
import 'focus_mode_screen.dart';
import 'daily_usage_goal.dart';
import 'app_blocker_screen.dart';
import 'app_blocker.dart';

/// The main screen of the application where users can select and manage
/// different productivity and mindful usage modes.
///
/// This screen provides access to features like App Blocker,
/// Daily Usage Goal, and Pomodoro Focus Mode.
class HomeScreen extends StatefulWidget {
  /// Creates a [HomeScreen] widget.
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

/// The state for the [HomeScreen] widget.
///
/// Manages the state and logic for various modes and handles UI animations and navigation.
class _HomeScreenState extends State<HomeScreen> with TickerProviderStateMixin {
  /// Instance of [FocusMode] to manage focus sessions.
  final FocusMode focusMode = FocusMode();

  /// Instance of [AppBlocker] to control app blocking features.
  final AppBlocker appBlocker = AppBlocker();

  /// Controller for the play button animation.
  late AnimationController _playController;

  /// Animation for scaling the play button.
  late Animation<double> _scaleAnimation;

  @override
  void initState() {
    super.initState();
    _playController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 150),
    );
    _scaleAnimation = Tween<double>(begin: 1.0, end: 0.85).animate(
      CurvedAnimation(parent: _playController, curve: Curves.easeInOut),
    );
    
    _loadAppBlockerState();
  }

  /// Loads the saved state of the App Blocker from shared preferences.
  ///
  /// Initializes the app blocker and updates its active status.
  Future<void> _loadAppBlockerState() async {
    await appBlocker.initialize();
  }

  @override
  void dispose() {
    focusMode.dispose();
    appBlocker.dispose();
    _playController.dispose();
    super.dispose();
  }

  /// Navigates to the [FocusModeScreen] to start a focus session.
  void _startFocusMode() {
    Navigator.push(
      context,
      PageRouteBuilder(
        pageBuilder: (_, __, ___) => FocusModeScreen(focusMode: focusMode),
        transitionDuration: const Duration(milliseconds: 600),
        transitionsBuilder: (_, anim, __, child) {
          return FadeTransition(
            opacity: CurvedAnimation(parent: anim, curve: Curves.easeInOut),
            child: child,
          );
        },
      ),
    );
  }

  /// Navigates to the [DailyUsageGoalScreen] to manage daily usage goals.
  void _navigateToDailyGoal() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => const DailyUsageGoalScreen()),
    );
  }

  /// Navigates to the [AppBlockerScreen] to configure blocked applications.
  void _navigateToAppBlocker() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => const AppBlockerScreen()),
    );
  }

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.of(context).size.width;

    return Scaffold(
      backgroundColor: const Color(0xFFFDFDFD),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0.5,
        centerTitle: true,
        title: Text(
          'Welcome Back',
          style: GoogleFonts.playfairDisplay(
            color: Colors.black87,
            fontSize: 22,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 24.0, vertical: 40),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Text(
              'Choose your productivity mode:',
              textAlign: TextAlign.center,
              style: GoogleFonts.playfairDisplay(
                fontSize: 20,
                color: Colors.black54,
                fontWeight: FontWeight.w500,
              ),
            ),
            const SizedBox(height: 24),

            // APP BLOCKER
            _buildAppBlockerOption(
              context,
              title: 'App Blocker',
              subtitle: 'Select apps to block and regain control of your time.',
              icon: Icons.block,
              color: const Color.fromARGB(255, 18, 184, 9),
              maxWidth: screenWidth - 120,
            ),
            const SizedBox(height: 24),

            // DAILY USAGE GOAL
            GestureDetector(
              onTap: _navigateToDailyGoal,
              child: Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(24),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black12,
                      blurRadius: 16,
                      offset: const Offset(0, 8),
                    ),
                  ],
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: const Color(0xFF6EC1E4).withAlpha((255 * 0.1).round()),
                      ),
                      child: Icon(Icons.hourglass_bottom, color: const Color(0xFF6EC1E4), size: 28),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Daily Usage Goal',
                            style: GoogleFonts.playfairDisplay(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                              color: Colors.black87,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'Set a daily limit goal to become more aware and disciplined with your usage time.',
                            style: const TextStyle(
                              fontSize: 13,
                              color: Colors.black45,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 24),

            // POMODORO FOCUS MODE
            _buildPomodoroButton(
              context,
              title: 'Pomodoro Focus Mode',
              subtitle: 'Work in focused intervals with 5 minute breaks to maximize productivity.',
              icon: LucideIcons.clock9,
              color: const Color.fromARGB(255, 255, 99, 71),
              onPressed: _startFocusMode,
              maxWidth: screenWidth - 120,
            ),
            const SizedBox(height: 40),
            
            Text(
              '"Clarity begins when noise ends."',
              textAlign: TextAlign.center,
              style: GoogleFonts.playfairDisplay(
                fontSize: 14,
                fontStyle: FontStyle.italic,
                color: Colors.black45,
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Builds a customizable button widget for starting the Pomodoro Focus Mode.
  ///
  /// This widget displays a title, subtitle, icon, and a play button with an animation.
  ///
  /// [context] The build context.
  /// [title] The main title of the option.
  /// [subtitle] A brief description of the option.
  /// [icon] The icon to display next to the title.
  /// [color] The accent color for the icon and play button.
  /// [onPressed] The callback function when the play button is pressed.
  /// [maxWidth] The maximum width for the text content.
  Widget _buildPomodoroButton(
    BuildContext context,
    {
    required String title,
    required String subtitle,
    required IconData icon,
    required Color color,
    required VoidCallback onPressed,
    required double maxWidth,
  }) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: Colors.black12,
            blurRadius: 16,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: color.withAlpha((255 * 0.1).round()),
            ),
            child: Icon(icon, color: color, size: 28),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: maxWidth),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: GoogleFonts.playfairDisplay(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: Colors.black87,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    subtitle,
                    style: const TextStyle(
                      fontSize: 13,
                      color: Colors.black45,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 8),
          GestureDetector(
            onTapDown: (_) => _playController.forward(),
            onTapUp: (_) {
              _playController.reverse();
              onPressed();
            },
            onTapCancel: () => _playController.reverse(),
            child: ScaleTransition(
              scale: _scaleAnimation,
              child: AnimatedBuilder(
                animation: _scaleAnimation,
                builder: (context, child) {
                  return Transform.scale(
                    scale: _scaleAnimation.value,
                    child: Container(
                      width: 56,
                      height: 56,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: color.withAlpha((255 * 0.15).round()),
                        boxShadow: [
                          BoxShadow(
                            color: color.withAlpha((255 * 0.5).round()),
                            blurRadius: 12,
                            spreadRadius: 1,
                          ),
                        ],
                      ),
                      child: Icon(Icons.play_arrow, size: 30, color: color),
                    ),
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// Builds a customizable option widget for navigating to App Blocker settings.
  ///
  /// This widget displays a title, subtitle, icon, and a forward arrow icon.
  /// It's used for navigating to detailed settings screens.
  ///
  /// [context] The build context.
  /// [title] The main title of the option.
  /// [subtitle] A brief description of the option.
  /// [icon] The icon to display next to the title.
  /// [color] The accent color for the icon.
  /// [maxWidth] The maximum width for the text content.
  Widget _buildAppBlockerOption(
    BuildContext context,
    {
    required String title,
    required String subtitle,
    required IconData icon,
    required Color color,
    required double maxWidth,
  }) {
    return GestureDetector(
      onTap: _navigateToAppBlocker,
      child: Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(24),
          boxShadow: [
            BoxShadow(
              color: Colors.black12,
              blurRadius: 16,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: color.withAlpha((255 * 0.1).round()),
              ),
              child: Icon(icon, color: color, size: 28),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: ConstrainedBox(
                constraints: BoxConstraints(maxWidth: maxWidth),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: GoogleFonts.playfairDisplay(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: Colors.black87,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      subtitle,
                      style: const TextStyle(
                        fontSize: 13,
                        color: Colors.black45,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 8),
            Container(
              width: 56,
              height: 56,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: color.withAlpha((255 * 0.1).round()),
              ),
              child: Icon(Icons.arrow_forward_ios, size: 20, color: color),
            ),
          ],
        ),
      ),
    );
  }
}