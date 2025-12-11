// my_boxes.dart
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:lottie/lottie.dart';
import 'package:cached_network_image/cached_network_image.dart';

import '../my_components/custom_snackbar.dart';

class DonationHistoryBox extends StatefulWidget {
  const DonationHistoryBox({super.key});

  @override
  State<DonationHistoryBox> createState() => _DonationHistoryBoxState();
}

class _DonationHistoryBoxState extends State<DonationHistoryBox> {
  final SupabaseClient _supabase = Supabase.instance.client;
  List<Map<String, dynamic>> _donations = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadDonationHistory();
  }

  Future<void> _loadDonationHistory() async {
    try {
      final user = _supabase.auth.currentUser;
      if (user == null) return;

      final donations = await _supabase
          .from('donations')
          .select('*')
          .eq('restaurant_id', user.id)
          .order('created_at', ascending: false);

      // Fetch NGO names for donations that have ngo_id
      final donationsWithNgoNames = await Future.wait(
        donations.map((donation) async {
          final ngoId = donation['ngo_id'];
          String ngoName = '';

          if (ngoId != null && (donation['donation_status']?.toString().toLowerCase().contains('delivered') == true ||
              donation['donation_status']?.toString().toLowerCase().contains('picked up') == true)) {
            try {
              final ngoProfile = await _supabase
                  .from('ngo_profiles')
                  .select('name')
                  .eq('id', ngoId)
                  .maybeSingle();
              ngoName = ngoProfile?['name'] ?? 'Unknown NGO';
            } catch (e) {
              print('Error fetching NGO profile: $e');
              ngoName = 'Unknown NGO';
            }
          }

          return {
            ...donation,
            'ngo_name': ngoName,
          };
        }),
      );

      if (mounted) {
        setState(() {
          _donations = donationsWithNgoNames.cast<Map<String, dynamic>>();
          _isLoading = false;
        });
      }
    } catch (e) {
      print('Error loading donation history: $e');
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  Color _getStatusColor(String status) {
    final statusLower = status.toLowerCase();
    if (statusLower.contains('delivered') || statusLower.contains('picked up')) {
      return Colors.green;
    } else if (statusLower.contains('pending') || statusLower.contains('available')) {
      return Colors.orange;
    } else if (statusLower.contains('expired')) {
      return Colors.red;
    }
    return Colors.grey;
  }

  String _formatDateTime(String dateTimeStr) {
    final dateTime = DateTime.tryParse(dateTimeStr);
    if (dateTime == null) return 'Unknown Date';

    final localTime = dateTime.toLocal();
    final month = _getMonthName(localTime.month);
    final day = localTime.day;
    final year = localTime.year;
    final hour = localTime.hour % 12 == 0 ? 12 : localTime.hour % 12;
    final minute = localTime.minute.toString().padLeft(2, '0');
    final period = localTime.hour < 12 ? 'AM' : 'PM';

    return '$month $day, $year $hour:$minute $period';
  }

  String _getMonthName(int month) {
    const months = [
      'January', 'February', 'March', 'April', 'May', 'June',
      'July', 'August', 'September', 'October', 'November', 'December'
    ];
    return months[month - 1];
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: _isLoading
          ? Center(
        child: Lottie.asset(
          'assets/images/loading.json',
          width: 100,
          height: 100,
          fit: BoxFit.contain,
        ),
      )
          : _donations.isEmpty
          ? Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 20.0),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                Icons.history,
                size: 80,
                color: Colors.grey[400],
              ),
              const SizedBox(height: 16),
              Text(
                'No Donations Yet',
                style: TextStyle(
                  fontSize: 18,
                  color: Colors.grey[600],
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Your donation history will appear here',
                style: TextStyle(
                  color: Colors.grey[500],
                ),
              ),
            ],
          ),
        ),
      )
          : Padding(
            padding: const EdgeInsets.only(top: 25.0),
            child: Container(
                    decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                const Color(0xFFFFA726).withOpacity(0.1),
                const Color(0xFFFF7043).withOpacity(0.05),
              ],
            ),
                    ),
                    child: ListView.builder(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
            itemCount: _donations.length,
            itemBuilder: (context, index) {
              final donation = _donations[index];
              final foodName = donation['food_name'] ?? 'Unknown Food';
              final status = donation['donation_status']?.toString() ?? 'Unknown';
              final createdAt = donation['created_at']?.toString() ?? '';
              final ngoName = donation['ngo_name'] ?? '';

              return GestureDetector(
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => RestaurantDonationDetailBox(
                        donation: donation,
                      ),
                    ),
                  );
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
                  child: ListTile(
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 12,
                    ),
                    leading: Container(
                      width: 50,
                      height: 50,
                      decoration: BoxDecoration(
                        color: _getStatusColor(status).withOpacity(0.1),
                        borderRadius: BorderRadius.circular(25),
                      ),
                      child: Icon(
                        _getStatusIcon(status),
                        color: _getStatusColor(status),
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
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: _getStatusColor(status).withOpacity(0.1),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                status.toUpperCase(),
                                style: TextStyle(
                                  color: _getStatusColor(status),
                                  fontSize: 10,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          ],
                        ),
                        if (ngoName.isNotEmpty &&
                            (status.toLowerCase().contains('delivered') ||
                                status.toLowerCase().contains('picked up'))) ...[
                          const SizedBox(height: 4),
                          Text(
                            'NGO: $ngoName',
                            style: const TextStyle(
                              fontSize: 12,
                              color: Colors.grey,
                            ),
                          ),
                        ],
                      ],
                    ),
                    trailing: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          _formatDateTime(createdAt).split(' ')[0], // Date only
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w500,
                            color: Colors.grey,
                          ),
                        ),
                        Text(
                          _formatDateTime(createdAt).split(' ').sublist(1).join(' '), // Time only
                          style: const TextStyle(
                            fontSize: 11,
                            color: Colors.grey,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
                    ),
                  ),
          ),
    );
  }

  IconData _getStatusIcon(String status) {
    final statusLower = status.toLowerCase();
    if (statusLower.contains('delivered') || statusLower.contains('picked up')) {
      return Icons.check_circle;
    } else if (statusLower.contains('pending') || statusLower.contains('available')) {
      return Icons.access_time;
    } else if (statusLower.contains('expired')) {
      return Icons.error;
    }
    return Icons.help;
  }
}

