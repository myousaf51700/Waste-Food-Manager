import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_advanced_drawer/flutter_advanced_drawer.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:salomon_bottom_bar/salomon_bottom_bar.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:waste_food_manager/utils/Notifications.dart';
import 'package:waste_food_manager/utils/complaints_box.dart';

import 'admin_default_screen.dart';
import 'admin_profile.dart';
import 'admin_donors_screen.dart';
import 'admin_ngos_screen.dart';
import '../auth_services/auth_services.dart';
import '../auth_services/sign_in.dart';
import '../my_components/custom_snackbar.dart';
import '../main.dart';

final supabase = Supabase.instance.client;

class AdminDashboard extends StatefulWidget {
  const AdminDashboard({super.key});

  @override
  State<AdminDashboard> createState() => _AdminDashboardState();
}

class _AdminDashboardState extends State<AdminDashboard> {
  final AuthServices _authServices = AuthServices();
  final _advancedDrawerController = AdvancedDrawerController();

  int _currentIndex = 0;
  bool _hasUnreadNotifications = false;
  late final Stream<List<Map<String, dynamic>>> _notificationsStream;

  // User data (cached)
  String? _cachedUserName;
  String? _cachedUserEmail;
  String? _cachedProfileUrl;

  final List<Widget> _screens = const [
    AdminDefaultScreen(),
    AdminDonorsScreen(),
    AdminNgosScreen(),
    Notifications(),
  ];

  @override
  void initState() {
    super.initState();
    isOpenedFromNotification = false;
    _loadUserProfile(); // Load & cache user data

    _notificationsStream = supabase
        .from('notifications')
        .stream(primaryKey: ['id'])
        .eq('notification_type', 'Notification')
        .order('created_at', ascending: false);
  }

  // Load user profile from cache first, then Supabase if needed
  Future<void> _loadUserProfile() async {
    final prefs = await SharedPreferences.getInstance();

    // Try cache first
    final cachedName = prefs.getString('admin_cached_name');
    final cachedEmail = prefs.getString('admin_cached_email');
    final cachedProfile = prefs.getString('admin_cached_profile_url');

    if (cachedName != null && cachedEmail != null && cachedProfile != null) {
      setState(() {
        _cachedUserName = cachedName;
        _cachedUserEmail = cachedEmail;
        _cachedProfileUrl = cachedProfile;
      });
      return;
    }

    // Cache miss → fetch from Supabase
    final user = supabase.auth.currentUser;
    if (user == null) return;

    try {
      final response = await supabase
          .from('user_roles')
          .select('user_name, profile_url')
          .eq('user_id', user.id)
          .single();

      final name = response['user_name']?.toString() ?? 'Admin';
      final profileUrl = response['profile_url']?.toString();

      // Cache everything
      await prefs.setString('admin_cached_name', name);
      await prefs.setString('admin_cached_email', user.email ?? '');
      if (profileUrl != null) {
        await prefs.setString('admin_cached_profile_url', profileUrl);
      }

      if (mounted) {
        setState(() {
          _cachedUserName = name;
          _cachedUserEmail = user.email;
          _cachedProfileUrl = profileUrl;
        });
      }
    } catch (e) {
      // Silently fail – fallback to default UI
      if (mounted) {
        setState(() {
          _cachedUserName = user?.email?.split('@').first ?? 'Admin';
          _cachedUserEmail = user?.email;
        });
      }
    }
  }

  Future<void> _checkUnreadNotifications(List<Map<String, dynamic>> notifications) async {
    final prefs = await SharedPreferences.getInstance();
    final readIds = prefs.getStringList('read_notifications') ?? [];
    final hasUnread = notifications.any((n) {
      final id = n['id'].toString();
      return n['is_read'] != true && !readIds.contains(id);
    });
    if (_hasUnreadNotifications != hasUnread) {
      setState(() => _hasUnreadNotifications = hasUnread);
    }
  }

  void _onTab(int index) {
    setState(() => _currentIndex = index);
  }

  void _handleMenuButtonPressed() {
    _advancedDrawerController.showDrawer();
  }

