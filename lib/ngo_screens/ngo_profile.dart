import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:liquid_pull_to_refresh/liquid_pull_to_refresh.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'edit_ngo_profile.dart';
import 'ngo_boxes.dart';
import 'ngo_active_donations_box.dart';

class NgoProfile extends StatefulWidget {
  const NgoProfile({super.key});

  @override
  State<NgoProfile> createState() => _NgoProfileState();
}

class _NgoProfileState extends State<NgoProfile> with SingleTickerProviderStateMixin {
  final SupabaseClient _supabase = Supabase.instance.client;
  late SharedPreferences _prefs;

  // Data variables
  String? _userId;
  String? _ngoProfileId;
  int _totalDonations = 0;
  int _availableDonations = 0;
  int _activeDonationsCount = 0;
  String _pickedUpFoodName = 'No active donations';
  Duration _remainingTime = Duration.zero;
  String? _pickedUpExpiresAt;
  String _restaurantName = 'No restaurant';
  String _restaurantAddress = 'No address';
  String _ngoName = 'NGO Name';
  String? _profileImageUrl;
  String? _backgroundImageUrl;
  Map<String, dynamic>? _activeDonation;
  Map<String, int> _unreadCounts = {}; // donation_id -> unread_count

  bool _isLoading = true;
  Timer? _timer;
  late AnimationController _animationController;
  late Animation<double> _scaleAnimation;
  StreamSubscription<List<Map<String, dynamic>>>? _messagesSubscription;

