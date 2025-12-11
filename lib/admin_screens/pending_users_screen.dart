import 'dart:async';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:lottie/lottie.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../auth_services/auth_services.dart';
import '../my_components/custom_snackbar.dart';

class PendingUsersScreen extends StatefulWidget {
  const PendingUsersScreen({super.key});

  @override
  State<PendingUsersScreen> createState() => _PendingUsersScreenState();
}

class _PendingUsersScreenState extends State<PendingUsersScreen> {
  final SupabaseClient _supabase = Supabase.instance.client;
  final AuthServices _authServices = AuthServices();

  List<Map<String, dynamic>> _pendingUsers = [];
  Map<String, dynamic>? _selectedUser;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _fetchPendingUsers();
  }

  Future<void> _fetchPendingUsers() async {
    try {
      setState(() => _isLoading = true);

      // Query the correct table: pending_users_view
      final response = await _supabase
          .from('pending_users_view')
          .select('*')
          .order('created_at', ascending: false);

      if (mounted) {
        setState(() {
          _pendingUsers = List<Map<String, dynamic>>.from(response);
          _isLoading = false;
        });
      }
    } catch (e) {
      debugPrint('Error fetching pending users: $e');
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  Future<void> _approveUser(String userId) async {
    try {
      await _authServices.approveUser(userId);
      if (context.mounted) {
        showCustomSnackbar(
          context: context,
          message: 'User approved successfully.',
        );
        // Refresh the list
        await _fetchPendingUsers();
        setState(() {
          _selectedUser = null;
        });
      }
    } catch (e) {
      if (context.mounted) {
        showCustomSnackbar(
          context: context,
          message: 'Failed to approve user: $e',
          isError: true,
        );
      }
    }
  }

  Future<void> _deleteUser(String userId) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(
          'Confirm Delete',
          style: GoogleFonts.poppins(
            fontWeight: FontWeight.w600,
          ),
        ),
        content: Text(
          'Are you sure you want to delete this user? This action cannot be undone.',
          style: GoogleFonts.poppins(),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(
              'Cancel',
              style: GoogleFonts.poppins(),
            ),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            style: TextButton.styleFrom(
              foregroundColor: Colors.red,
            ),
            child: Text(
              'Delete',
              style: GoogleFonts.poppins(
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      try {
        await _authServices.deleteUser(userId);
        if (context.mounted) {
          showCustomSnackbar(
            context: context,
            message: 'User deleted successfully.',
          );
          // Refresh the list
          await _fetchPendingUsers();
          setState(() {
            _selectedUser = null;
          });
        }
      } catch (e) {
        if (context.mounted) {
          showCustomSnackbar(
            context: context,
            message: 'Failed to delete user: $e',
            isError: true,
          );
        }
      }
    }
  }

  Widget _buildPendingUsersList() {
    if (_isLoading) {
      return Center(
        child: SizedBox(
          width: 70,
          height: 70,
          child: Lottie.asset(
            'assets/images/loading.json',
            fit: BoxFit.contain,
          ),
        ),
      );
    }

    if (_pendingUsers.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.check_circle_rounded,
              size: 80,
              color: Colors.green.shade300,
            ),
            const SizedBox(height: 16),
            Text(
              "All Users Approved!",
              style: GoogleFonts.poppins(
                fontSize: 20,
                fontWeight: FontWeight.w600,
                color: Colors.grey.shade600,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              "No pending approval requests",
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
      itemCount: _pendingUsers.length,
      itemBuilder: (context, index) {
        final user = _pendingUsers[index];

        // Use the correct field names from your table structure
        final displayName = user['display_name'] ?? 'Unknown User';
        final email = user['email'] ?? 'No email';
        final city = user['city'] ?? 'Unknown City';
        final role = user['type'] ?? 'user'; // Changed from 'role' to 'type'

        return Card(
          margin: const EdgeInsets.only(bottom: 15),
          elevation: 3,
          color: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(15),
          ),
          child: ListTile(
            leading: Container(
              width: 50,
              height: 50,
              decoration: BoxDecoration(
                color: role == 'restaurant'
                    ? Colors.blue.shade50
                    : Colors.orange.shade50,
                shape: BoxShape.circle,
              ),
              child: Icon(
                role == 'restaurant'
                    ? Icons.restaurant_rounded
                    : Icons.volunteer_activism_rounded,
                color: role == 'restaurant' ? Colors.blue : Colors.orange,
              ),
            ),
            title: Text(
              displayName,
              style: GoogleFonts.poppins(
                fontWeight: FontWeight.w600,
              ),
            ),
            subtitle: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(email),
                Text(
                  '$city • ${role.toUpperCase()}',
                  style: TextStyle(
                    color: Colors.grey.shade600,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
            trailing: const Icon(Icons.arrow_forward_ios_rounded, size: 16),
            onTap: () {
              setState(() {
                _selectedUser = user;
              });
            },
          ),
        );
      },
    );
  }

  Widget _buildUserDetail() {
    if (_selectedUser == null) return const SizedBox();

    final user = _selectedUser!;

    // Use the correct field names from your table structure
    final displayName = user['display_name'] ?? 'Unknown User';
    final email = user['email'] ?? 'No email';
    final city = user['city'] ?? 'Not specified';
    final role = user['type'] ?? 'user'; // Changed from 'role' to 'type'
    final userId = user['user_id'] ?? '';

    return Scaffold(
      appBar: AppBar(
        title: Text(
          'User Details',
          style: GoogleFonts.poppins(
            fontWeight: FontWeight.w600,
          ),
        ),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () {
            setState(() {
              _selectedUser = null;
            });
          },
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // User Header
            Center(
              child: Column(
                children: [
                  Container(
                    width: 100,
                    height: 100,
                    decoration: BoxDecoration(
                      color: role == 'restaurant'
                          ? Colors.blue.shade50
                          : Colors.orange.shade50,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      role == 'restaurant'
                          ? Icons.restaurant_rounded
                          : Icons.volunteer_activism_rounded,
                      size: 40,
                      color: role == 'restaurant' ? Colors.blue : Colors.orange,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    displayName,
                    style: GoogleFonts.poppins(
                      fontSize: 24,
                      fontWeight: FontWeight.w700,
                      color: const Color(0xFF1A237E),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                    decoration: BoxDecoration(
                      color: role == 'restaurant'
                          ? Colors.blue.withOpacity(0.1)
                          : Colors.orange.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: role == 'restaurant'
                            ? Colors.blue
                            : Colors.orange,
                      ),
                    ),
                    child: Text(
                      role.toUpperCase(),
                      style: GoogleFonts.poppins(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: role == 'restaurant' ? Colors.blue : Colors.orange,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 30),

            // User Details
            _buildDetailItem(
              icon: Icons.email_rounded,
              title: 'Email',
              value: email,
            ),
            _buildDetailItem(
              icon: Icons.location_city_rounded,
              title: 'City',
              value: city,
            ),
            _buildDetailItem(
              icon: Icons.calendar_today_rounded,
              title: 'Registration Date',
              value: _formatDateTime(user['created_at']),
            ),
            const SizedBox(height: 30),

            // Action Buttons
            Row(
              children: [
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: () => _approveUser(userId),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.green,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    icon: const Icon(Icons.check_rounded),
                    label: Text(
                      'Approve',
                      style: GoogleFonts.poppins(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: () => _deleteUser(userId),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.red,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    icon: const Icon(Icons.delete_rounded),
                    label: Text(
                      'Delete',
                      style: GoogleFonts.poppins(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDetailItem({
    required IconData icon,
    required String title,
    required String value,
  }) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 12),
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
      child: Row(
        children: [
          Icon(icon, size: 20, color: const Color(0xFF2196F3)),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: GoogleFonts.poppins(
                    fontSize: 12,
                    color: Colors.grey.shade600,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  value,
                  style: GoogleFonts.poppins(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: const Color(0xFF1A237E),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  String _formatDateTime(String dateTime) {
    try {
      final dt = DateTime.parse(dateTime).toLocal();
      return '${dt.day}/${dt.month}/${dt.year} ${dt.hour}:${dt.minute.toString().padLeft(2, '0')}';
    } catch (e) {
      return 'Invalid Date';
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_selectedUser != null) {
      return _buildUserDetail();
    }

    return Scaffold(
      appBar: AppBar(
        centerTitle: true,
        title: Text(
          'Pending Approvals',
          style: GoogleFonts.poppins(
              fontWeight: FontWeight.w600,
              fontSize: 18
          ),
        ),
      ),
      body: _buildPendingUsersList(),
    );
  }
}