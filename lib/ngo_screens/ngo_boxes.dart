import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart'; // Added for Clipboard
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:lottie/lottie.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:geolocator/geolocator.dart';

import '../my_components/custom_snackbar.dart';

class NgoDonationHistoryBox extends StatefulWidget {
  const NgoDonationHistoryBox({super.key});

  @override
  State<NgoDonationHistoryBox> createState() => _NgoDonationHistoryBoxState();
}

class _NgoDonationHistoryBoxState extends State<NgoDonationHistoryBox> {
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

      // Get NGO profile ID first
      final ngoProfile = await _supabase
          .from('ngo_profiles')
          .select('id')
          .eq('user_id', user.id)
          .single();

      final ngoProfileId = ngoProfile['id'];

      final donations = await _supabase
          .from('donations')
          .select('*')
          .eq('ngo_id', ngoProfileId)
          .order('created_at', ascending: false);

      // Fetch restaurant details for donations
      final donationsWithRestaurantDetails = await Future.wait(
        donations.map((donation) async {
          final restaurantId = donation['restaurant_id'];
          String restaurantName = 'Unknown Restaurant';
          String restaurantAddress = 'No address';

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
            }
          }

          return {
            ...donation,
            'restaurant_name': restaurantName,
            'restaurant_address': restaurantAddress,
          };
        }),
      );

      if (mounted) {
        setState(() {
          _donations = donationsWithRestaurantDetails.cast<Map<String, dynamic>>();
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
    if (statusLower.contains('delivered')) {
      return Colors.green;
    } else if (statusLower.contains('picked up')) {
      return Colors.orange;
    } else if (statusLower.contains('pending') || statusLower.contains('available')) {
      return Colors.blue;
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
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'
    ];
    return months[month - 1];
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Donation History'),
        backgroundColor: Colors.green,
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
          : Container(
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
          itemCount: _donations.length,
          itemBuilder: (context, index) {
            final donation = _donations[index];
            final foodName = donation['food_name'] ?? 'Unknown Food';
            final status = donation['donation_status']?.toString() ?? 'Unknown';
            final createdAt = donation['created_at']?.toString() ?? '';
            final restaurantName = donation['restaurant_name'] ?? '';

            return GestureDetector(
              onTap: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => DonationHistoryDetailBox(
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
                      if (restaurantName.isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Text(
                          'Restaurant: $restaurantName',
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
    );
  }

  IconData _getStatusIcon(String status) {
    final statusLower = status.toLowerCase();
    if (statusLower.contains('delivered')) {
      return Icons.check_circle;
    } else if (statusLower.contains('picked up')) {
      return Icons.local_shipping;
    } else if (statusLower.contains('pending') || statusLower.contains('available')) {
      return Icons.access_time;
    } else if (statusLower.contains('expired')) {
      return Icons.error;
    }
    return Icons.help;
  }
}

class DonationHistoryDetailBox extends StatefulWidget {
  final Map<String, dynamic> donation;

  const DonationHistoryDetailBox({
    super.key,
    required this.donation,
  });

  @override
  State<DonationHistoryDetailBox> createState() =>
      _DonationHistoryDetailBoxState();
}

class _DonationHistoryDetailBoxState extends State<DonationHistoryDetailBox> {
  final SupabaseClient _supabase = Supabase.instance.client;
  bool _isOpeningMaps = false;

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
      'January',
      'February',
      'March',
      'April',
      'May',
      'June',
      'July',
      'August',
      'September',
      'October',
      'November',
      'December'
    ];
    return months[month - 1];
  }

  Color _getStatusColor(String status) {
    final statusLower = status.toLowerCase();
    if (statusLower.contains('delivered')) {
      return Colors.green;
    } else if (statusLower.contains('picked up')) {
      return Colors.orange;
    } else if (statusLower.contains('pending') ||
        statusLower.contains('available')) {
      return Colors.blue;
    } else if (statusLower.contains('expired')) {
      return Colors.red;
    }
    return Colors.grey;
  }

  Future<void> _openMaps() async {
    final latitude = widget.donation['latitude'];
    final longitude = widget.donation['longitude'];

    if (latitude == null || longitude == null) {
      showCustomSnackbar(
        context: context,
        message: 'Location coordinates not available',
        isError: true,
      );
      return;
    }

    // Check location permission first
    bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      showCustomSnackbar(
        context: context,
        message: 'Please enable location services on your device',
        isError: true,
      );
      return;
    }

    LocationPermission permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied) {
        showCustomSnackbar(
          context: context,
          message: 'Location permissions are required to open maps',
          isError: true,
        );
        return;
      }
    }

    if (permission == LocationPermission.deniedForever) {
      showCustomSnackbar(
        context: context,
        message:
        'Location permissions are permanently denied. Please enable them in settings',
        isError: true,
      );
      return;
    }

    setState(() {
      _isOpeningMaps = true;
    });

    try {
      // Try multiple URL formats for better compatibility
      final urls = [
        // Try Google Maps web URL first (most compatible)
        'https://maps.google.com/?q=$latitude,$longitude',
        // Try Google Maps app URL
        'comgooglemaps://?q=$latitude,$longitude&center=$latitude,$longitude&zoom=15',
        // Try standard Google Maps URL
        'https://www.google.com/maps/search/?api=1&query=$latitude,$longitude',
        // Try with labels for better recognition
        'https://www.google.com/maps?q=$latitude,$longitude',
        // Try geo: protocol for opening in any maps app
        'geo:$latitude,$longitude?q=$latitude,$longitude',
        // Try Apple Maps URL for iOS devices
        'https://maps.apple.com/?q=$latitude,$longitude',
      ];

      bool launched = false;

      for (final url in urls) {
        try {
          if (await canLaunchUrl(Uri.parse(url))) {
            await launchUrl(
              Uri.parse(url),
              mode: LaunchMode.externalApplication,
            );
            launched = true;
            break;
          }
        } catch (e) {
          print('Failed to launch URL: $url - $e');
          continue;
        }
      }

      if (!launched) {
        // If all URLs fail, show a dialog with options
        await _showMapAppChooserDialog(latitude, longitude);
      }
    } catch (e) {
      print('Error opening maps: $e');
      // Try one more fallback
      await _showMapAppChooserDialog(latitude, longitude);
    } finally {
      if (mounted) {
        setState(() {
          _isOpeningMaps = false;
        });
      }
    }
  }
  Future<void> _showMapAppChooserDialog(
      double latitude, double longitude) async {
    return showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
        ),
        backgroundColor: Colors.white,
        elevation: 10,
        title: Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: Colors.blue[50],
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(
            children: [
              Icon(
                Icons.map,
                color: Colors.blue[700],
                size: 24,
              ),
              const SizedBox(width: 12),
              const Text(
                'Location Options',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 18,
                  color: Colors.blueGrey,
                ),
              ),
            ],
          ),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Choose how to use the location coordinates:',
              style: TextStyle(
                fontSize: 14,
                color: Colors.grey,
              ),
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.grey[50],
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: Colors.grey),
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.gps_fixed,
                    color: Colors.green[700],
                    size: 18,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Coordinates',
                          style: TextStyle(
                            fontSize: 12,
                            color: Colors.grey,
                          ),
                        ),
                        Text(
                          '$latitude, $longitude',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: Colors.green[700],
                            fontFamily: 'Monospace',
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            style: TextButton.styleFrom(
              foregroundColor: Colors.grey[600],
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            ),
            child: const Text('Cancel'),
          ),
          ElevatedButton.icon(
            onPressed: () {
              Navigator.pop(context);
              _copyCoordinatesToClipboard(latitude, longitude);
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.green,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              elevation: 2,
            ),
            icon: const Icon(Icons.copy, size: 18),
            label: const Text('Copy Coordinates'),
          ),
        ],
      ),
    );
  }


  Future<void> _openGoogleMapsWeb(double latitude, double longitude) async {
    try {
      final webUrl = 'https://maps.google.com/maps?q=$latitude,$longitude&z=15';
      if (await canLaunchUrl(Uri.parse(webUrl))) {
        await launchUrl(
          Uri.parse(webUrl),
          mode: LaunchMode.externalApplication,
        );
      } else {
        showCustomSnackbar(
          context: context,
          message: 'Cannot open web browser',
          isError: true,
        );
      }
    } catch (e) {
      showCustomSnackbar(
        context: context,
        message: 'Failed to open maps: $e',
        isError: true,
      );
    }
  }

  void _copyCoordinatesToClipboard(double latitude, double longitude) {
    final coordinates = 'Latitude: $latitude, Longitude: $longitude';
    Clipboard.setData(ClipboardData(text: coordinates));
    showCustomSnackbar(
      context: context,
      message: 'Coordinates copied to clipboard',
    );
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
    final restaurantName = donation['restaurant_name'] ?? 'Unknown Restaurant';
    final restaurantAddress = donation['restaurant_address'] ?? 'No address';
    final foodImageUrl = donation['food_image_url'];
    final latitude = donation['latitude'];
    final longitude = donation['longitude'];

    return Scaffold(
      body: Padding(
        padding: const EdgeInsets.only(top: 20.0),
        child: Container(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                Colors.purple.withOpacity(0.1),
                Colors.purple.withOpacity(0.05),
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
                                  errorWidget: (context, url, error) =>
                                      Container(
                                        color: Colors.grey[200],
                                        child: const Column(
                                          mainAxisAlignment:
                                          MainAxisAlignment.center,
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
                              color: Colors.purple[50],
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Row(
                              children: [
                                Icon(
                                  Icons.scale,
                                  color: Colors.purple[700],
                                  size: 20,
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                    CrossAxisAlignment.start,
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
                                          color: Colors.purple[700],
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 16),

                          // Restaurant Details
                          Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: Colors.indigo[50],
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Row(
                              children: [
                                Icon(
                                  Icons.restaurant,
                                  color: Colors.indigo[700],
                                  size: 20,
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                    CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'Restaurant',
                                        style: TextStyle(
                                          fontSize: 12,
                                          color: Colors.grey[600],
                                        ),
                                      ),
                                      Text(
                                        restaurantName,
                                        style: TextStyle(
                                          fontSize: 16,
                                          fontWeight: FontWeight.bold,
                                          color: Colors.indigo[700],
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        restaurantAddress,
                                        style: TextStyle(
                                          fontSize: 12,
                                          color: Colors.grey[700],
                                        ),
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 16),

                          // Creation Time
                          Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: Colors.amber[50],
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Row(
                              children: [
                                Icon(
                                  Icons.calendar_today,
                                  color: Colors.amber[700],
                                  size: 20,
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                    CrossAxisAlignment.start,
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
                                          color: Colors.amber[700],
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 16),

                          // Location Section
                          if (latitude != null && longitude != null) ...[
                            Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: Colors.cyan[50],
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Icon(
                                        Icons.location_on,
                                        color: Colors.cyan[700],
                                        size: 20,
                                      ),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                          CrossAxisAlignment.start,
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
                                  const SizedBox(height: 12),
                                  Row(
                                    children: [
                                      Icon(
                                        Icons.location_pin,
                                        color: Colors.red[700],
                                        size: 20,
                                      ),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              'Location Coordinates',
                                              style: TextStyle(
                                                fontSize: 12,
                                                color: Colors.grey[600],
                                              ),
                                            ),
                                            Text(
                                              'Lat: $latitude, Lng: $longitude',
                                              style: TextStyle(
                                                fontSize: 14,
                                                fontWeight: FontWeight.w600,
                                                color: Colors.red[700],
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 16),
                          ] else ...[
                            // Pickup Location without coordinates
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
                                      crossAxisAlignment:
                                      CrossAxisAlignment.start,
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
                            const SizedBox(height: 16),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  IconData _getStatusIcon(String status) {
    final statusLower = status.toLowerCase();
    if (statusLower.contains('delivered')) {
      return Icons.check_circle;
    } else if (statusLower.contains('picked up')) {
      return Icons.local_shipping;
    } else if (statusLower.contains('pending') ||
        statusLower.contains('available')) {
      return Icons.access_time;
    } else if (statusLower.contains('expired')) {
      return Icons.error;
    }
    return Icons.help;
  }
}

class NgoAvailableDonationsBox extends StatefulWidget {
  const NgoAvailableDonationsBox({super.key});

  @override
  State<NgoAvailableDonationsBox> createState() =>
      _NgoAvailableDonationsBoxState();
}

class _NgoAvailableDonationsBoxState extends State<NgoAvailableDonationsBox> {
  final SupabaseClient _supabase = Supabase.instance.client;
  List<Map<String, dynamic>> _availableDonations = [];
  bool _isLoading = true;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _loadAvailableDonations();

    // Update countdown every second
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (mounted) {
        setState(() {});
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _loadAvailableDonations() async {
    try {
      // Get all pending/available donations (not assigned to any NGO yet)
      final availableDonations = await _supabase
          .from('donations')
          .select('*')
          .or('donation_status.ilike.%pending%,donation_status.ilike.%available%')
          .filter('ngo_id', 'is', null)
          .order('created_at', ascending: false);

      // Fetch restaurant details for each donation
      final donationsWithRestaurantDetails = await Future.wait(
        availableDonations.map((donation) async {
          final restaurantId = donation['restaurant_id'];
          String restaurantName = 'Unknown Restaurant';
          String restaurantAddress = 'No address';

          if (restaurantId != null) {
            try {
              final restaurantProfile = await _supabase
                  .from('restaurant_profiles')
                  .select('display_name, address')
                  .eq('user_id', restaurantId)
                  .maybeSingle();
              restaurantName =
                  restaurantProfile?['display_name'] ?? 'Unknown Restaurant';
              restaurantAddress = restaurantProfile?['address'] ?? 'No address';
            } catch (e) {
              print('Error fetching restaurant profile: $e');
            }
          }

          return {
            ...donation,
            'restaurant_name': restaurantName,
            'restaurant_address': restaurantAddress,
          };
        }),
      );

      if (mounted) {
        setState(() {
          _availableDonations =
              donationsWithRestaurantDetails.cast<Map<String, dynamic>>();
          _isLoading = false;
        });
      }
    } catch (e) {
      print('Error loading available donations: $e');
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

  String _formatDateTime(String dateTimeStr) {
    final dateTime = DateTime.tryParse(dateTimeStr);
    if (dateTime == null) return 'Unknown Date';

    final localTime = dateTime.toLocal();
    final month = _getMonthName(localTime.month);
    final day = localTime.day;
    final year = localTime.year;

    return '$month $day, $year';
  }

  String _getMonthName(int month) {
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec'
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
          : _availableDonations.isEmpty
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
                'No Available Donations',
                style: TextStyle(
                  fontSize: 18,
                  color: Colors.grey[600],
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Check back later for new donations',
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
                Colors.blue.withOpacity(0.1),
                Colors.blue.withOpacity(0.05),
              ],
            ),
          ),
          child: ListView.builder(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
            itemCount: _availableDonations.length,
            itemBuilder: (context, index) {
              final donation = _availableDonations[index];
              final foodName = donation['food_name'] ?? 'Unknown Food';
              final expiresAt =
                  donation['expires_at']?.toString() ?? '';
              final restaurantName =
                  donation['restaurant_name'] ?? '';
              final quantity =
                  donation['quantity_kg']?.toString() ?? '0';
              final remainingTime = _getRemainingTime(expiresAt);

              return GestureDetector(
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => DonationDetailBox(
                        donation: donation,
                        onPickUp: _loadAvailableDonations,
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
                        color: Colors.orange.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(25),
                      ),
                      child: const Icon(
                        Icons.access_time,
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
                          restaurantName,
                          style: const TextStyle(
                            fontSize: 12,
                            color: Colors.grey,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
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
                                borderRadius:
                                BorderRadius.circular(8),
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
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

class DonationDetailBox extends StatefulWidget {
  final Map<String, dynamic> donation;
  final VoidCallback onPickUp;

  const DonationDetailBox({
    super.key,
    required this.donation,
    required this.onPickUp,
  });

  @override
  State<DonationDetailBox> createState() => _DonationDetailBoxState();
}

class _DonationDetailBoxState extends State<DonationDetailBox> {
  final SupabaseClient _supabase = Supabase.instance.client;
  bool _isPickingUp = false;
  Timer? _timer;
  Duration _remainingTime = Duration.zero;

  @override
  void initState() {
    super.initState();
    _updateRemainingTime();
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (mounted) {
        setState(() {
          _updateRemainingTime();
        });
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _updateRemainingTime() {
    final expiresAt = widget.donation['expires_at']?.toString();
    if (expiresAt != null) {
      _remainingTime = _getRemainingTime(expiresAt);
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
      'January',
      'February',
      'March',
      'April',
      'May',
      'June',
      'July',
      'August',
      'September',
      'October',
      'November',
      'December'
    ];
    return months[month - 1];
  }

  Future<void> _pickUpDonation() async {
    if (_isPickingUp) return;

    setState(() {
      _isPickingUp = true;
    });

    try {
      final user = _supabase.auth.currentUser;
      if (user == null) throw Exception('User not logged in');

      // Get the ngo_profiles.id for the current user
      final ngoProfile = await _supabase
          .from('ngo_profiles')
          .select('id')
          .eq('user_id', user.id)
          .single();

      if (ngoProfile == null) {
        throw Exception('NGO profile not found for this user');
      }

      final ngoProfileId = ngoProfile['id'];
      final donationId = widget.donation['donation_id'];

      // Update donation with NGO profile ID and change status to "Picked Up"
      await _supabase.from('donations').update({
        'ngo_id': ngoProfileId, // Use ngo_profiles.id, not user.id
        'donation_status': 'Picked Up',
        'updated_at': DateTime.now().toIso8601String(),
      }).eq('donation_id', donationId);

      if (mounted) {
        showCustomSnackbar(
          context: context,
          message: 'Donation Picked up !',
        );

        widget.onPickUp();
        Navigator.pop(context);
      }
    } catch (e) {
      print('Error picking up donation: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to pick up donation: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isPickingUp = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final donation = widget.donation;
    final foodName = donation['food_name'] ?? 'Unknown Food';
    final foodDescription = donation['food_description'] ?? 'No description';
    final quantity = donation['quantity_kg']?.toString() ?? '0';
    final createdAt = donation['created_at']?.toString() ?? '';
    final pickupLocation = donation['pickup_location'] ?? 'No location specified';
    final restaurantName = donation['restaurant_name'] ?? 'Unknown Restaurant';
    final restaurantAddress = donation['restaurant_address'] ?? 'No address';
    final foodImageUrl = donation['food_image_url'];

    return Scaffold(
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Colors.blue.withOpacity(0.1),
              Colors.blue.withOpacity(0.05),
            ],
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.only(top: 25.0),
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
                          // Header with status and timer
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 6,
                                ),
                                decoration: BoxDecoration(
                                  color: Colors.orange.withOpacity(0.1),
                                  borderRadius: BorderRadius.circular(20),
                                  border: Border.all(
                                    color: Colors.orange,
                                    width: 1,
                                  ),
                                ),
                                child: Row(
                                  children: [
                                    Icon(
                                      Icons.access_time,
                                      color: Colors.orange,
                                      size: 16,
                                    ),
                                    const SizedBox(width: 6),
                                    Text(
                                      'AVAILABLE',
                                      style: TextStyle(
                                        color: Colors.orange,
                                        fontWeight: FontWeight.bold,
                                        fontSize: 12,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: [
                                  Text(
                                    formatDuration(_remainingTime),
                                    style: TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.bold,
                                      color: _remainingTime.inSeconds > 0
                                          ? Colors.orange
                                          : Colors.red,
                                      fontFamily: 'Monospace',
                                    ),
                                  ),
                                  Text(
                                    'Time Remaining',
                                    style: TextStyle(
                                      fontSize: 10,
                                      color: Colors.grey[600],
                                    ),
                                  ),
                                ],
                              ),
                            ],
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
                                  errorWidget: (context, url, error) =>
                                      Container(
                                        color: Colors.grey[200],
                                        child: const Column(
                                          mainAxisAlignment:
                                          MainAxisAlignment.center,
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
                                    crossAxisAlignment:
                                    CrossAxisAlignment.start,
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

                          // Restaurant Details
                          Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: Colors.green[50],
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Row(
                              children: [
                                Icon(
                                  Icons.restaurant,
                                  color: Colors.green[700],
                                  size: 20,
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                    CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'Restaurant',
                                        style: TextStyle(
                                          fontSize: 12,
                                          color: Colors.grey[600],
                                        ),
                                      ),
                                      Text(
                                        restaurantName,
                                        style: TextStyle(
                                          fontSize: 16,
                                          fontWeight: FontWeight.bold,
                                          color: Colors.green[700],
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        restaurantAddress,
                                        style: TextStyle(
                                          fontSize: 12,
                                          color: Colors.grey[700],
                                        ),
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 16),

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
                                    crossAxisAlignment:
                                    CrossAxisAlignment.start,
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
                          const SizedBox(height: 16),

                          // Pickup Location
                          Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: Colors.orange[50],
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Row(
                              children: [
                                Icon(
                                  Icons.location_on,
                                  color: Colors.orange[700],
                                  size: 20,
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                    CrossAxisAlignment.start,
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
                      ),
                    ),
                  ),
                ),
              ),

              // Pick Up Button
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
                    onPressed:
                    _remainingTime.inSeconds > 0 && !_isPickingUp
                        ? _pickUpDonation
                        : null,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _remainingTime.inSeconds > 0
                          ? Colors.green
                          : Colors.grey,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      elevation: 2,
                    ),
                    child: _isPickingUp
                        ? const SizedBox(
                      height: 20,
                      width: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        valueColor:
                        AlwaysStoppedAnimation<Color>(Colors.white),
                      ),
                    )
                        : Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          _remainingTime.inSeconds > 0
                              ? Icons.local_shipping
                              : Icons.error,
                          size: 20,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          _remainingTime.inSeconds > 0
                              ? 'Ready To Pick Up'
                              : 'Expired',
                          style: const TextStyle(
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
          ),
        ),
      ),
    );
  }
}

class ActiveDonationDetailBox extends StatefulWidget {
  final Map<String, dynamic> donation;
  final VoidCallback onStatusUpdate;

  const ActiveDonationDetailBox({
    super.key,
    required this.donation,
    required this.onStatusUpdate,
  });

  @override
  State<ActiveDonationDetailBox> createState() =>
      _ActiveDonationDetailBoxState();
}

class _ActiveDonationDetailBoxState extends State<ActiveDonationDetailBox> {
  final SupabaseClient _supabase = Supabase.instance.client;
  bool _isUpdating = false;
  bool _isOpeningMaps = false;
  Timer? _timer;
  Duration _remainingTime = Duration.zero;

  @override
  void initState() {
    super.initState();
    _updateRemainingTime();
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (mounted) {
        setState(() {
          _updateRemainingTime();
        });
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _updateRemainingTime() {
    final expiresAt = widget.donation['expires_at']?.toString();
    if (expiresAt != null) {
      _remainingTime = _getRemainingTime(expiresAt);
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
      'January',
      'February',
      'March',
      'April',
      'May',
      'June',
      'July',
      'August',
      'September',
      'October',
      'November',
      'December'
    ];
    return months[month - 1];
  }

  Future<void> _openMaps() async {
    final latitude = widget.donation['latitude'];
    final longitude = widget.donation['longitude'];

    if (latitude == null || longitude == null) {
      showCustomSnackbar(
        context: context,
        message: 'Location coordinates not available',
        isError: true,
      );
      return;
    }

    // Check location permission first
    bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      showCustomSnackbar(
        context: context,
        message: 'Please enable location services on your device',
        isError: true,
      );
      return;
    }

    LocationPermission permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied) {
        showCustomSnackbar(
          context: context,
          message: 'Location permissions are required to open maps',
          isError: true,
        );
        return;
      }
    }

    if (permission == LocationPermission.deniedForever) {
      showCustomSnackbar(
        context: context,
        message:
        'Location permissions are permanently denied. Please enable them in settings',
        isError: true,
      );
      return;
    }

    setState(() {
      _isOpeningMaps = true;
    });

    try {
      // Try multiple URL formats for better compatibility
      final urls = [
        // Try Google Maps web URL first (most compatible)
        'https://maps.google.com/?q=$latitude,$longitude',
        // Try Google Maps app URL
        'comgooglemaps://?q=$latitude,$longitude&center=$latitude,$longitude&zoom=15',
        // Try standard Google Maps URL
        'https://www.google.com/maps/search/?api=1&query=$latitude,$longitude',
        // Try with labels for better recognition
        'https://www.google.com/maps?q=$latitude,$longitude',
        // Try geo: protocol for opening in any maps app
        'geo:$latitude,$longitude?q=$latitude,$longitude',
        // Try Apple Maps URL for iOS devices
        'https://maps.apple.com/?q=$latitude,$longitude',
      ];

      bool launched = false;

      for (final url in urls) {
        try {
          if (await canLaunchUrl(Uri.parse(url))) {
            await launchUrl(
              Uri.parse(url),
              mode: LaunchMode.externalApplication,
            );
            launched = true;
            break;
          }
        } catch (e) {
          print('Failed to launch URL: $url - $e');
          continue;
        }
      }

      if (!launched) {
        // If all URLs fail, show a dialog with options
        await _showMapAppChooserDialog(latitude, longitude);
      }
    } catch (e) {
      print('Error opening maps: $e');
      // Try one more fallback
      await _showMapAppChooserDialog(latitude, longitude);
    } finally {
      if (mounted) {
        setState(() {
          _isOpeningMaps = false;
        });
      }
    }
  }

  Future<void> _showMapAppChooserDialog(
      double latitude, double longitude) async {
    return showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
        ),
        backgroundColor: Colors.white,
        elevation: 10,
        title: Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: Colors.blue[50],
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(
            children: [
              Icon(
                Icons.map,
                color: Colors.blue[700],
                size: 24,
              ),
              const SizedBox(width: 12),
              const Text(
                'Location Options',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 18,
                  color: Colors.blueGrey,
                ),
              ),
            ],
          ),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
             Text(
              '*Copy the location coordinates and Paste them in any Map for proper Navigation:',
              style: TextStyle(
                fontSize: 12,
                color: Colors.red,
              ),
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.grey[50],
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: Colors.grey),
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.gps_fixed,
                    color: Colors.green[700],
                    size: 18,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Coordinates',
                          style: TextStyle(
                            fontSize: 12,
                            color: Colors.grey,
                          ),
                        ),
                        Text(
                          '$latitude, $longitude',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: Colors.green[700],
                            fontFamily: 'Monospace',
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            style: TextButton.styleFrom(
              foregroundColor: Colors.grey[600],
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            ),
            child: const Text('Cancel'),
          ),
          ElevatedButton.icon(
            onPressed: () {
              Navigator.pop(context);
              _copyCoordinatesToClipboard(latitude, longitude);
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.green,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              elevation: 2,
            ),
            icon: const Icon(Icons.copy, size: 18),
            label: const Text('Copy Coordinates'),
          ),
        ],
      ),
    );
  }

  Future<void> _openGoogleMapsWeb(double latitude, double longitude) async {
    try {
      final webUrl = 'https://maps.google.com/maps?q=$latitude,$longitude&z=15';
      if (await canLaunchUrl(Uri.parse(webUrl))) {
        await launchUrl(
          Uri.parse(webUrl),
          mode: LaunchMode.externalApplication,
        );
      } else {
        showCustomSnackbar(
          context: context,
          message: 'Cannot open web browser',
          isError: true,
        );
      }
    } catch (e) {
      showCustomSnackbar(
        context: context,
        message: 'Failed to open maps: $e',
        isError: true,
      );
    }
  }

  void _copyCoordinatesToClipboard(double latitude, double longitude) {
    final coordinates = '$latitude,$longitude';
    Clipboard.setData(ClipboardData(text: coordinates));
    showCustomSnackbar(
      context: context,
      message: 'Coordinates copied to clipboard',
    );
  }

  Future<void> _markAsDelivered() async {
    if (_isUpdating) return;

    setState(() {
      _isUpdating = true;
    });

    try {
      final donationId = widget.donation['donation_id'];

      await _supabase.from('donations').update({
        'donation_status': 'Delivered',
        'updated_at': DateTime.now().toIso8601String(),
      }).eq('donation_id', donationId);

      if (mounted) {
        showCustomSnackbar(
          context: context,
          message: 'Donation Delivered Successfully.',
        );

        widget.onStatusUpdate();
        Navigator.pop(context);
      }
    } catch (e) {
      print('Error marking as delivered: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to update donation: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isUpdating = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final donation = widget.donation;
    final foodName = donation['food_name'] ?? 'Unknown Food';
    final foodDescription = donation['food_description'] ?? 'No description';
    final quantity = donation['quantity_kg']?.toString() ?? '0';
    final createdAt = donation['created_at']?.toString() ?? '';
    final pickupLocation = donation['pickup_location'] ?? 'No location specified';
    final latitude = donation['latitude'];
    final longitude = donation['longitude'];
    final foodImageUrl = donation['food_image_url'];

    return Scaffold(
      body: Padding(
        padding: const EdgeInsets.only(top: 20.0),
        child: Container(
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
                          // Header with status and timer
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 6,
                                ),
                                decoration: BoxDecoration(
                                  color: Colors.orange.withOpacity(0.1),
                                  borderRadius: BorderRadius.circular(20),
                                  border: Border.all(
                                    color: Colors.orange,
                                    width: 1,
                                  ),
                                ),
                                child: Row(
                                  children: [
                                    Icon(
                                      Icons.local_shipping,
                                      color: Colors.orange,
                                      size: 16,
                                    ),
                                    const SizedBox(width: 6),
                                    Text(
                                      'PICKED UP',
                                      style: TextStyle(
                                        color: Colors.orange,
                                        fontWeight: FontWeight.bold,
                                        fontSize: 12,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: [
                                  Text(
                                    formatDuration(_remainingTime),
                                    style: TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.bold,
                                      color: _remainingTime.inSeconds > 0
                                          ? Colors.orange
                                          : Colors.red,
                                      fontFamily: 'Monospace',
                                    ),
                                  ),
                                  Text(
                                    'Time Remaining',
                                    style: TextStyle(
                                      fontSize: 10,
                                      color: Colors.grey[600],
                                    ),
                                  ),
                                ],
                              ),
                            ],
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
                                  errorWidget: (context, url, error) =>
                                      Container(
                                        color: Colors.grey[200],
                                        child: const Column(
                                          mainAxisAlignment:
                                          MainAxisAlignment.center,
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
                                    crossAxisAlignment:
                                    CrossAxisAlignment.start,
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

                          // Location Section
                          if (latitude != null && longitude != null) ...[
                            Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: Colors.red[50],
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Icon(
                                        Icons.location_pin,
                                        color: Colors.red[700],
                                        size: 20,
                                      ),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              'Location Coordinates',
                                              style: TextStyle(
                                                fontSize: 12,
                                                color: Colors.grey[600],
                                              ),
                                            ),
                                            Text(
                                              'Lat: $latitude, Lng: $longitude',
                                              style: TextStyle(
                                                fontSize: 14,
                                                fontWeight: FontWeight.w600,
                                                color: Colors.red[700],
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 16),
                          ],

                          // Pickup Location
                          Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: Colors.orange[50],
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Row(
                              children: [
                                Icon(
                                  Icons.location_on,
                                  color: Colors.orange[700],
                                  size: 20,
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                    CrossAxisAlignment.start,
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
                                          color: Colors.orange[700],
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 16),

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
                                    crossAxisAlignment:
                                    CrossAxisAlignment.start,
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
                        ],
                      ),
                    ),
                  ),
                ),
              ),

              // Action Buttons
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
                child: Column(
                  children: [
                    if (latitude != null && longitude != null) ...[
                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton.icon(
                          onPressed: _isOpeningMaps ? null : _openMaps,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.red,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 16),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(25),
                            ),
                            elevation: 2,
                          ),
                          icon: _isOpeningMaps
                              ? const SizedBox(
                            height: 20,
                            width: 20,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              valueColor:
                              AlwaysStoppedAnimation<Color>(
                                  Colors.white),
                            ),
                          )
                              : const Icon(Icons.map, size: 20),
                          label: _isOpeningMaps
                              ? const Text('Opening Maps...')
                              : const Text(
                            'Open in Maps',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                    ],
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton.icon(
                        onPressed: _isUpdating ? null : _markAsDelivered,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.green,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 16),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(25),
                          ),
                          elevation: 2,
                        ),
                        icon: _isUpdating
                            ? const SizedBox(
                          height: 20,
                          width: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            valueColor:
                            AlwaysStoppedAnimation<Color>(Colors.white),
                          ),
                        )
                            : const Icon(Icons.check_circle, size: 20),
                        label: _isUpdating
                            ? const Text(
                          'Updating...',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
                        )
                            : const Text(
                          'Mark as Delivered',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}