  @override
  void initState() {
    super.initState();

    // Initialize animations
    _animationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 300),
    );
    _scaleAnimation = Tween<double>(begin: 0.95, end: 1.0).animate(
      CurvedAnimation(parent: _animationController, curve: Curves.easeInOut),
    );

    _initializeApp();
    _animationController.forward();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _messagesSubscription?.cancel();
    _animationController.dispose();
    super.dispose();
  }

  Future<void> _initializeApp() async {
    _prefs = await SharedPreferences.getInstance();
    await _loadFromCache();
    _updateDataInBackground();
    _setupRealtimeSubscription();

    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (mounted) {
        setState(() {
          final wasPositive = _remainingTime.inSeconds > 0;
          if (wasPositive) {
            _remainingTime = _remainingTime - const Duration(seconds: 1);
          }
          if (wasPositive && _remainingTime.inSeconds <= 0 && _userId != null) {
            _updateDataInBackground();
          }
        });
      }
    });
  }

  void _setupRealtimeSubscription() {
    _messagesSubscription = _supabase
        .from('donation_messages')
        .stream(primaryKey: ['id'])
        .listen((List<Map<String, dynamic>> messages) {
      if (mounted && _userId != null) {
        _updateUnreadCounts();
      }
    });
  }

  Future<void> _updateUnreadCounts() async {
    try {
      final user = _supabase.auth.currentUser;
      if (user == null) return;

      // Get active donations for this ngo
      final activeDonations = await _supabase.rpc(
          'get_ngo_active_donations',
          params: {'ngo_user_id': user.id}
      );

      final Map<String, int> newUnreadCounts = {};

      for (final donation in activeDonations) {
        final donationId = donation['donation_id']?.toString();
        if (donationId != null) {
          try {
            final unreadCount = await _supabase.rpc(
                'get_unread_message_count',
                params: {
                  'p_donation_id': donationId,
                  'p_user_id': user.id
                }
            );
            newUnreadCounts[donationId] = unreadCount ?? 0;
          } catch (e) {
            newUnreadCounts[donationId] = 0;
          }
        }
      }

      if (mounted) {
        setState(() {
          _unreadCounts = newUnreadCounts;
        });
      }
    } catch (e) {
    }
  }

  Future<void> _loadFromCache() async {
    try {
      _ngoName = _prefs.getString('ngo_name') ?? 'NGO Name';
      final profileImg = _prefs.getString('profile_image_url');
      _profileImageUrl = profileImg != null && profileImg.isNotEmpty ? profileImg : null;
      final backgroundImg = _prefs.getString('background_image_url');
      _backgroundImageUrl = backgroundImg != null && backgroundImg.isNotEmpty ? backgroundImg : null;

      _totalDonations = _prefs.getInt('total_donations') ?? 0;
      _availableDonations = _prefs.getInt('available_donations') ?? 0;
      _activeDonationsCount = _prefs.getInt('active_donations_count') ?? 0;
      _pickedUpFoodName = _prefs.getString('picked_up_food_name') ?? 'No active donations';

      final pickedUpExpiresStr = _prefs.getString('picked_up_expires_at');
      _pickedUpExpiresAt = pickedUpExpiresStr != null && pickedUpExpiresStr.isNotEmpty ? pickedUpExpiresStr : null;

      _restaurantName = _prefs.getString('restaurant_name') ?? 'No restaurant';
      _restaurantAddress = _prefs.getString('restaurant_address') ?? 'No address';

      // Load unread counts from cache
      final unreadCountsJson = _prefs.getString('ngo_unread_counts');
      if (unreadCountsJson != null) {
        final Map<String, dynamic> unreadMap = Map<String, dynamic>.from(json.decode(unreadCountsJson));
        _unreadCounts = unreadMap.map((key, value) => MapEntry(key, value as int));
      }

      if (_pickedUpExpiresAt != null && _pickedUpFoodName != 'No active donations') {
        try {
          final expiresAt = DateTime.parse(_pickedUpExpiresAt!).toUtc();
          final now = DateTime.now().toUtc();
          final diff = expiresAt.difference(now);
          _remainingTime = diff.isNegative ? Duration.zero : diff;
        } catch (e) {
          _remainingTime = Duration.zero;
        }
      } else {
        _remainingTime = Duration.zero;
      }

      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    } catch (e) {
      print('Error loading from cache: $e');
      await _updateData();
    }
  }

  Future<void> _updateDataInBackground() async {
    try {
      await _updateData();
      await _updateUnreadCounts();
    } catch (e) {
      print('Background update error: $e');
    }
  }

  Future<void> _saveToCache() async {
    try {
      await _prefs.setString('ngo_name', _ngoName);
      await _prefs.setString('profile_image_url', _profileImageUrl ?? '');
      await _prefs.setString('background_image_url', _backgroundImageUrl ?? '');
      await _prefs.setInt('total_donations', _totalDonations);
      await _prefs.setInt('available_donations', _availableDonations);
      await _prefs.setInt('active_donations_count', _activeDonationsCount);
      await _prefs.setString('picked_up_food_name', _pickedUpFoodName);
      await _prefs.setString('picked_up_expires_at', _pickedUpExpiresAt ?? '');
      await _prefs.setString('restaurant_name', _restaurantName);
      await _prefs.setString('restaurant_address', _restaurantAddress);
      await _prefs.setString('ngo_unread_counts', json.encode(_unreadCounts));
      await _prefs.setInt('cache_timestamp', DateTime.now().millisecondsSinceEpoch);
    } catch (e) {
      print('Error saving to cache: $e');
    }
  }

  Future<void> _updateData() async {
    try {
      final user = _supabase.auth.currentUser;
      if (user == null) return;

      _userId ??= user.id;

      // Get NGO profile and ID
      final ngoProfile = await _supabase
          .from('ngo_profiles')
          .select()
          .eq('user_id', user.id)
          .single();

      final String ngoName = ngoProfile['name'] ?? 'NGO Name';
      _ngoProfileId = ngoProfile['id'];

      // Get user profile for images
      final userProfile = await _supabase
          .from('user_profiles')
          .select()
          .eq('user_id', user.id)
          .maybeSingle();

      final String? profileImageUrl = userProfile?['profile_pic_url'];
      final String? backgroundImageUrl = userProfile?['background_pic_url'];

      // Fetch donations data for this NGO using ngo_profiles.id
      final donations = await _supabase
          .from('donations')
          .select('*')
          .eq('ngo_id', _ngoProfileId!)
          .order('created_at', ascending: false);

      // Calculate total donations
      int total = donations.length;

      // Calculate active donations (Picked Up status)
      int activeCount = donations.where((donation) {
        final status = donation['donation_status']?.toString() ?? '';
        return status == 'Picked Up';
      }).length;

      // Calculate available donations from all donations (not assigned to any NGO)
      final allAvailableDonations = await _supabase
          .from('donations')
          .select('*')
          .or('donation_status.ilike.%pending%,donation_status.ilike.%available%')
          .filter('ngo_id', 'is', null);

      int available = allAvailableDonations.length;

      // Find latest picked up donation that hasn't expired
      final pickedUpDonations = donations.where((donation) {
        final status = donation['donation_status']?.toString() ?? '';
        return (status == 'Picked Up') && donation['expires_at'] != null;
      }).toList();

      Duration remainingTime = Duration.zero;
      String pickedUpFoodName = 'No active donations';
      String? pickedUpExpiresAt;
      String restaurantName = 'No restaurant';
      String restaurantAddress = 'No address';
      Map<String, dynamic>? activeDonation;

      if (pickedUpDonations.isNotEmpty) {
        final latestPicked = pickedUpDonations.first;
        activeDonation = latestPicked;
        final expiresAt = DateTime.parse(latestPicked['expires_at']);
        final now = DateTime.now().toUtc();
        remainingTime = expiresAt.isAfter(now) ? expiresAt.difference(now) : Duration.zero;
        pickedUpFoodName = latestPicked['food_name'] ?? 'Unknown Food';
        pickedUpExpiresAt = latestPicked['expires_at'];

        // Get restaurant details
        final restaurantId = latestPicked['restaurant_id'];
        if (restaurantId != null) {
          try {
            final restaurantProfile = await _supabase
                .from('restaurant_profiles')
                .select('display_name, address')
                .eq('user_id', restaurantId)
                .maybeSingle();
            restaurantName = restaurantProfile?['display_name'] ?? 'Unknown Restaurant';
            restaurantAddress = restaurantProfile?['address'] ?? 'No address';
          } catch (e) {
            print('Error fetching restaurant profile: $e');
            restaurantName = 'Unknown Restaurant';
            restaurantAddress = 'No address';
          }
        }
      }

      if (mounted) {
        setState(() {
          _ngoName = ngoName;
          _profileImageUrl = profileImageUrl;
          _backgroundImageUrl = backgroundImageUrl;
          _totalDonations = total;
          _availableDonations = available;
          _activeDonationsCount = activeCount;
          _pickedUpFoodName = pickedUpFoodName;
          _remainingTime = remainingTime;
          _pickedUpExpiresAt = pickedUpExpiresAt;
          _restaurantName = restaurantName;
          _restaurantAddress = restaurantAddress;
          _activeDonation = activeDonation;
        });
      }

      await _saveToCache();

    } catch (e) {
      print('Error updating data: $e');
    }
  }

  String formatDuration(Duration d) {
    String twoDigits(int n) => n.toString().padLeft(2, '0');
    return "${twoDigits(d.inHours)}:${twoDigits(d.inMinutes.remainder(60))}:${twoDigits(d.inSeconds.remainder(60))}";
  }

  Future<void> _handleRefresh() async {
    await _updateData();
    await _updateUnreadCounts();
  }

  ImageProvider _getBackgroundImage() {
    if (_backgroundImageUrl != null && _backgroundImageUrl!.isNotEmpty) {
      return CachedNetworkImageProvider(_backgroundImageUrl!);
    }
    return const AssetImage('assets/images/ngo_back.jpg');
  }

  ImageProvider _getLogoImage() {
    if (_profileImageUrl != null && _profileImageUrl!.isNotEmpty) {
      return CachedNetworkImageProvider(_profileImageUrl!);
    }
    return const AssetImage('assets/images/ngo_logo.png');
  }

  Widget _buildStatCard({
    required String title,
    required int count,
    required IconData icon,
    required Color color,
    required VoidCallback onTap,
    int? badgeCount, // Add badge count for unread messages
  }) {
    return AnimatedBuilder(
      animation: _scaleAnimation,
      builder: (context, child) {
        return Transform.scale(
          scale: _scaleAnimation.value,
          child: child,
        );
      },
      child: MouseRegion(
        onEnter: (_) => _animationController.reverse(),
        onExit: (_) => _animationController.forward(),
        child: GestureDetector(
          onTap: onTap,
          child: Container(
            height: 140,
            margin: const EdgeInsets.symmetric(horizontal: 8),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(20),
              gradient: LinearGradient(
                colors: [
                  color.withOpacity(0.9),
                  color.withOpacity(0.7),
                ],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              boxShadow: [
                BoxShadow(
                  color: color.withOpacity(0.3),
                  blurRadius: 15,
                  offset: const Offset(0, 8),
                ),
                BoxShadow(
                  color: Colors.black.withOpacity(0.1),
                  blurRadius: 5,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: Stack(
              children: [
                // Badge for unread messages
                if (badgeCount != null && badgeCount > 0)
                  Positioned(
                    top: 12,
                    right: 12,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(
                        color: Colors.yellow,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        badgeCount > 99 ? '99+' : badgeCount.toString(),
                        style: const TextStyle(
                          color: Colors.black,
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ),
                // Background pattern
                Positioned(
                  right: -20,
                  top: -20,
                  child: Container(
                    width: 100,
                    height: 100,
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.1),
                      shape: BoxShape.circle,
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: Colors.white.withOpacity(0.2),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Icon(icon, color: Colors.white, size: 24),
                      ),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            count.toString(),
                            style: const TextStyle(
                              fontSize: 28,
                              fontWeight: FontWeight.bold,
                              color: Colors.white,
                              fontFamily: 'Monospace',
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            title,
                            style: TextStyle(
                              fontSize: 14,
                              color: Colors.white.withOpacity(0.9),
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // Calculate total unread count for active donations
  int get _totalUnreadCount {
    return _unreadCounts.values.fold(0, (sum, count) => sum + count);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      body: _isLoading
          ? _buildLoadingScreen()
          : LiquidPullToRefresh(
        onRefresh: _handleRefresh,
        showChildOpacityTransition: false,
        color: const Color(0xFF2196F3),
        backgroundColor: Colors.white,
        child: CustomScrollView(
          slivers: [
            // Header Section
            SliverAppBar(
              expandedHeight: 250,
              flexibleSpace: FlexibleSpaceBar(
                background: _buildHeaderSection(),
              ),
              backgroundColor: Colors.transparent,
              elevation: 0,
              automaticallyImplyLeading: false,
            ),

            // Content Section
            SliverToBoxAdapter(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // NGO Name
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 24),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SizedBox(height: 10,),
                        Text(
                          _ngoName,
                          style: const TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF1A237E),
                            letterSpacing: -0.5,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          "Food Rescue Organization",
                          style: TextStyle(
                            fontSize: 11,
                            color: Colors.grey.shade600,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 32),

                  // Statistics Cards
                  SizedBox(
                    height: 160,
                    child: ListView(
                      scrollDirection: Axis.horizontal,
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      children: [
                        _buildStatCard(
                          title: "Total Donations",
                          count: _totalDonations,
                          icon: Icons.history,
                          color: const Color(0xFF4CAF50),
                          onTap: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (context) => const NgoDonationHistoryBox(),
                              ),
                            );
                          },
                        ),
                        const SizedBox(width: 10),
                        _buildStatCard(
                          title: "Active Donations",
                          count: _activeDonationsCount,
                          icon: Icons.chat,
                          color: const Color(0xFFFF5722),
                          onTap: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (context) => const NgoActiveDonationsBox(),
                              ),
                            );
                          },
                          badgeCount: _totalUnreadCount, // Show total unread count
                        ),
                        const SizedBox(width: 10),
                        _buildStatCard(
                          title: "Available Now",
                          count: _availableDonations,
                          icon: Icons.pending_actions,
                          color: const Color(0xFF2196F3),
                          onTap: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (context) => const NgoAvailableDonationsBox(),
                              ),
                            );
                          },
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 24),

                  // Active Donation Section
                  const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 24),
                    child: Text(
                      "Current Mission",
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF1A237E),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  _buildActiveDonationCard(),
                  const SizedBox(height: 40),
                ],
              ),
            ),
          ],
        ),
      ),
      floatingActionButton: SizedBox(
        width: 60,
        height: 60,
        child: FloatingActionButton(
          onPressed: () {
            Navigator.of(context).push(
              MaterialPageRoute(
                builder: (context) => const EditNgoProfile(),
              ),
            ).then((_) => _updateData());
          },
          backgroundColor: const Color(0xFF858C8C),
          foregroundColor: Colors.white,
          elevation: 8,
          shape: const CircleBorder(),
          child: const Icon(Icons.edit, size: 24),
        ),
      )

    );
  }

  // ... (keep the rest of the methods like _buildHeaderSection, _buildActiveDonationCard, _buildLoadingScreen unchanged)
  // These methods remain the same as in your original code
  Widget _buildActiveDonationCard() {
    final hasActiveDonation = _activeDonation != null;
    final isTimeCritical = _remainingTime.inHours < 1 && _remainingTime.inSeconds > 0;

    return AnimatedContainer(
      duration: const Duration(milliseconds: 300),
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        gradient: hasActiveDonation
            ? LinearGradient(
          colors: isTimeCritical
              ? [const Color(0xFFFF6B6B), const Color(0xFFFF8E8E)]
              : [const Color(0xFFFFA726), const Color(0xFFFFB74D)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        )
            : LinearGradient(
          colors: [Colors.grey.shade400, Colors.grey.shade600],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        boxShadow: [
          BoxShadow(
            color: (hasActiveDonation
                ? (isTimeCritical ? Colors.red : Colors.orange)
                : Colors.grey).withOpacity(0.4),
            blurRadius: 15,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: hasActiveDonation
              ? () {
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (context) => ActiveDonationDetailBox(
                  donation: _activeDonation!,
                  onStatusUpdate: _updateData,
                ),
              ),
            );
          }
              : null,
          borderRadius: BorderRadius.circular(24),
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: Colors.white.withOpacity(0.2),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Icon(
                            hasActiveDonation ? Icons.local_shipping : Icons.inventory_2,
                            color: Colors.white,
                            size: 20,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Text(
                          "Active Donation",
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                            letterSpacing: 0.5,
                          ),
                        ),
                      ],
                    ),
                    if (hasActiveDonation)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                        decoration: BoxDecoration(
                          color: Colors.white.withOpacity(0.2),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          isTimeCritical ? "URGENT" : "ACTIVE",
                          style: const TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                            letterSpacing: 1,
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 20),
                if (hasActiveDonation) ...[
                  // Progress bar for time remaining
                  Container(
                    height: 6,
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.2),
                      borderRadius: BorderRadius.circular(3),
                    ),
                    child: Stack(
                      children: [
                        LayoutBuilder(
                          builder: (context, constraints) {
                            final totalSeconds = (_pickedUpExpiresAt != null
                                ? DateTime.parse(_pickedUpExpiresAt!).difference(DateTime.now()).inSeconds
                                : 0);
                            final maxSeconds = totalSeconds + _remainingTime.inSeconds;
                            final progress = maxSeconds > 0 ? (totalSeconds - _remainingTime.inSeconds) / maxSeconds : 0;

                            return AnimatedContainer(
                              duration: const Duration(seconds: 1),
                              width: constraints.maxWidth * progress.clamp(0.0, 1.0),
                              decoration: BoxDecoration(
                                gradient: LinearGradient(
                                  colors: isTimeCritical
                                      ? [Colors.white, Colors.white.withOpacity(0.8)]
                                      : [Colors.white, Colors.white.withOpacity(0.8)],
                                ),
                                borderRadius: BorderRadius.circular(3),
                              ),
                            );
                          },
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  Center(
                    child: Text(
                      _remainingTime.inSeconds > 0
                          ? formatDuration(_remainingTime)
                          : "TIME'S UP",
                      style: TextStyle(
                        fontSize: 28,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                        fontFamily: 'Monospace',
                        letterSpacing: 2,
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Column(
                    children: [
                      Text(
                        _pickedUpFoodName,
                        style: const TextStyle(
                          fontSize: 16,
                          color: Colors.white,
                          fontWeight: FontWeight.w600,
                        ),
                        textAlign: TextAlign.center,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        _restaurantName,
                        style: TextStyle(
                          fontSize: 14,
                          color: Colors.white.withOpacity(0.9),
                        ),
                        textAlign: TextAlign.center,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 8),
                      const Text(
                        "Tap to view details →",
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 12,
                          fontStyle: FontStyle.italic,
                        ),
                        textAlign: TextAlign.center,
                      ),
                    ],
                  ),
                ] else ...[
                  const Icon(
                    Icons.inventory_2,
                    size: 48,
                    color: Colors.white,
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    "No Active Donations",
                    style: TextStyle(
                      fontSize: 16,
                      color: Colors.white,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildHeaderSection() {
    return Stack(
      children: [
        // Background Image with Gradient
        Container(
          width: double.infinity,
          decoration: BoxDecoration(
            image: DecorationImage(
              image: _getBackgroundImage(),
              fit: BoxFit.cover,
            ),
          ),
          child: Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Colors.black.withOpacity(0.6),
                  Colors.black.withOpacity(0.3),
                  Colors.transparent,
                ],
              ),
            ),
          ),
        ),

        // Profile Avatar
        Positioned(
          left: 24,
          bottom: 20,
          child: Container(
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: Colors.white, width: 4),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.3),
                  blurRadius: 12,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: CircleAvatar(
              radius: 40,
              backgroundColor: Colors.grey.shade200,
              backgroundImage: _getLogoImage(),
            ),
          ),
        ),

        // Decorative Elements
        Positioned(
          top: 60,
          right: 30,
          child: Container(
            width: 80,
            height: 80,
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.1),
              shape: BoxShape.circle,
            ),
          ),
        ),
        Positioned(
          top: 100,
          left: 40,
          child: Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.1),
              shape: BoxShape.circle,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildLoadingScreen() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: 80,
            height: 80,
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
                  blurRadius: 10,
                  offset: const Offset(0, 5),
                ),
              ],
            ),
            child: const Icon(
              Icons.food_bank,
              color: Colors.white,
              size: 40,
            ),
          ),
          const SizedBox(height: 24),
          const Text(
            'Loading Profile...',
            style: TextStyle(
              color: Colors.grey,
              fontSize: 18,
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(height: 16),
          SizedBox(
            width: 200,
            child: LinearProgressIndicator(
              backgroundColor: Colors.grey.shade200,
              valueColor: const AlwaysStoppedAnimation<Color>(Color(0xFF2196F3)),
              borderRadius: BorderRadius.circular(10),
            ),
          ),
        ],
      ),
    );
  }
}