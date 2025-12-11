import 'package:flutter/material.dart';
import 'package:flutter_advanced_drawer/flutter_advanced_drawer.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:salomon_bottom_bar/salomon_bottom_bar.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:waste_food_manager/about_screen.dart';
import 'package:waste_food_manager/restaurant_screens/make_donation.dart';
import 'package:waste_food_manager/restaurant_screens/restaurant_profile_screen.dart';
import 'package:waste_food_manager/utils/complaints.dart';
import '../auth_services/auth_services.dart';
import '../auth_services/sign_in.dart';
import '../my_components/custom_snackbar.dart';
import '../utils/Notifications.dart';
import '../main.dart';

final supabase = Supabase.instance.client;

class RestaurantDashboard extends StatefulWidget {
  const RestaurantDashboard({super.key});

  @override
  State<RestaurantDashboard> createState() => _RestaurantDashboardState();
}

class _RestaurantDashboardState extends State<RestaurantDashboard> {
  final AuthServices _authServices = AuthServices();
  final _advancedDrawerController = AdvancedDrawerController();

  int _currentIndex = 0;
  bool _hasUnreadNotifications = false;
  late final Stream<List<Map<String, dynamic>>> _notificationsStream;

  final List<Widget> _screens = [
    const RestaurantProfileScreen(),
    const MakeDonation(),
    const Notifications(),
  ];

  @override
  void initState() {
    super.initState();
    isOpenedFromNotification = false;

    _notificationsStream = supabase
        .from('notifications')
        .stream(primaryKey: ['id'])
        .eq('notification_type', 'Notification')
        .order('created_at', ascending: false);
  }

  void _onTab(int index) {
    setState(() {
      _currentIndex = index;
    });
  }

  void _handleMenuButtonPressed() {
    _advancedDrawerController.showDrawer();
  }

  Future<void> _logout() async {
    try {
      await _authServices.signOut();
      if (context.mounted) {
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(builder: (_) => const SignIn()),
        );
      }
    } catch (e) {
      if (context.mounted) {
        showCustomSnackbar(context: context, message: 'Logout failed: $e', isError: true);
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

  Widget _buildRedDot() {
    if (!_hasUnreadNotifications) return const SizedBox.shrink();
    return Positioned(
      right: 1,
      top: 1,
      child: Container(
        width: 13,
        height: 13,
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
            colors: [Color(0xFFFA9110), Color(0xFFFF5E00)],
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
              Container(
                width: 100,
                height: 100,
                margin: const EdgeInsets.only(top: 40, bottom: 30),
                decoration: const BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.white24,
                ),
                child: const Icon(Icons.restaurant_menu, size: 50, color: Colors.white),
              ),
              ListTile(
                leading: const Icon(Icons.home),
                title: const Text('Home' , style: TextStyle(fontWeight: FontWeight.bold),),
                onTap: () {
                  _advancedDrawerController.hideDrawer();
                  _onTab(0);
                },
              ),
              ListTile(
                leading: const Icon(Icons.feedback),
                title: const Text('Add Complaint', style: TextStyle(fontWeight: FontWeight.bold),),
                onTap: () {
                  _advancedDrawerController.hideDrawer();
                  Navigator.push(context, MaterialPageRoute(builder: (_) => const Complaints()));
                },
              ),
              ListTile(
                leading: const Icon(Icons.info),
                title: const Text('About', style: TextStyle(fontWeight: FontWeight.bold),),
                onTap: () {
                  _advancedDrawerController.hideDrawer();
                  Navigator.push(context, MaterialPageRoute(builder: (_) => const AboutScreen()));
                },
              ),
              ListTile(
                leading: const Icon(Icons.logout),
                title: const Text('Logout', style: TextStyle(fontWeight: FontWeight.bold),),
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
                  child: const Text('Food Waste Manager © 2025'),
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
            _currentIndex == 0 ? 'Dashboard' : _currentIndex == 1 ? 'Create Donation' : 'Alerts',
            style: GoogleFonts.poppins(fontSize: 18, fontWeight: FontWeight.w600, color: Colors.black),
          ),
          backgroundColor: Colors.white,
          elevation: 0,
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
                color: Colors.white,
                boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 10, offset: const Offset(0, -2))],
              ),
              child: SalomonBottomBar(
                currentIndex: _currentIndex,
                onTap: _onTab,
                unselectedItemColor: Colors.grey,
                itemShape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
                margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                items: [
                  SalomonBottomBarItem(
                    icon: const Icon(Icons.dashboard_rounded),
                    title: Text("Dashboard", style: GoogleFonts.poppins(fontSize: 11, fontWeight: FontWeight.w500)),
                    selectedColor: const Color(0xFF2196F3),
                  ),
                  SalomonBottomBarItem(
                    icon: const Icon(Icons.add_circle_rounded),
                    title: Text("Donate", style: GoogleFonts.poppins(fontSize: 11, fontWeight: FontWeight.w500)),
                    selectedColor: const Color(0xFFFF9800),
                  ),
                  SalomonBottomBarItem(
                    icon: Stack(
                      children: [
                        const Icon(Icons.notifications_rounded),
                        _buildRedDot(),
                      ],
                    ),
                    title: Text("Alerts", style: GoogleFonts.poppins(fontSize: 11, fontWeight: FontWeight.w500)),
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