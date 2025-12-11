import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:lottie/lottie.dart';

class DonationDetailsScreen extends StatefulWidget {
  const DonationDetailsScreen({super.key});

  @override
  State<DonationDetailsScreen> createState() => _DonationDetailsScreenState();
}

class _DonationDetailsScreenState extends State<DonationDetailsScreen> {
  final SupabaseClient _supabase = Supabase.instance.client;
  List<Map<String, dynamic>> _donations = [];
  bool _isLoading = true;
  Map<String, dynamic>? _selectedDonation;

  @override
  void initState() {
    super.initState();
    _fetchDonations();
  }

  Future<void> _fetchDonations() async {
    try {
      setState(() => _isLoading = true);

      final donations = await _supabase
          .from('donations')
          .select('*')
          .order('created_at', ascending: false);

      final donationsWithDetails = <Map<String, dynamic>>[];

      for (final donation in donations) {
        final restaurantId = donation['restaurant_id'];

        // Get restaurant profile separately
        final restaurantProfile = await _supabase
            .from('restaurant_profiles')
            .select('*')
            .eq('user_id', restaurantId)
            .maybeSingle();

        donationsWithDetails.add({
          ...donation,
          'restaurant_profiles': restaurantProfile ?? {'display_name': 'Unknown Restaurant'},
        });
      }

      if (mounted) {
        setState(() {
          _donations = donationsWithDetails;
          _isLoading = false;
        });
      }
    } catch (e) {
      debugPrint('Error fetching donations: $e');
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  String _formatDateTime(String dateTime) {
    try {
      final dt = DateTime.parse(dateTime).toLocal();
      return '${dt.day}/${dt.month}/${dt.year} ${dt.hour}:${dt.minute.toString().padLeft(2, '0')}';
    } catch (e) {
      return 'Invalid Date';
    }
  }

  Color _getStatusColor(String status) {
    final statusLower = status.toLowerCase();
    if (statusLower.contains('delivered') || statusLower.contains('completed') || statusLower.contains('picked up')) {
      return Colors.green;
    } else if (statusLower.contains('pending') || statusLower.contains('available')) {
      return Colors.orange;
    } else if (statusLower.contains('cancelled') || statusLower.contains('expired')) {
      return Colors.red;
    } else if (statusLower.contains('accepted')) {
      return Colors.blue;
    }
    return Colors.grey;
  }

  Widget _buildDonationList() {
    if (_isLoading) {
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
            const SizedBox(height: 20),
            Text(
              'Loading Donations...',
              style: GoogleFonts.poppins(
                color: Colors.grey,
                fontSize: 16,
              ),
            ),
          ],
        ),
      );
    }

