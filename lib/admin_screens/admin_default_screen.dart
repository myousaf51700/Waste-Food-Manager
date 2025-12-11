import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:lottie/lottie.dart';
import 'donation_details_screen.dart';
import 'pending_users_screen.dart';

class AdminDefaultScreen extends StatefulWidget {
  const AdminDefaultScreen({super.key});

  @override
  State<AdminDefaultScreen> createState() => _AdminDefaultScreenState();
}

class _AdminDefaultScreenState extends State<AdminDefaultScreen> {
  final SupabaseClient _supabase = Supabase.instance.client;

  int _activeDonors = 0;
  int _totalDonations = 0;
  int _totalNGOs = 0;
  int _pendingApprovals = 0;
  bool _isLoading = true;
  String? _latestPendingUserTime;
  String? _latestCompletedDonationTime;
  String? _latestDonationCreatedTime;

  @override
  void initState() {
    super.initState();
    _fetchDashboardData();
    _fetchRecentActivity();
  }

  Future<void> _fetchDashboardData() async {
    try {
      // Fetch active donors (restaurants)
      final donorsResponse = await _supabase
          .from('user_roles')
          .select('id')
          .eq('role', 'restaurant')
          .eq('permitted', true);

      // Fetch total donations
      final donationsResponse = await _supabase
          .from('donations')
          .select('donation_id');

      // Fetch total NGOs
      final ngosResponse = await _supabase
          .from('user_roles')
          .select('id')
          .eq('role', 'ngo')
          .eq('permitted', true);

      // Fetch pending approvals
      final pendingResponse = await _supabase
          .from('pending_users_view')
          .select('user_id');

      if (mounted) {
        setState(() {
          _activeDonors = donorsResponse.length;
          _totalDonations = donationsResponse.length;
          _totalNGOs = ngosResponse.length;
          _pendingApprovals = pendingResponse.length;
          _isLoading = false;
        });
      }
    } catch (e) {
      debugPrint('Error fetching dashboard data: $e');
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  Future<void> _fetchRecentActivity() async {
    try {
      // Fetch latest pending user registration
      final pendingUserResponse = await _supabase
          .from('pending_users_view')
          .select('created_at')
          .order('created_at', ascending: false)
          .limit(1);

      // Fetch latest completed donation (where status is 'Delivered')
      final completedDonationResponse = await _supabase
          .from('donations')
          .select('updated_at')
          .eq('donation_status', 'Delivered')
          .order('updated_at', ascending: false)
          .limit(1);

      // Fetch latest donation created
      final donationCreatedResponse = await _supabase
          .from('donations')
          .select('created_at')
          .order('created_at', ascending: false)
          .limit(1);

      if (mounted) {
        setState(() {
          if (pendingUserResponse.isNotEmpty) {
            final createdAt = DateTime.parse(
              pendingUserResponse[0]['created_at'],
            ).toLocal();
            _latestPendingUserTime = _getTimeAgo(createdAt);
          } else {
            _latestPendingUserTime = 'No pending registration';
          }

          if (completedDonationResponse.isNotEmpty && completedDonationResponse[0]['updated_at'] != null) {
            final updatedAt = DateTime.parse(
              completedDonationResponse[0]['updated_at'],
            ).toLocal();
            _latestCompletedDonationTime = _getTimeAgo(updatedAt);
          } else {
            _latestCompletedDonationTime = 'No completed donations';
          }

          if (donationCreatedResponse.isNotEmpty) {
            final createdAt = DateTime.parse(
              donationCreatedResponse[0]['created_at'],
            ).toLocal();
            _latestDonationCreatedTime = _getTimeAgo(createdAt);
          } else {
            _latestDonationCreatedTime = 'No donations created';
          }
        });
      }
    } catch (e) {
      debugPrint('Error fetching recent activity: $e');
    }
  }

  String _getTimeAgo(DateTime dateTime) {
    final now = DateTime.now().toLocal();
    final difference = now.difference(dateTime);

    if (difference.inMinutes < 1) {
      return 'Just now';
    } else if (difference.inMinutes < 60) {
      return '${difference.inMinutes} minute${difference.inMinutes == 1 ? '' : 's'} ago';
    } else if (difference.inHours < 24) {
      final hours = difference.inHours;
      final minutes = difference.inMinutes.remainder(60);
      if (minutes == 0) {
        return '${hours} hour${hours == 1 ? '' : 's'} ago';
      } else {
        return '${hours} hour${hours == 1 ? '' : 's'} and ${minutes} minute${minutes == 1 ? '' : 's'} ago';
      }
    } else if (difference.inDays < 30) {
      final days = difference.inDays;
      final hours = difference.inHours.remainder(24);
      if (hours == 0) {
        return '${days} day${days == 1 ? '' : 's'} ago';
      } else {
        return '${days} day${days == 1 ? '' : 's'} and ${hours} hour${hours == 1 ? '' : 's'} ago';
      }
    } else if (difference.inDays < 365) {
      final months = (difference.inDays / 30).floor();
      final days = difference.inDays.remainder(30);
      if (days == 0) {
        return '${months} month${months == 1 ? '' : 's'} ago';
      } else {
        return '${months} month${months == 1 ? '' : 's'} and ${days} day${days == 1 ? '' : 's'} ago';
      }
    } else {
      final years = (difference.inDays / 365).floor();
      final months = ((difference.inDays % 365) / 30).floor();
      if (months == 0) {
        return '${years} year${years == 1 ? '' : 's'} ago';
      } else {
        return '${years} year${years == 1 ? '' : 's'} and ${months} month${months == 1 ? '' : 's'} ago';
      }
    }
  }

  Widget _buildStatCard({
    required String title,
    required int value,
    required IconData icon,
    required Color color,
    required Color backgroundColor,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        height: 120,
        decoration: BoxDecoration(
          color: backgroundColor,
          borderRadius: BorderRadius.circular(20),
          boxShadow: [
            BoxShadow(
              color: color.withOpacity(0.2),
              blurRadius: 15,
              offset: const Offset(0, 5),
            ),
          ],
        ),
        child: Stack(
          children: [
            Positioned(
              right: -10,
              top: -10,
              child: Container(
                width: 80,
                height: 80,
                decoration: BoxDecoration(
                  color: color.withOpacity(0.1),
                  shape: BoxShape.circle,
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: color.withOpacity(0.1),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(icon, color: color, size: 20),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    value.toString(),
                    style: GoogleFonts.poppins(
                      fontSize: 28,
                      fontWeight: FontWeight.w700,
                      color: color,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    title,
                    style: GoogleFonts.poppins(
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                      color: Colors.grey.shade600,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildQuickAction({
    required String title,
    required String subtitle,
    required IconData icon,
    required Color color,
    required VoidCallback onTap,
  }) {
    return Card(
      color: Colors.white,
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
      child: ListTile(
        leading: Container(
          width: 50,
          height: 50,
          decoration: BoxDecoration(
            color: color.withOpacity(0.1),
            shape: BoxShape.circle,
          ),
          child: Icon(icon, color: color),
        ),
        title: Text(
          title,
          style: GoogleFonts.poppins(fontSize: 16, fontWeight: FontWeight.w600),
        ),
        subtitle: Text(
          subtitle,
          style: GoogleFonts.poppins(fontSize: 12, color: Colors.grey.shade600),
        ),
        trailing: Container(
          padding: const EdgeInsets.all(6),
          decoration: BoxDecoration(
            color: color.withOpacity(0.1),
            shape: BoxShape.circle,
          ),
          child: Icon(Icons.arrow_forward_ios_rounded, size: 14, color: color),
        ),
        onTap: onTap,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      ),
    );
  }

  Widget _buildLoadingScreen() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          SizedBox(
            width: 60,
            height: 60,
            child: Lottie.asset(
              'assets/images/loading.json',
              fit: BoxFit.contain,
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return _buildLoadingScreen();
    }

    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      body: RefreshIndicator(
        onRefresh: () async {
          await _fetchDashboardData();
          await _fetchRecentActivity();
        },
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Welcome Section
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFF2196F3), Color(0xFF1976D2)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(20),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.blue.withOpacity(0.3),
                      blurRadius: 20,
                      offset: const Offset(0, 10),
                    ),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Welcome Back,',
                      style: GoogleFonts.poppins(
                        fontSize: 18,
                        fontWeight: FontWeight.w500,
                        color: Colors.white70,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Administrator!',
                      style: GoogleFonts.poppins(
                        fontSize: 24,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Manage your platform efficiently',
                      style: GoogleFonts.poppins(
                        fontSize: 14,
                        color: Colors.white70,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 30),

              // Statistics Grid
              Text(
                'Platform Overview',
                style: GoogleFonts.poppins(
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                  color: const Color(0xFF1A237E),
                ),
              ),
              const SizedBox(height: 16),
              GridView(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 2,
                  crossAxisSpacing: 16,
                  mainAxisSpacing: 16,
                  childAspectRatio: 0.85,
                ),
                children: [
                  _buildStatCard(
                    title: 'Active Donors',
                    value: _activeDonors,
                    icon: Icons.restaurant_rounded,
                    color: const Color(0xFF2196F3),
                    backgroundColor: Colors.white,
                    onTap: () {
                      // Navigate to donors screen
                      DefaultTabController.of(context)?.animateTo(1);
                    },
                  ),
                  _buildStatCard(
                    title: 'Total Donations',
                    value: _totalDonations,
                    icon: Icons.food_bank_rounded,
                    color: const Color(0xFF4CAF50),
                    backgroundColor: Colors.white,
                    onTap: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (context) => const DonationDetailsScreen(),
                        ),
                      );
                    },
                  ),
                  _buildStatCard(
                    title: 'Active NGOs',
                    value: _totalNGOs,
                    icon: Icons.volunteer_activism_rounded,
                    color: const Color(0xFFFF9800),
                    backgroundColor: Colors.white,
                    onTap: () {
                      DefaultTabController.of(context)?.animateTo(2);
                    },
                  ),
                  _buildStatCard(
                    title: 'Pending Approvals',
                    value: _pendingApprovals,
                    icon: Icons.pending_actions_rounded,
                    color: const Color(0xFFF44336),
                    backgroundColor: Colors.white,
                    onTap: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (context) => const PendingUsersScreen(),
                        ),
                      );
                    },
                  ),
                ],
              ),
              const SizedBox(height: 30),

              // Quick Actions
              Text(
                'Quick Actions',
                style: GoogleFonts.poppins(
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                  color: const Color(0xFF1A237E),
                ),
              ),
              const SizedBox(height: 16),
              Column(
                children: [
                  _buildQuickAction(
                    title: 'View Donations',
                    subtitle: 'Monitor all food donations',
                    icon: Icons.food_bank_outlined,
                    color: const Color(0xFF4CAF50),
                    onTap: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (context) => const DonationDetailsScreen(),
                        ),
                      );
                    },
                  ),
                  const SizedBox(height: 12),
                  _buildQuickAction(
                    title: 'Pending Approvals',
                    subtitle: 'Approve or reject user registrations',
                    icon: Icons.person_add_rounded,
                    color: const Color(0xFFF44336),
                    onTap: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (context) => const PendingUsersScreen(),
                        ),
                      );
                    },
                  ),
                ],
              ),
              const SizedBox(height: 40),