  Future<void> _logout() async {
    try {
      await _authServices.signOut();
      if (context.mounted) {
        Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => const SignIn()));
      }
    } catch (e) {
      showCustomSnackbar(context: context, message: 'Logout failed: $e', isError: true);
    }
  }

  Widget _buildRedDot() {
    if (!_hasUnreadNotifications) return const SizedBox.shrink();
    return Positioned(
      right: 1,
      top: 1,
      child: Container(
        width: 12,
        height: 12,
        decoration: const BoxDecoration(
          color: Colors.blue,
          shape: BoxShape.circle,
        ),
      ),
    );
  }

  @override
  void dispose() {
    _advancedDrawerController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AdvancedDrawer(
      backdrop: Container(
        width: double.infinity,
        height: double.infinity,
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              Color(0xFF42A5F5),
              Color(0xFF1976D2),
            ],
          ),
        ),
      ),
      controller: _advancedDrawerController,
      animationCurve: Curves.easeInOut,
      animationDuration: const Duration(milliseconds: 300),
      animateChildDecoration: true,
      rtlOpening: false,
      disabledGestures: false,
      childDecoration: const BoxDecoration(
        borderRadius: BorderRadius.all(Radius.circular(24)),
      ),
      drawer: SafeArea(
        child: ListTileTheme(
          textColor: Colors.white,
          iconColor: Colors.white,
          child: Column(
            children: [
              // === Beautiful User Profile Section ===
              Container(
                margin: const EdgeInsets.only(top: 50, bottom: 20),
                child: Column(
                  children: [
                    CircleAvatar(
                      radius: 55,
                      backgroundColor: Colors.white24,
                      backgroundImage: _cachedProfileUrl != null
                          ? CachedNetworkImageProvider(_cachedProfileUrl!)
                          : null,
                      child: _cachedProfileUrl == null
                          ? const Icon(Icons.admin_panel_settings, size: 55, color: Colors.white)
                          : null,
                    ),
                    const SizedBox(height: 16),
                    Text(
                      _cachedUserName ?? 'Loading...',
                      style: GoogleFonts.poppins(
                        fontSize: 20,
                        fontWeight: FontWeight.w600,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      _cachedUserEmail ?? '',
                      style: GoogleFonts.poppins(
                        fontSize: 14,
                        color: Colors.white70,
                      ),
                    ),
                  ],
                ),
              ),

              const Divider(color: Colors.white24, height: 40),

              // Menu Items (unchanged)
              ListTile(
                leading: const Icon(Icons.dashboard),
                title: const Text('Dashboard', style: TextStyle(fontWeight: FontWeight.bold)),
                onTap: () {
                  _advancedDrawerController.hideDrawer();
                  _onTab(0);
                },
              ),
              ListTile(
                leading: const Icon(Icons.person),
                title: const Text('Profile', style: TextStyle(fontWeight: FontWeight.bold)),
                onTap: () {
                  _advancedDrawerController.hideDrawer();
                  Navigator.push(context, MaterialPageRoute(builder: (_) => const AdminProfile()));
                },
              ),
              ListTile(
                leading: const Icon(Icons.analytics),
                title: const Text('Complaints', style: TextStyle(fontWeight: FontWeight.bold)),
                onTap: () {
                  _advancedDrawerController.hideDrawer();
                  Navigator.push(context, MaterialPageRoute(builder: (_) => const ComplaintsBox()));
                },
              ),
              ListTile(
                leading: const Icon(Icons.logout),
                title: const Text('Logout', style: TextStyle(fontWeight: FontWeight.bold)),
                onTap: () {
                  _advancedDrawerController.hideDrawer();
                  _logout();
                },
              ),

              const Spacer(),
              DefaultTextStyle(
                style: const TextStyle(fontSize: 12, color: Colors.white70),
                child: Container(
                  margin: const EdgeInsets.symmetric(vertical: 20),
                  child: const Text('Waste Food Manager © 2025'),
                ),
              ),
            ],
          ),
        ),
      ),
      child: Scaffold(
        backgroundColor: Colors.white,
        appBar: AppBar(
          centerTitle: true,
          title: Text(
            ['Admin Dashboard', 'Donors', 'NGOs', 'Alerts'][_currentIndex],
            style: GoogleFonts.poppins(fontSize: 20, fontWeight: FontWeight.w600, color: Colors.black),
          ),
          backgroundColor: Colors.white,
          elevation: 2,
          leading: IconButton(
            onPressed: _handleMenuButtonPressed,
            icon: ValueListenableBuilder<AdvancedDrawerValue>(
              valueListenable: _advancedDrawerController,
              builder: (_, value, __) {
                return AnimatedSwitcher(
                  duration: const Duration(milliseconds: 250),
                  child: Icon(
                    value.visible ? Icons.clear : Icons.menu,
                    key: ValueKey<bool>(value.visible),
                    color: Colors.black,
                  ),
                );
              },
            ),
          ),
        ),
        body: IndexedStack(index: _currentIndex, children: _screens),
        bottomNavigationBar: StreamBuilder<List<Map<String, dynamic>>>(
          stream: _notificationsStream,
          builder: (context, snapshot) {
            if (snapshot.hasData) {
              _checkUnreadNotifications(snapshot.data!);
            }
            return Container(
              decoration: BoxDecoration(
                boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.1), blurRadius: 10, offset: const Offset(0, -2))],
              ),
              child: SalomonBottomBar(
                currentIndex: _currentIndex,
                onTap: _onTab,
                unselectedItemColor: Colors.grey.shade600,
                itemShape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
                margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                items: [
                  SalomonBottomBarItem(
                    icon: const Icon(Icons.dashboard_rounded),
                    title: Text("Dashboard", style: GoogleFonts.poppins(fontSize: 12)),
                    selectedColor: const Color(0xFF2196F3),
                  ),
                  SalomonBottomBarItem(
                    icon: const Icon(Icons.restaurant_rounded),
                    title: Text("Donors", style: GoogleFonts.poppins(fontSize: 12)),
                    selectedColor: const Color(0xFF4CAF50),
                  ),
                  SalomonBottomBarItem(
                    icon: const Icon(Icons.volunteer_activism_rounded),
                    title: Text("NGOs", style: GoogleFonts.poppins(fontSize: 12)),
                    selectedColor: const Color(0xFFFF9800),
                  ),
                  SalomonBottomBarItem(
                    icon: Stack(
                      children: [
                        const Icon(Icons.notifications_rounded),
                        _buildRedDot(),
                      ],
                    ),
                    title: Text("Alerts", style: GoogleFonts.poppins(fontSize: 12)),
                    selectedColor: const Color(0xFFF44336),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}