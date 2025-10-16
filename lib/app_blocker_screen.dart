import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:device_apps/device_apps.dart';
import 'package:google_fonts/google_fonts.dart';
import 'app_blocker.dart';

class AppBlockerScreen extends StatefulWidget {
  const AppBlockerScreen({super.key});

  @override
  State<AppBlockerScreen> createState() => _AppBlockerScreenState();
}

class _AppBlockerScreenState extends State<AppBlockerScreen> {
  final AppBlocker _appBlocker = AppBlocker();
  List<Application> _installedApps = [];
  List<Application> _filteredApps = [];
  List<String> _selectedApps = [];
  bool _isLoading = true;
  bool _isBlockerActive = false;
  final TextEditingController _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _initializeData();
    _searchController.addListener(_filterApps);
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _filterApps() {
    final query = _searchController.text.toLowerCase();
    setState(() {
      _filteredApps = _installedApps
          .where((app) => app.appName.toLowerCase().contains(query))
          .toList();
    });
  }

  Future<void> _initializeData() async {
    await _appBlocker.initialize();
    await _getInstalledApps();
    setState(() {
      _selectedApps = List.from(_appBlocker.blockedApps);
      _isBlockerActive = _appBlocker.isActive;
      _isLoading = false;
    });
  }

  Future<void> _getInstalledApps() async {
    List<Application> apps = await DeviceApps.getInstalledApplications(
      includeAppIcons: true,
      includeSystemApps: true,
      onlyAppsWithLaunchIntent: true,
    );
    
    // **NEW: Filter out unblockable apps using the backend logic**
    final blockableApps = apps.where((app) => 
        app.appName != "Sumaia" &&
        app.enabled &&
        _appBlocker.canBlockApp(app.packageName) &&
        !_appBlocker.isAppNameUnblockable(app.appName)
    ).toList();
    
    setState(() {
      _installedApps = blockableApps
        ..sort((a, b) => a.appName.compareTo(b.appName));
      _filteredApps = _installedApps;
    });
  }

  void _toggleAppSelection(String packageName, bool selected) {
    setState(() {
      if (selected) {
        if (!_selectedApps.contains(packageName)) {
          _selectedApps.add(packageName);
        }
      } else {
        _selectedApps.remove(packageName);
      }
    });
  }