class PendingDonationBox extends StatefulWidget {
  const PendingDonationBox({super.key});

  @override
  State<PendingDonationBox> createState() => _PendingDonationBoxState();
}

class _PendingDonationBoxState extends State<PendingDonationBox> {
  final SupabaseClient _supabase = Supabase.instance.client;
  List<Map<String, dynamic>> _pendingDonations = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadPendingDonations();
  }

  Future<void> _loadPendingDonations() async {
    try {
      final user = _supabase.auth.currentUser;
      if (user == null) return;

      final pendingDonations = await _supabase
          .from('donations')
          .select('*')
          .eq('restaurant_id', user.id)
          .or('donation_status.ilike.%pending%,donation_status.ilike.%available%')
          .order('created_at', ascending: false);

      if (mounted) {
        setState(() {
          _pendingDonations = pendingDonations.cast<Map<String, dynamic>>();
          _isLoading = false;
        });
      }
    } catch (e) {
      print('Error loading pending donations: $e');
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  Color _getStatusColor(String status) {
    final statusLower = status.toLowerCase();
    if (statusLower.contains('delivered') || statusLower.contains('picked up')) {
      return Colors.green;
    } else if (statusLower.contains('pending') || statusLower.contains('available')) {
      return Colors.orange;
    } else if (statusLower.contains('expired')) {
      return Colors.red;
    }
    return Colors.grey;
  }

  String _formatDateTime(String dateTimeStr) {
    final dateTime = DateTime.tryParse(dateTimeStr);
    if (dateTime == null) return 'Unknown Date';

    final localTime = dateTime.toLocal();
    final month = _getMonthName(localTime.month);
    final day = localTime.day;
    final year = localTime.year;
    final hour = localTime.hour % 12 == 0 ? 12 : localTime.hour % 12;
    final minute = localTime.minute.toString().padLeft(2, '0');
    final period = localTime.hour < 12 ? 'AM' : 'PM';

    return '$month $day, $year $hour:$minute $period';
  }

  String _getMonthName(int month) {
    const months = [
      'January', 'February', 'March', 'April', 'May', 'June',
      'July', 'August', 'September', 'October', 'November', 'December'
    ];
    return months[month - 1];
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: _isLoading
          ? Center(
        child: Lottie.asset(
          'assets/images/loading.json',
          width: 100,
          height: 100,
          fit: BoxFit.contain,
        ),
      )
          : _pendingDonations.isEmpty
          ? Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 20.0),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                Icons.pending_actions,
                size: 80,
                color: Colors.grey[400],
              ),
              const SizedBox(height: 16),
              Text(
                'No Pending Donations',
                style: TextStyle(
                  fontSize: 18,
                  color: Colors.grey[600],
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
        ),
      )
          : Padding(
            padding: const EdgeInsets.only(top: 25.0),
            child: Container(
                    decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                const Color(0xFF26A69A).withOpacity(0.1),
                const Color(0xFF00897B).withOpacity(0.05),
              ],
            ),
                    ),
                    child: ListView.builder(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
            itemCount: _pendingDonations.length,
            itemBuilder: (context, index) {
              final donation = _pendingDonations[index];
              final foodName = donation['food_name'] ?? 'Unknown Food';
              final status = donation['donation_status']?.toString() ?? 'Unknown';
              final createdAt = donation['created_at']?.toString() ?? '';

              return GestureDetector(
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => RestaurantDonationDetailBox(
                        donation: donation,
                        isPending: true,
                        onDelete: _loadPendingDonations,
                      ),
                    ),
                  );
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
                  child: ListTile(
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 12,
                    ),
                    leading: Container(
                      width: 50,
                      height: 50,
                      decoration: BoxDecoration(
                        color: _getStatusColor(status).withOpacity(0.1),
                        borderRadius: BorderRadius.circular(25),
                      ),
                      child: Icon(
                        _getStatusIcon(status),
                        color: _getStatusColor(status),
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
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: _getStatusColor(status).withOpacity(0.1),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                status.toUpperCase(),
                                style: TextStyle(
                                  color: _getStatusColor(status),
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
                          _formatDateTime(createdAt).split(' ')[0],
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w500,
                            color: Colors.grey,
                          ),
                        ),
                        Text(
                          _formatDateTime(createdAt).split(' ').sublist(1).join(' '),
                          style: const TextStyle(
                            fontSize: 11,
                            color: Colors.grey,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
                    ),
                  ),
          ),
    );
  }

  IconData _getStatusIcon(String status) {
    final statusLower = status.toLowerCase();
    if (statusLower.contains('delivered') || statusLower.contains('picked up')) {
      return Icons.check_circle;
    } else if (statusLower.contains('pending') || statusLower.contains('available')) {
      return Icons.access_time;
    } else if (statusLower.contains('expired')) {
      return Icons.error;
    }
    return Icons.help;
  }
}

