import 'dart:async';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:lottie/lottie.dart';
import '../restaurant_screens/donation_chat_screen.dart';

class NgoActiveDonationsBox extends StatefulWidget {
  const NgoActiveDonationsBox({super.key});

  @override
  State<NgoActiveDonationsBox> createState() => _NgoActiveDonationsBoxState();
}

class _NgoActiveDonationsBoxState extends State<NgoActiveDonationsBox> {
  final SupabaseClient _supabase = Supabase.instance.client;
  List<Map<String, dynamic>> _activeDonations = [];
  Map<String, int> _unreadCounts = {}; // donation_id -> unread_count
  bool _isLoading = true;
  Timer? _timer;
  StreamSubscription<List<Map<String, dynamic>>>? _messagesSubscription;

  @override
  void initState() {
    super.initState();
    _loadActiveDonations();
    _setupRealtimeSubscription();

    // Update timers every second
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (mounted) {
        setState(() {});
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _messagesSubscription?.cancel();
    super.dispose();
  }

  void _setupRealtimeSubscription() {
    _messagesSubscription = _supabase
        .from('donation_messages')
        .stream(primaryKey: ['id'])
        .listen((List<Map<String, dynamic>> messages) {
      if (mounted) {
        _updateUnreadCounts();
      }
    });
  }

  Future<void> _updateUnreadCounts() async {
    try {
      final user = _supabase.auth.currentUser;
      if (user == null) return;

      final Map<String, int> newUnreadCounts = {};

      for (final donation in _activeDonations) {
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
            print('Error getting unread count for donation $donationId: $e');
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
      print('Error updating unread counts: $e');
    }
  }

  Future<void> _loadActiveDonations() async {
    try {
      final user = _supabase.auth.currentUser;
      if (user == null) return;

      final response = await _supabase.rpc(
          'get_ngo_active_donations',
          params: {'ngo_user_id': user.id}
      );

      if (mounted) {
        setState(() {
          _activeDonations = (response as List).cast<Map<String, dynamic>>();
          _isLoading = false;
        });
        await _updateUnreadCounts();
      }
    } catch (e) {
      print('Error loading NGO active donations: $e');
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  Duration _getRemainingTime(String expiresAt) {
    try {
      final expires = DateTime.parse(expiresAt).toUtc();
      final now = DateTime.now().toUtc();
      final difference = expires.difference(now);
      return difference.isNegative ? Duration.zero : difference;
    } catch (e) {
      return Duration.zero;
    }
  }

  String formatDuration(Duration d) {
    String twoDigits(int n) => n.toString().padLeft(2, '0');
    return "${twoDigits(d.inHours)}:${twoDigits(d.inMinutes.remainder(60))}:${twoDigits(d.inSeconds.remainder(60))}";
  }

  Widget _buildUnreadBadge(int count) {
    if (count <= 0) return const SizedBox.shrink();

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: Colors.red,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Text(
        count > 99 ? '99+' : count.toString(),
        style: const TextStyle(
          color: Colors.white,
          fontSize: 10,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Active Donations'),
        backgroundColor: Colors.orange,
        foregroundColor: Colors.white,
      ),
      body: _isLoading
          ? Center(
        child: Lottie.asset(
          'assets/images/loading.json',
          width: 100,
          height: 100,
          fit: BoxFit.contain,
        ),
      )
          : _activeDonations.isEmpty
          ? Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 20.0),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                Icons.local_shipping,
                size: 80,
                color: Colors.grey[400],
              ),
              const SizedBox(height: 16),
              Text(
                'No Active Donations',
                style: TextStyle(
                  fontSize: 18,
                  color: Colors.grey[600],
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Your active donations will appear here',
                style: TextStyle(
                  color: Colors.grey[500],
                ),
              ),
            ],
          ),
        ),
      )
          : Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Colors.orange.withOpacity(0.1),
              Colors.orange.withOpacity(0.05),
            ],
          ),
        ),
        child: ListView.builder(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
          itemCount: _activeDonations.length,
          itemBuilder: (context, index) {
            final donation = _activeDonations[index];
            final donationId = donation['donation_id']?.toString();
            final foodName = donation['food_name'] ?? 'Unknown Food';
            final quantity = donation['quantity_kg']?.toString() ?? '0';
            final expiresAt = donation['expires_at']?.toString() ?? '';
            final restaurantName = donation['restaurant_name'] ?? 'Unknown Restaurant';
            final restaurantUserId = donation['restaurant_user_id']?.toString();
            final remainingTime = _getRemainingTime(expiresAt);
            final unreadCount = donationId != null ? _unreadCounts[donationId] ?? 0 : 0;

            return GestureDetector(
              onTap: () async {
                if (donationId == null || restaurantUserId == null) {
                  print('Missing donationId or restaurantUserId');
                  return;
                }

                try {
                  // Mark messages as read when opening chat
                  await _supabase.rpc(
                      'mark_messages_as_read',
                      params: {
                        'p_donation_id': donationId,
                        'p_user_id': _supabase.auth.currentUser!.id
                      }
                  );

                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => DonationChatScreen(
                        donationId: donationId,
                        donationName: foodName,
                        partnerName: restaurantName,
                        partnerUserId: restaurantUserId,
                        userType: 'ngo',
                        quantity: quantity,
                        expiresAt: expiresAt,
                      ),
                    ),
                  ).then((_) {
                    // Refresh unread counts when returning from chat
                    _updateUnreadCounts();
                  });
                } catch (e) {
                  print('Error opening chat: $e');
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text('Error opening chat: $e'),
                      backgroundColor: Colors.red,
                    ),
                  );
                }
              },
              child: Container(
                margin: const EdgeInsets.only(bottom: 12),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.grey.withOpacity(0.2),
                      blurRadius: 8,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                child: Stack(
                  children: [
                    ListTile(
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 12,
                      ),
                      leading: Container(
                        width: 50,
                        height: 50,
                        decoration: BoxDecoration(
                          color: Colors.orange.withOpacity(0.1),
                          borderRadius: BorderRadius.circular(25),
                        ),
                        child: const Icon(
                          Icons.chat,
                          color: Colors.orange,
                          size: 24,
                        ),
                      ),
                      title: Text(
                        foodName,
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 16,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      subtitle: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const SizedBox(height: 4),
                          Text(
                            'Restaurant: $restaurantName',
                            style: const TextStyle(
                              fontSize: 12,
                              color: Colors.grey,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: Colors.orange.withOpacity(0.1),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text(
                                  '$quantity kg',
                                  style: const TextStyle(
                                    color: Colors.orange,
                                    fontSize: 10,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                      trailing: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(
                            formatDuration(remainingTime),
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                              color: remainingTime.inSeconds > 0
                                  ? Colors.orange
                                  : Colors.red,
                              fontFamily: 'Monospace',
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Expires',
                            style: TextStyle(
                              fontSize: 10,
                              color: Colors.grey[500],
                            ),
                          ),
                        ],
                      ),
                    ),
                    // Unread badge positioned at top right
                    if (unreadCount > 0)
                      Positioned(
                        top: 8,
                        right: 8,
                        child: _buildUnreadBadge(unreadCount),
                      ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}