              // Recent Activity Section
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(20),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.05),
                      blurRadius: 15,
                      offset: const Offset(0, 5),
                    ),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: const Color(0xFF2196F3).withOpacity(0.1),
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.timeline_rounded,
                            color: Color(0xFF2196F3),
                            size: 20,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Text(
                          'Recent Activity',
                          style: GoogleFonts.poppins(
                            fontSize: 18,
                            fontWeight: FontWeight.w600,
                            color: const Color(0xFF1A237E),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    _buildActivityItem(
                      'New User registration pending',
                      _latestPendingUserTime!,
                      Icons.person_add_rounded,
                      const Color(0xFFFF9800),
                    ),
                    _buildActivityItem(
                      'Food Donation completed',
                      _latestCompletedDonationTime!,
                      Icons.check_circle_rounded,
                      const Color(0xFF4CAF50),
                    ),
                    _buildActivityItem(
                      'Food Donation Created',
                      _latestDonationCreatedTime!,
                      Icons.create_rounded,
                      const Color(0xFF9C27B0),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 40),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildActivityItem(
      String title,
      String time,
      IconData icon,
      Color color,
      ) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: color.withOpacity(0.1),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, size: 18, color: color),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: GoogleFonts.poppins(
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  time,
                  style: GoogleFonts.poppins(
                    fontSize: 12,
                    color: Colors.grey.shade500,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}