class DeliveredDonationBox extends StatefulWidget {
  const DeliveredDonationBox({super.key});

  @override
  State<DeliveredDonationBox> createState() => _DeliveredDonationBoxState();
}

class _DeliveredDonationBoxState extends State<DeliveredDonationBox> {
  final SupabaseClient _supabase = Supabase.instance.client;
  List<Map<String, dynamic>> _deliveredDonations = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadDeliveredDonations();
  }

  Future<void> _loadDeliveredDonations() async {
    try {
      final user = _supabase.auth.currentUser;
      if (user == null) return;

      final deliveredDonations = await _supabase
          .from('donations')
          .select('*')
          .eq('restaurant_id', user.id)
          .or('donation_status.ilike.%delivered%')
          .order('created_at', ascending: false);

      // Fetch NGO names for delivered donations
      final donationsWithNgoNames = await Future.wait(
        deliveredDonations.map((donation) async {
          final ngoId = donation['ngo_id'];
          String ngoName = '';

          if (ngoId != null) {
            try {
              final ngoProfile = await _supabase
                  .from('ngo_profiles')
                  .select('name')
                  .eq('id', ngoId)
                  .maybeSingle();
              ngoName = ngoProfile?['name'] ?? 'Unknown NGO';
            } catch (e) {
              print('Error fetching NGO profile: $e');
              ngoName = 'Unknown NGO';
            }
          }

          return {
            ...donation,
            'ngo_name': ngoName,
          };
        }),
      );

      if (mounted) {
        setState(() {
          _deliveredDonations = donationsWithNgoNames.cast<Map<String, dynamic>>();
          _isLoading = false;
        });
      }
    } catch (e) {
      print('Error loading delivered donations: $e');
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  Color _getStatusColor(String status) {
    final statusLower = status.toLowerCase();
    if (statusLower.contains('delivered') || statusLower.contains('picked up')) {
      return Colors.green;
    } else if (statusLower.contains('pending') || statusLower.contains('available')) {
      return Colors.orange;
    } else if (statusLower.contains('expired')) {
      return Colors.red;
    }
    return Colors.grey;
  }

  String _formatDateTime(String dateTimeStr) {
    final dateTime = DateTime.tryParse(dateTimeStr);
    if (dateTime == null) return 'Unknown Date';

    final localTime = dateTime.toLocal();
    final month = _getMonthName(localTime.month);
    final day = localTime.day;
    final year = localTime.year;
    final hour = localTime.hour % 12 == 0 ? 12 : localTime.hour % 12;
    final minute = localTime.minute.toString().padLeft(2, '0');
    final period = localTime.hour < 12 ? 'AM' : 'PM';

    return '$month $day, $year $hour:$minute $period';
  }

  String _getMonthName(int month) {
    const months = [
      'January', 'February', 'March', 'April', 'May', 'June',
      'July', 'August', 'September', 'October', 'November', 'December'
    ];
    return months[month - 1];
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: _isLoading
          ? Center(
        child: Lottie.asset(
          'assets/images/loading.json',
          width: 100,
          height: 100,
          fit: BoxFit.contain,
        ),
      )
          : _deliveredDonations.isEmpty
          ? Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 20.0),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                Icons.check_circle,
                size: 80,
                color: Colors.grey[400],
              ),
              const SizedBox(height: 16),
              Text(
                'No Delivered Donations',
                style: TextStyle(
                  fontSize: 18,
                  color: Colors.grey[600],
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Your delivered donations will appear here',
                style: TextStyle(
                  color: Colors.grey[500],
                ),
              ),
            ],
          ),
        ),
      )
          : Padding(
            padding: const EdgeInsets.only(top: 25.0),
            child: Container(
                    decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                Colors.green.withOpacity(0.1),
                Colors.green.withOpacity(0.05),
              ],
            ),
                    ),
                    child: ListView.builder(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
            itemCount: _deliveredDonations.length,
            itemBuilder: (context, index) {
              final donation = _deliveredDonations[index];
              final foodName = donation['food_name'] ?? 'Unknown Food';
              final status = donation['donation_status']?.toString() ?? 'Unknown';
              final createdAt = donation['created_at']?.toString() ?? '';
              final ngoName = donation['ngo_name'] ?? '';

              return GestureDetector(
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => RestaurantDonationDetailBox(
                        donation: donation,
                      ),
                    ),
                  );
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
                  child: ListTile(
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 12,
                    ),
                    leading: Container(
                      width: 50,
                      height: 50,
                      decoration: BoxDecoration(
                        color: _getStatusColor(status).withOpacity(0.1),
                        borderRadius: BorderRadius.circular(25),
                      ),
                      child: Icon(
                        _getStatusIcon(status),
                        color: _getStatusColor(status),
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
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: _getStatusColor(status).withOpacity(0.1),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                status.toUpperCase(),
                                style: TextStyle(
                                  color: _getStatusColor(status),
                                  fontSize: 10,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          ],
                        ),
                        if (ngoName.isNotEmpty) ...[
                          const SizedBox(height: 4),
                          Text(
                            'NGO: $ngoName',
                            style: const TextStyle(
                              fontSize: 12,
                              color: Colors.grey,
                            ),
                          ),
                        ],
                      ],
                    ),
                    trailing: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          _formatDateTime(createdAt).split(' ')[0],
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w500,
                            color: Colors.grey,
                          ),
                        ),
                        Text(
                          _formatDateTime(createdAt).split(' ').sublist(1).join(' '),
                          style: const TextStyle(
                            fontSize: 11,
                            color: Colors.grey,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
                    ),
                  ),
          ),
    );
  }

  IconData _getStatusIcon(String status) {
    final statusLower = status.toLowerCase();
    if (statusLower.contains('delivered') || statusLower.contains('picked up')) {
      return Icons.check_circle;
    } else if (statusLower.contains('pending') || statusLower.contains('available')) {
      return Icons.access_time;
    } else if (statusLower.contains('expired')) {
      return Icons.error;
    }
    return Icons.help;
  }
}