  Future<void> _saveSelections() async {
    final currentBlocked = _appBlocker.blockedApps;

    // Remove deselected apps
    for (final packageName in currentBlocked) {
      if (!_selectedApps.contains(packageName)) {
        await _appBlocker.removeBlockedApp(packageName);
      }
    }

    // Add new apps (with backend validation)
    for (final packageName in _selectedApps) {
      if (!currentBlocked.contains(packageName)) {
        await _appBlocker.addBlockedApp(packageName);
      }
    }

    // **NEW: Validate blocked apps to ensure no unblockable apps slipped through**
    await _appBlocker.validateBlockedApps();
    
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'App blocker settings saved for ${_selectedApps.length} apps',
          style: GoogleFonts.playfairDisplay(),
        ),
        backgroundColor: Colors.green.shade700,
        duration: const Duration(seconds: 2),
      ),
    );
    
    Navigator.pop(context, _selectedApps);
  }

  void _showDisableConfirmationDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(
          'Disable App Blocker?',
          style: GoogleFonts.playfairDisplay(fontWeight: FontWeight.bold),
        ),
        content: const Text('Are you sure you want to disable the app blocker?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () {
              setState(() {
                _isBlockerActive = false;
              });
              _appBlocker.toggleBlocker(false);
              Navigator.pop(context);
            },
            child: const Text(
              'Disable',
              style: TextStyle(color: Colors.red),
            ),
          ),
        ],
      ),
    );
  }

  // **UPDATED: Enhanced info dialog with backend integration details**
  void _showInfoDialog() {
    final unblockablePatterns = _appBlocker.getUnblockablePatterns();
    
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Row(
          children: [
            Icon(Icons.info_outline, color: Colors.blueAccent.shade700),
            const SizedBox(width: 12),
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
                'Block distracting apps and stay focused with these features:',
                style: TextStyle(fontSize: 14, color: Colors.grey.shade700),
              ),
              const SizedBox(height: 20),
              
              _buildInfoItem(
                number: '1',
                title: 'Smart App Filtering',
                description: 'Critical system apps (Phone, Messages, Settings, etc.) are automatically protected and cannot be blocked for your safety.',
              ),
              
              _buildInfoItem(
                number: '2',
                title: 'Real-Time Blocking',
                description: 'When you try to open a blocked app, you\'ll be immediately redirected back to Sumaia.',
              ),
              
              _buildInfoItem(
                number: '3',
                title: 'Enhanced Security',
                description: 'Backend validation ensures essential apps are never blocked, even if accidentally selected.',
              ),
              
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(12),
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
                        const SizedBox(width: 8),
                        Text(
                          'Protected Apps:',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            color: Colors.blue.shade800,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      '• Phone, Messages, Contacts\n• Settings & System apps\n• Emergency & Security apps\n• This app (Sumaia)\n• Carrier & Device management',
                      style: TextStyle(fontSize: 12, color: Colors.blue.shade700),
                    ),
                  ],
                ),
              ),
              
              // **NEW: Debug information (optional - can be removed in production)**
              if (_isLoading == false) ...[
                const SizedBox(height: 16),
                ExpansionTile(
                  title: Text(
                    'Technical Details',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                      color: Colors.grey.shade700,
                    ),
                  ),
                  children: [
                    Text(
                      'Blockable apps found: ${_installedApps.length}',
                      style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
                    ),
                    Text(
                      'Unblockable patterns: ${unblockablePatterns['packages']!.length} packages, ${unblockablePatterns['keywords']!.length} keywords',
                      style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text(
              'GOT IT',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInfoItem({required String number, required String title, required String description}) {
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 24,
            height: 24,
            decoration: BoxDecoration(
              color: Colors.blueAccent.shade700,
              shape: BoxShape.circle,
            ),
            child: Center(
              child: Text(
                number,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 14,
                    color: Colors.black87,
                  ),
                ),
                const SizedBox(height: 4),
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

  Future<Uint8List?> _getAppIcon(Application app) async {
    try {
      if (app is ApplicationWithIcon) {
        return app.icon;
      }
    } catch (e) {
      debugPrint('Error loading icon for ${app.appName}: $e');
    }
    return null;
  }

  // **NEW: Show why an app is unblockable (for debugging)**
  void _showUnblockableInfo(Application app) {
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
              'This protection ensures your device remains functional and safe.',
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8F8F8),
      appBar: AppBar(
        title: Text(
          'App Blocker', 
          style: GoogleFonts.playfairDisplay(
            color: Colors.black87, 
            fontWeight: FontWeight.w700,
            fontSize: 22,
          ),
        ),
        backgroundColor: Colors.transparent,
        elevation: 0,
        centerTitle: true,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, color: Colors.black87, size: 20),
          onPressed: () => Navigator.pop(context),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.info_outline, color: Colors.blueAccent, size: 22),
            onPressed: _showInfoDialog,
            tooltip: 'How it works',
          ),
        ],
      ),
      body: _isLoading
          ? const Center(
              child: CircularProgressIndicator(
                valueColor: AlwaysStoppedAnimation<Color>(Color(0xFF6EC1E4)),
              ),
            )
          : Column(
              children: [
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.all(16),
                    children: [
                      // Header Card
                      _buildHeaderCard(),
                      const SizedBox(height: 24),

                      // Search Bar
                      _buildSearchBar(),
                      const SizedBox(height: 16),

                      // **UPDATED: App List with protection info**
                      _buildAppList(),
                    ],
                  ),
                ),
                // Save Button
                _buildBottomBar(),
              ],
            ),
    );
  }

  Widget _buildHeaderCard() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 20),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Colors.white,
            Colors.grey.shade50,
          ],
        ),
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.06),
            blurRadius: 25,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        children: [
          SwitchListTile(
            value: _isBlockerActive,
            onChanged: (value) {
              if (!value) {
                _showDisableConfirmationDialog();
              } else {
                setState(() {
                  _isBlockerActive = true;
                });
                _appBlocker.toggleBlocker(true);
              }
            },
            title: Text(
              'App Blocker Status',
              style: GoogleFonts.playfairDisplay(
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
            ),
            subtitle: Text(
              _isBlockerActive ? 'ACTIVE • Apps are being blocked' : 'INACTIVE • All apps accessible',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w500,
                color: _isBlockerActive ? Colors.green.shade700 : Colors.redAccent.shade700,
              ),
            ),
            secondary: Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: _isBlockerActive ? Colors.green.shade100 : Colors.red.shade100,
                shape: BoxShape.circle,
              ),
              child: Icon(
                _isBlockerActive ? Icons.shield : Icons.shield_outlined,
                color: _isBlockerActive ? Colors.green.shade700 : Colors.redAccent.shade700,
                size: 28,
              ),
            ),
            contentPadding: EdgeInsets.zero,
          ),
          const SizedBox(height: 16),
          Divider(color: Colors.grey.shade300, height: 1),
          const SizedBox(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${_selectedApps.length} apps selected',
                    style: const TextStyle(
                      fontWeight: FontWeight.w600, 
                      color: Colors.black87,
                      fontSize: 15,
                    ),
                  ),
                  Text(
                    '${_installedApps.length} blockable apps available',
                    style: TextStyle(
                      fontSize: 12,
                      color: Colors.grey.shade600,
                    ),
                  ),
                ],
              ),
              if (_selectedApps.isNotEmpty)
                TextButton(
                  onPressed: () {
                    setState(() {
                      _selectedApps.clear();
                    });
                  },
                  style: TextButton.styleFrom(
                    foregroundColor: Colors.redAccent,
                  ),
                  child: const Text(
                    'Clear All',
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildSearchBar() {
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: TextField(
        controller: _searchController,
        decoration: InputDecoration(
          hintText: 'Search apps to block...',
          hintStyle: TextStyle(color: Colors.grey.shade500),
          prefixIcon: Icon(Icons.search, color: Colors.grey.shade600),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(16),
            borderSide: BorderSide.none,
          ),
          filled: true,
          fillColor: Colors.white,
          contentPadding: const EdgeInsets.symmetric(vertical: 0, horizontal: 16),
        ),
      ),
    );
  }

  Widget _buildAppList() {
    if (_filteredApps.isEmpty) {
      return Container(
        margin: const EdgeInsets.symmetric(vertical: 40),
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Column(
          children: [
            Icon(Icons.search_off_rounded, size: 48, color: Colors.grey.shade400),
            const SizedBox(height: 12),
            Text(
              'No blockable apps found',
              style: TextStyle(
                color: Colors.grey.shade500,
                fontSize: 16,
                fontWeight: FontWeight.w500,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Try a different search term',
              style: TextStyle(
                color: Colors.grey.shade400,
                fontSize: 14,
              ),
            ),
          ],
        ),
      );
    }
    return ListView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: _filteredApps.length,
      itemBuilder: (context, index) {
        final app = _filteredApps[index];
        return _buildAppListItem(app);
      },
    );
  }

  Widget _buildAppListItem(Application app) {
    final isSelected = _selectedApps.contains(app.packageName);
    final isBlockable = _appBlocker.canBlockApp(app.packageName) && 
                       !_appBlocker.isAppNameUnblockable(app.appName);
    
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 4),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.04),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: ListTile(
        leading: FutureBuilder<Uint8List?>(
          future: _getAppIcon(app),
          builder: (context, snapshot) {
            if (snapshot.hasData && snapshot.data != null) {
              return Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(10),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.1),
                      blurRadius: 4,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: Image.memory(
                    snapshot.data!,
                    width: 40,
                    height: 40,
                    fit: BoxFit.cover,
                  ),
                ),
              );
            }
            return Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: Colors.grey.shade200,
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Icon(Icons.android, size: 20, color: Colors.grey),
            );
          },
        ),
        title: Text(
          app.appName,
          style: GoogleFonts.playfairDisplay(
            fontSize: 16,
            fontWeight: FontWeight.w500,
          ),
        ),
        subtitle: Text(
          app.packageName,
          style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
          overflow: TextOverflow.ellipsis,
        ),
        trailing: isBlockable
            ? Checkbox(
                value: isSelected,
                onChanged: (value) => _toggleAppSelection(app.packageName, value!),
                activeColor: const Color(0xFF6EC1E4),
                checkColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(4),
                ),
              )
            : IconButton(
                icon: Icon(Icons.info_outline, size: 20, color: Colors.orange.shade600),
                onPressed: () => _showUnblockableInfo(app),
                tooltip: 'Why is this app protected?',
              ),
        onTap: isBlockable
            ? () => _toggleAppSelection(app.packageName, !isSelected)
            : () => _showUnblockableInfo(app),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
        ),
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      ),
    );
  }

  Widget _buildBottomBar() {
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
      decoration: BoxDecoration(
        color: Colors.white,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.1),
            blurRadius: 15,
            offset: const Offset(0, -5),
          ),
        ],
        borderRadius: const BorderRadius.only(
          topLeft: Radius.circular(24),
          topRight: Radius.circular(24),
        ),
      ),
      child: ElevatedButton(
        onPressed: _saveSelections,
        style: ElevatedButton.styleFrom(
          backgroundColor: const Color(0xFF6EC1E4),
          foregroundColor: Colors.white,
          minimumSize: const Size(double.infinity, 56),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          elevation: 8,
          shadowColor: const Color(0xFF6EC1E4).withOpacity(0.3),
          padding: const EdgeInsets.symmetric(vertical: 16),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.save_rounded, size: 20),
            const SizedBox(width: 8),
            Text(
              'SAVE SELECTIONS',
              style: GoogleFonts.playfairDisplay(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                color: Colors.white,
              ),
            ),
          ],
        ),
      ),
    );
  }
}