    if (_donations.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.food_bank_rounded,
              size: 80,
              color: Colors.grey.shade300,
            ),
            const SizedBox(height: 16),
            Text(
              "No Donations Yet",
              style: GoogleFonts.poppins(
                fontSize: 20,
                fontWeight: FontWeight.w600,
                color: Colors.grey.shade600,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              "Donations will appear here once created",
              style: GoogleFonts.poppins(
                fontSize: 14,
                color: Colors.grey.shade500,
              ),
            ),
          ],
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: _donations.length,
      itemBuilder: (context, index) {
        final donation = _donations[index];
        final restaurant = donation['restaurant_profiles'] is Map
            ? donation['restaurant_profiles'] as Map<String, dynamic>
            : {};
        final restaurantName = restaurant['display_name'] ?? 'Unknown Restaurant';

        return Card(
          margin: const EdgeInsets.only(bottom: 15),
          elevation: 6,
          color: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(15),
          ),
          child: ListTile(
            leading: Container(
              width: 50,
              height: 50,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(10),
                color: Colors.blue.shade50,
              ),
              child: donation['food_image_url'] != null && donation['food_image_url'].isNotEmpty
                  ? ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: CachedNetworkImage(
                  imageUrl: donation['food_image_url'],
                  fit: BoxFit.cover,
                  placeholder: (context, url) => Container(
                    color: Colors.grey.shade200,
                    child: const Icon(Icons.food_bank_rounded, color: Colors.grey),
                  ),
                  errorWidget: (context, url, error) => const Icon(Icons.food_bank_rounded),
                ),
              )
                  : const Icon(Icons.food_bank_rounded, color: Colors.blue),
            ),
            title: Text(
              donation['food_name'] ?? 'Unnamed Donation',
              style: GoogleFonts.poppins(
                fontWeight: FontWeight.w600,
                fontSize: 16,
              ),
            ),
            subtitle: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  restaurantName,
                  style: GoogleFonts.poppins(
                    fontSize: 14,
                    color: Colors.grey.shade700,
                  ),
                ),
                const SizedBox(height: 4),
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                      decoration: BoxDecoration(
                        color: _getStatusColor(donation['donation_status'] ?? 'pending'),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        (donation['donation_status'] ?? 'pending').toString().toUpperCase(),
                        style: GoogleFonts.poppins(
                          fontSize: 10,
                          color: Colors.white,
                          fontWeight: FontWeight.w500,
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
                  _formatDateTime(donation['created_at']).split(' ')[0],
                  style: GoogleFonts.poppins(
                    fontSize: 12,
                    color: Colors.grey.shade600,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  '${donation['quantity_kg']?.toString() ?? '0'} kg',
                  style: GoogleFonts.poppins(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: const Color(0xFF4CAF50),
                  ),
                ),
              ],
            ),
            onTap: () {
              setState(() {
                _selectedDonation = donation;
              });
            },
          ),
        );
      },
    );
  }

  Widget _buildDonationDetail() {
    if (_selectedDonation == null) return const SizedBox();

    final donation = _selectedDonation!;
    final restaurant = donation['restaurant_profiles'] is Map
        ? donation['restaurant_profiles'] as Map<String, dynamic>
        : {};
    final restaurantName = restaurant['display_name'] ?? 'Unknown Restaurant';

    return Scaffold(
      appBar: AppBar(
        title: Text(
          'Donation Details',
          style: GoogleFonts.poppins(
            fontWeight: FontWeight.w600,
          ),
        ),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () {
            setState(() {
              _selectedDonation = null;
            });
          },
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Food Image
            if (donation['food_image_url'] != null && donation['food_image_url'].isNotEmpty) ...[
              Container(
                width: double.infinity,
                height: 200,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(15),
                  color: Colors.grey.shade100,
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(15),
                  child: CachedNetworkImage(
                    imageUrl: donation['food_image_url'],
                    fit: BoxFit.cover,
                    placeholder: (context, url) => Container(
                      color: Colors.grey.shade200,
                      child: const Center(child: CircularProgressIndicator()),
                    ),
                    errorWidget: (context, url, error) => const Icon(Icons.food_bank_rounded, size: 60),
                  ),
                ),
              ),
              const SizedBox(height: 20),
            ],

            // Food Name
            Text(
              donation['food_name'] ?? 'Unnamed Donation',
              style: GoogleFonts.poppins(
                fontSize: 24,
                fontWeight: FontWeight.w700,
                color: const Color(0xFF1A237E),
              ),
            ),
            const SizedBox(height: 8),

            // Restaurant Name
            Row(
              children: [
                const Icon(Icons.restaurant_rounded, size: 16, color: Colors.grey),
                const SizedBox(width: 8),
                Text(
                  restaurantName,
                  style: GoogleFonts.poppins(
                    fontSize: 16,
                    color: Colors.grey.shade700,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),

            // Status
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: _getStatusColor(donation['donation_status'] ?? 'pending').withOpacity(0.1),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: _getStatusColor(donation['donation_status'] ?? 'pending'),
                ),
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.info_rounded,
                    color: _getStatusColor(donation['donation_status'] ?? 'pending'),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'Status: ${(donation['donation_status'] ?? 'pending').toString().toUpperCase()}',
                      style: GoogleFonts.poppins(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        color: _getStatusColor(donation['donation_status'] ?? 'pending'),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),

            // Details Grid
            GridView(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                crossAxisSpacing: 12,
                mainAxisSpacing: 12,
                childAspectRatio: 2.5,
              ),
              children: [
                _buildDetailItem(
                  icon: Icons.scale_rounded,
                  title: 'Quantity',
                  value: '${donation['quantity_kg']?.toString() ?? '0'} kg',
                  color: const Color(0xFF4CAF50),
                ),
                _buildDetailItem(
                  icon: Icons.timer_rounded,
                  title: 'Duration',
                  value: '${donation['available_duration_hours']?.toString() ?? '0'} hrs',
                  color: const Color(0xFFFF9800),
                ),
                _buildDetailItem(
                  icon: Icons.calendar_today_rounded,
                  title: 'Created',
                  value: _formatDateTime(donation['created_at']),
                  color: const Color(0xFF2196F3),
                ),
                if (donation['expires_at'] != null)
                  _buildDetailItem(
                    icon: Icons.timer_off_rounded,
                    title: 'Expires',
                    value: _formatDateTime(donation['expires_at']),
                    color: const Color(0xFFF44336),
                  ),
              ],
            ),
            const SizedBox(height: 20),

            // Pickup Location
            if (donation['pickup_location'] != null) ...[
              _buildSection(
                icon: Icons.location_on_rounded,
                title: 'Pickup Location',
                content: donation['pickup_location'],
              ),
              const SizedBox(height: 20),
            ],

            // Food Description
            if (donation['food_description'] != null) ...[
              _buildSection(
                icon: Icons.description_rounded,
                title: 'Description',
                content: donation['food_description'],
              ),
              const SizedBox(height: 20),
            ],

            // Notes & Instructions
            if (donation['notes_or_instructions'] != null) ...[
              _buildSection(
                icon: Icons.note_rounded,
                title: 'Special Instructions',
                content: donation['notes_or_instructions'],
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildDetailItem({
    required IconData icon,
    required String title,
    required String value,
    required Color color,
  }) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color.withOpacity(0.05),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withOpacity(0.2)),
      ),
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
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  title,
                  style: GoogleFonts.poppins(
                    fontSize: 9,
                    color: Colors.grey.shade600,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  value,
                  style: GoogleFonts.poppins(
                    fontSize: 9,
                    fontWeight: FontWeight.w600,
                    color: color,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSection({
    required IconData icon,
    required String title,
    required String content,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 20, color: const Color(0xFF2196F3)),
              const SizedBox(width: 8),
              Text(
                title,
                style: GoogleFonts.poppins(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  color: const Color(0xFF1A237E),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            content,
            style: GoogleFonts.poppins(
              fontSize: 14,
              color: Colors.grey.shade700,
              height: 1.4,
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_selectedDonation != null) {
      return _buildDonationDetail();
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(
          'All Donations',
          style: GoogleFonts.poppins(
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      body: _buildDonationList(),
    );
  }
}