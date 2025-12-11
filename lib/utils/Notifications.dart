import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:lottie/lottie.dart';

final supabase = Supabase.instance.client;

class Notifications extends StatefulWidget {
  const Notifications({super.key});

  @override
  State<Notifications> createState() => _NotificationsState();
}

class _NotificationsState extends State<Notifications> {
  late final Stream<List<Map<String, dynamic>>> _notificationsStream;
  bool _isLoading = true;
  bool _hasError = false;
  final Set<String> _readNotifications = <String>{};

  @override
  void initState() {
    super.initState();
    _loadReadNotifications();
    _notificationsStream = supabase
        .from('notifications')
        .stream(primaryKey: ['id'])
        .eq('notification_type', 'Notification')
        .order('created_at', ascending: false)
        .map((data) => List<Map<String, dynamic>>.from(data));
  }

  Future<void> _loadReadNotifications() async {
    final prefs = await SharedPreferences.getInstance();
    final readNotifications = prefs.getStringList('read_notifications') ?? [];
    setState(() {
      _readNotifications.addAll(readNotifications);
    });
  }

  Future<void> _saveReadNotifications() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList('read_notifications', _readNotifications.toList());
  }

  String _formatTime(String isoString) {
    final date = DateTime.parse(isoString).toLocal();
    return DateFormat('hh:mm a').format(date);
  }

  String _formatFullDateTime(String isoString) {
    final date = DateTime.parse(isoString).toLocal();
    return DateFormat('MMMM d, yyyy • hh:mm a').format(date);
  }

  Future<void> _markAsRead(String notificationId) async {
    try {
      // Update in Supabase
      await supabase
          .from('notifications')
          .update({'is_read': true})
          .eq('id', notificationId);
    } catch (e) {
      // Continue even if Supabase update fails
    }

    // Always update local cache
    setState(() {
      _readNotifications.add(notificationId);
    });

    // Save to persistent storage
    await _saveReadNotifications();
  }

  bool _isNotificationRead(Map<String, dynamic> notification) {
    final notificationId = notification['id'].toString();
    final isReadInDb = notification['is_read'] == true;
    final isReadInCache = _readNotifications.contains(notificationId);
    return isReadInDb || isReadInCache;
  }

  Color _getListTileColor(Map<String, dynamic> notification) {
    return _isNotificationRead(notification)
        ? Colors.white
        : const Color(0xFFE3F2FD);
  }

  Widget _buildLoadingState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          SizedBox(
            width: 120,
            height: 120,
            child: Lottie.asset(
              'assets/images/loading.json',
              fit: BoxFit.contain,
            ),
          ),
          const SizedBox(height: 20),
          Text(
            'Loading Notifications...',
            style: GoogleFonts.poppins(
              color: Colors.grey,
              fontSize: 16,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          SizedBox(
            width: 200,
            height: 200,
            child: Lottie.asset(
              'assets/images/no_notification.json',
              fit: BoxFit.contain,
            ),
          ),
          const SizedBox(height: 20),
          Text(
            'No notifications yet',
            style: GoogleFonts.poppins(
              fontSize: 18,
              fontWeight: FontWeight.w600,
              color: Colors.grey[600],
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'When you receive notifications,\nthey will appear here',
            textAlign: TextAlign.center,
            style: GoogleFonts.poppins(
              fontSize: 14,
              color: Colors.grey[500],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildErrorState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.error_outline,
            size: 80,
            color: Colors.red[400],
          ),
          const SizedBox(height: 20),
          Text(
            'Failed to Load Notifications',
            style: GoogleFonts.poppins(
              fontSize: 18,
              fontWeight: FontWeight.w600,
              color: Colors.red[600],
            ),
          ),
          const SizedBox(height: 16),
          ElevatedButton(
            onPressed: () {
              setState(() {
                _isLoading = true;
                _hasError = false;
              });
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xff8FE1D7),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(25),
              ),
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
            ),
            child: Text(
              'Try Again',
              style: GoogleFonts.poppins(
                fontSize: 16,
                fontWeight: FontWeight.w500,
                color: Colors.black87,
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xffffffff),
      body: StreamBuilder<List<Map<String, dynamic>>>(
        stream: _notificationsStream,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return _buildErrorState();
          }

          if (snapshot.connectionState == ConnectionState.waiting) {
            return _buildLoadingState();
          }

          if (!snapshot.hasData || snapshot.data!.isEmpty) {
            return _buildEmptyState();
          }

          final notifications = snapshot.data!;

          return RefreshIndicator(
            onRefresh: () async {
              // Trigger a refresh by recreating the stream
              setState(() {});
              await Future.delayed(const Duration(milliseconds: 500));
            },
            child: ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: notifications.length,
              itemBuilder: (context, index) {
                final notif = notifications[index];
                final title = notif['notification_title'] ?? 'New Donation';
                final restaurant = notif['restaurant_name'] ?? 'Unknown Restaurant';
                final time = _formatTime(notif['created_at']);
                final isRead = _isNotificationRead(notif);

                return Card(
                  margin: const EdgeInsets.only(bottom: 12),
                  elevation: 2,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(15),
                  ),
                  color: _getListTileColor(notif),
                  child: ListTile(
                    onTap: () async {
                      if (!isRead) {
                        await _markAsRead(notif['id']);
                      }
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (context) => NotificationDetailScreen(notification: notif),
                        ),
                      );
                    },
                    contentPadding: const EdgeInsets.all(16),
                    leading: Container(
                      width: 50,
                      height: 50,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(10),
                        color: isRead
                            ? const Color(0xFF2196F3).withOpacity(0.1)
                            : const Color(0xFF2196F3).withOpacity(0.2),
                      ),
                      child: Icon(
                        Icons.notifications_active_rounded,
                        color: isRead
                            ? const Color(0xFF2196F3)
                            : const Color(0xFF1976D2),
                        size: 28,
                      ),
                    ),
                    title: Text(
                      title,
                      style: GoogleFonts.poppins(
                        fontWeight: FontWeight.w600,
                        fontSize: 16,
                        color: isRead ? Colors.black87 : const Color(0xFF1976D2),
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    subtitle: Text(
                      restaurant,
                      style: GoogleFonts.poppins(
                        fontSize: 14,
                        color: isRead ? Colors.grey[700] : const Color(0xFF2196F3),
                      ),
                    ),
                    trailing: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          time,
                          style: GoogleFonts.poppins(
                            fontSize: 12,
                            color: Colors.grey[600],
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        if (!isRead) ...[
                          const SizedBox(height: 4),
                          Container(
                            width: 8,
                            height: 8,
                            decoration: const BoxDecoration(
                              color: Color(0xFF2196F3),
                              shape: BoxShape.circle,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                );
              },
            ),
          );
        },
      ),
    );
  }
}

class NotificationDetailScreen extends StatelessWidget {
  final Map<String, dynamic> notification;

  const NotificationDetailScreen({super.key, required this.notification});

  String _formatFullDateTime(String isoString) {
    try {
      final date = DateTime.parse(isoString).toLocal();
      return DateFormat('MMMM d, yyyy • hh:mm a').format(date);
    } catch (e) {
      return 'Invalid Date';
    }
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
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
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
    Color iconColor = const Color(0xFF2196F3),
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
              Icon(icon, size: 20, color: iconColor),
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
    final title = notification['notification_title'] ?? 'New Donation';
    final restaurant = notification['restaurant_name'] ?? 'Unknown Restaurant';
    final message = notification['message'] ?? '';
    final donationName = notification['donation_name'] ?? '';
    final quantity = notification['quantity_kg']?.toString() ?? 'N/A';
    final location = notification['pickup_location'] ?? 'Not specified';
    final imageUrl = notification['image_url'];
    final time = _formatFullDateTime(notification['created_at']);

    return Scaffold(
      backgroundColor: const Color(0xffF0F4F3),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Padding(
          padding: const EdgeInsets.only(top: 25.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Card(
                elevation: 4,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(24),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [Color(0xFF2196F3), Color(0xFF1976D2)],
                    ),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Column(
                    children: [
                      if (imageUrl != null)
                        ClipRRect(
                          borderRadius: BorderRadius.circular(12),
                          child: CachedNetworkImage(
                            imageUrl: imageUrl,
                            width: 80,
                            height: 80,
                            fit: BoxFit.cover,
                            placeholder: (context, url) => Container(
                              width: 80,
                              height: 80,
                              color: Colors.white.withOpacity(0.2),
                              child: SizedBox(
                                width: 15,
                                height: 15,
                                child: Lottie.asset(
                                  'assets/images/loading.json',
                                  fit: BoxFit.contain,
                                ),
                              ),
                            ),
                            errorWidget: (context, url, error) => Container(
                              width: 80,
                              height: 80,
                              color: Colors.white.withOpacity(0.2),
                              child: const Icon(
                                Icons.fastfood_rounded,
                                size: 40,
                                color: Colors.white,
                              ),
                            ),
                          ),
                        )
                      else
                        Container(
                          width: 80,
                          height: 80,
                          decoration: BoxDecoration(
                            color: Colors.white.withOpacity(0.2),
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.notifications_active_rounded,
                            size: 40,
                            color: Colors.white,
                          ),
                        ),
                      const SizedBox(height: 16),
                      Text(
                        title,
                        style: GoogleFonts.poppins(
                          fontSize: 22,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                        ),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        restaurant,
                        style: GoogleFonts.poppins(
                          fontSize: 16,
                          fontWeight: FontWeight.w500,
                          color: Colors.white.withOpacity(0.9),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        time,
                        style: GoogleFonts.poppins(
                          fontSize: 12,
                          color: Colors.white.withOpacity(0.8),
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              const SizedBox(height: 24),

              GridView(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 2,
                  crossAxisSpacing: 12,
                  mainAxisSpacing: 12,
                  childAspectRatio: 2.2,
                ),
                children: [
                  _buildDetailItem(
                    icon: Icons.restaurant_menu_rounded,
                    title: 'Food Item',
                    value: donationName,
                    color: const Color(0xFF4CAF50),
                  ),
                  _buildDetailItem(
                    icon: Icons.scale_rounded,
                    title: 'Quantity',
                    value: '$quantity kg',
                    color: const Color(0xFFFF9800),
                  ),
                  _buildDetailItem(
                    icon: Icons.notifications_rounded,
                    title: 'Type',
                    value: 'Donation',
                    color: const Color(0xFF9C27B0),
                  ),
                  _buildDetailItem(
                    icon: Icons.access_time_rounded,
                    title: 'Posted',
                    value: _formatFullDateTime(notification['created_at']).split('•')[0].trim(),
                    color: const Color(0xFF2196F3),
                  ),
                ],
              ),

              const SizedBox(height: 20),

              _buildSection(
                icon: Icons.location_on_rounded,
                title: 'Pickup Location',
                content: location,
                iconColor: const Color(0xFFF44336),
              ),

              const SizedBox(height: 20),

              if (message.isNotEmpty)
                _buildSection(
                  icon: Icons.message_rounded,
                  title: 'Notification Message',
                  content: message,
                  iconColor: const Color(0xFF2196F3),
                ),

              const SizedBox(height: 30),
              const SizedBox(height: 20),
            ],
          ),
        ),
      ),
    );
  }
}