class RestaurantDonationDetailBox extends StatefulWidget {
  final Map<String, dynamic> donation;
  final bool isPending;
  final VoidCallback? onDelete;

  const RestaurantDonationDetailBox({
    super.key,
    required this.donation,
    this.isPending = false,
    this.onDelete,
  });

  @override
  State<RestaurantDonationDetailBox> createState() => _RestaurantDonationDetailBoxState();
}

class _RestaurantDonationDetailBoxState extends State<RestaurantDonationDetailBox> {
  final SupabaseClient _supabase = Supabase.instance.client;
  bool _isDeleting = false;
  String _ngoName = '';

  @override
  void initState() {
    super.initState();
    _loadNgoName();
  }

  Future<void> _loadNgoName() async {
    final ngoId = widget.donation['ngo_id'];
    if (ngoId != null) {
      try {
        final ngoProfile = await _supabase
            .from('ngo_profiles')
            .select('name')
            .eq('id', ngoId)
            .maybeSingle();
        if (mounted) {
          setState(() {
            _ngoName = ngoProfile?['name'] ?? 'Unknown NGO';
          });
        }
      } catch (e) {
        print('Error fetching NGO profile: $e');
      }
    }
  }

  Future<void> _deleteDonation() async {
    if (_isDeleting) return;

    setState(() {
      _isDeleting = true;
    });

    try {
      final donationId = widget.donation['donation_id'];
      await _supabase
          .from('donations')
          .delete()
          .eq('donation_id', donationId);

      if (mounted) {
        showCustomSnackbar(
          context: context,
          message: 'Donation deleted successfully',
          isError: true,
        );
        widget.onDelete?.call();
        Navigator.pop(context);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to delete donation: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isDeleting = false;
        });
      }
    }
  }

  Color _getStatusColor(String status) {
    final statusLower = status.toLowerCase();
    if (statusLower.contains('delivered') || statusLower.contains('picked up')) {
      return Colors.green;
    } else if (statusLower.contains('pending') || statusLower.contains('available')) {
      return Colors.orange;
    } else if (statusLower.contains('expired')) {
      return Colors.red;
    }
    return Colors.grey;
  }

  String _formatDateTime(String dateTimeStr) {
    final dateTime = DateTime.tryParse(dateTimeStr);
    if (dateTime == null) return 'Unknown Date';

    final localTime = dateTime.toLocal();
    final month = _getMonthName(localTime.month);
    final day = localTime.day;
    final year = localTime.year;
    final hour = localTime.hour % 12 == 0 ? 12 : localTime.hour % 12;
    final minute = localTime.minute.toString().padLeft(2, '0');
    final period = localTime.hour < 12 ? 'AM' : 'PM';

    return '$month $day, $year $hour:$minute $period';
  }

  String _getMonthName(int month) {
    const months = [
      'January', 'February', 'March', 'April', 'May', 'June',
      'July', 'August', 'September', 'October', 'November', 'December'
    ];
    return months[month - 1];
  }

  @override
  Widget build(BuildContext context) {
    final donation = widget.donation;
    final foodName = donation['food_name'] ?? 'Unknown Food';
    final foodDescription = donation['food_description'] ?? 'No description';
    final quantity = donation['quantity_kg']?.toString() ?? '0';
    final createdAt = donation['created_at']?.toString() ?? '';
    final status = donation['donation_status']?.toString() ?? 'Unknown';
    final pickupLocation = donation['pickup_location'] ?? 'No location specified';
    final foodImageUrl = donation['food_image_url'];
    final expiresAt = donation['expires_at']?.toString() ?? '';
    final notes = donation['notes_or_instructions'] ?? '';

    return Scaffold(
      appBar: AppBar(
        title: const Text('Donation Details'),
        backgroundColor: _getStatusColor(status),
        foregroundColor: Colors.white,
      ),
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              _getStatusColor(status).withOpacity(0.1),
              _getStatusColor(status).withOpacity(0.05),
            ],
          ),
        ),
        child: Column(
          children: [
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: Container(
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(16),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.grey.withOpacity(0.3),
                        blurRadius: 12,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Status Badge
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            color: _getStatusColor(status).withOpacity(0.1),
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(
                              color: _getStatusColor(status),
                              width: 1,
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                _getStatusIcon(status),
                                color: _getStatusColor(status),
                                size: 16,
                              ),
                              const SizedBox(width: 8),
                              Text(
                                status.toUpperCase(),
                                style: TextStyle(
                                  color: _getStatusColor(status),
                                  fontWeight: FontWeight.bold,
                                  fontSize: 12,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 20),

                        // Food Image Section
                        if (foodImageUrl != null && foodImageUrl.isNotEmpty) ...[
                          Container(
                            width: double.infinity,
                            height: 200,
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(12),
                              color: Colors.grey[100],
                            ),
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(12),
                              child: CachedNetworkImage(
                                imageUrl: foodImageUrl,
                                fit: BoxFit.cover,
                                placeholder: (context, url) => Container(
                                  color: Colors.grey[200],
                                  child: Center(
                                    child: Lottie.asset(
                                      'assets/images/loading.json',
                                      width: 60,
                                      height: 60,
                                      fit: BoxFit.contain,
                                    ),
                                  ),
                                ),
                                errorWidget: (context, url, error) => Container(
                                  color: Colors.grey[200],
                                  child: const Column(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Icon(
                                        Icons.fastfood,
                                        size: 50,
                                        color: Colors.grey,
                                      ),
                                      SizedBox(height: 8),
                                      Text(
                                        'Food Image',
                                        style: TextStyle(
                                          color: Colors.grey,
                                          fontSize: 12,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 20),
                        ],

                        // Food Name
                        Text(
                          foodName,
                          style: const TextStyle(
                            fontSize: 24,
                            fontWeight: FontWeight.bold,
                            color: Colors.black87,
                          ),
                        ),
                        const SizedBox(height: 16),

                        // Description
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Description:',
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                                color: Colors.grey[700],
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              foodDescription,
                              style: TextStyle(
                                fontSize: 15,
                                color: Colors.grey[800],
                                height: 1.4,
                              ),
                            ),
                            const SizedBox(height: 16),
                          ],
                        ),

                        // Quantity
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: Colors.blue[50],
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Row(
                            children: [
                              Icon(
                                Icons.scale,
                                color: Colors.blue[700],
                                size: 20,
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Quantity',
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: Colors.grey[600],
                                      ),
                                    ),
                                    Text(
                                      '$quantity kg',
                                      style: TextStyle(
                                        fontSize: 18,
                                        fontWeight: FontWeight.bold,
                                        color: Colors.blue[700],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 16),

                        // NGO Details (if delivered/picked up)
                        if (_ngoName.isNotEmpty) ...[
                          Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: Colors.green[50],
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Row(
                              children: [
                                Icon(
                                  Icons.people,
                                  color: Colors.green[700],
                                  size: 20,
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'NGO Organization',
                                        style: TextStyle(
                                          fontSize: 12,
                                          color: Colors.grey[600],
                                        ),
                                      ),
                                      Text(
                                        _ngoName,
                                        style: TextStyle(
                                          fontSize: 16,
                                          fontWeight: FontWeight.bold,
                                          color: Colors.green[700],
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 16),
                        ],

                        // Creation Time
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: Colors.purple[50],
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Row(
                            children: [
                              Icon(
                                Icons.calendar_today,
                                color: Colors.purple[700],
                                size: 20,
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Created On',
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: Colors.grey[600],
                                      ),
                                    ),
                                    Text(
                                      _formatDateTime(createdAt),
                                      style: TextStyle(
                                        fontSize: 14,
                                        fontWeight: FontWeight.w600,
                                        color: Colors.purple[700],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),

                        // Expiration Time (if available)
                        if (expiresAt.isNotEmpty) ...[
                          const SizedBox(height: 16),
                          Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: Colors.orange[50],
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Row(
                              children: [
                                Icon(
                                  Icons.timer,
                                  color: Colors.orange[700],
                                  size: 20,
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'Expires At',
                                        style: TextStyle(
                                          fontSize: 12,
                                          color: Colors.grey[600],
                                        ),
                                      ),
                                      Text(
                                        _formatDateTime(expiresAt),
                                        style: TextStyle(
                                          fontSize: 14,
                                          fontWeight: FontWeight.w600,
                                          color: Colors.orange[700],
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],

                        // Pickup Location
                        const SizedBox(height: 16),
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: Colors.cyan[50],
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Row(
                            children: [
                              Icon(
                                Icons.location_on,
                                color: Colors.cyan[700],
                                size: 20,
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Pickup Location',
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: Colors.grey[600],
                                      ),
                                    ),
                                    Text(
                                      pickupLocation,
                                      style: TextStyle(
                                        fontSize: 14,
                                        fontWeight: FontWeight.w600,
                                        color: Colors.cyan[700],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),

                        // Notes/Instructions
                        if (notes.isNotEmpty) ...[
                          const SizedBox(height: 16),
                          Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: Colors.amber[50],
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Row(
                              children: [
                                Icon(
                                  Icons.note,
                                  color: Colors.amber[700],
                                  size: 20,
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'Notes & Instructions',
                                        style: TextStyle(
                                          fontSize: 12,
                                          color: Colors.grey[600],
                                        ),
                                      ),
                                      Text(
                                        notes,
                                        style: TextStyle(
                                          fontSize: 14,
                                          fontWeight: FontWeight.w600,
                                          color: Colors.amber[700],
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            ),

            // Delete Button (only for pending donations)
            if (widget.isPending) ...[
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: Colors.white,
                  boxShadow: [
                    BoxShadow(
                      color: Colors.grey.withOpacity(0.2),
                      blurRadius: 8,
                      offset: const Offset(0, -2),
                    ),
                  ],
                ),
                child: SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: _isDeleting ? null : _deleteDonation,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.red,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      elevation: 2,
                    ),
                    child: _isDeleting
                        ? const SizedBox(
                      height: 20,
                      width: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                      ),
                    )
                        : const Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.delete, size: 20),
                        SizedBox(width: 8),
                        Text(
                          'Delete Donation',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  IconData _getStatusIcon(String status) {
    final statusLower = status.toLowerCase();
    if (statusLower.contains('delivered') || statusLower.contains('picked up')) {
      return Icons.check_circle;
    } else if (statusLower.contains('pending') || statusLower.contains('available')) {
      return Icons.access_time;
    } else if (statusLower.contains('expired')) {
      return Icons.error;
    }
    return Icons.help;
  }
}