import 'dart:async';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:lottie/lottie.dart';

import '../my_components/custom_snackbar.dart';

class AdminNgosScreen extends StatefulWidget {
  const AdminNgosScreen({super.key});

  @override
  State<AdminNgosScreen> createState() => _AdminNgosScreenState();
}

class _AdminNgosScreenState extends State<AdminNgosScreen> {
  final SupabaseClient _supabase = Supabase.instance.client;
  List<Map<String, dynamic>> _ngos = [];
  Map<String, dynamic>? _selectedNgo;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _fetchNgos();
  }

  Future<void> _fetchNgos() async {
    try {
      setState(() => _isLoading = true);

      // Get permitted NGO users
      final userRoles = await _supabase
          .from('user_roles')
          .select('*')
          .eq('role', 'ngo')
          .eq('permitted', true)
          .order('created_at', ascending: false);

      final ngos = <Map<String, dynamic>>[];

      for (final role in userRoles) {
        final userId = role['user_id'];

        // Get user profile
        final userProfile = await _supabase
            .from('user_profiles')
            .select('*')
            .eq('user_id', userId)
            .maybeSingle();

        // Get NGO profile
        final ngoProfile = await _supabase
            .from('ngo_profiles')
            .select('*')
            .eq('user_id', userId)
            .maybeSingle();

        ngos.add({
          ...role,
          'user_profiles': userProfile ?? {},
          'ngo_profiles': ngoProfile ?? {},
        });
      }

      if (mounted) {
        setState(() {
          _ngos = ngos;
          _isLoading = false;
        });
      }
    } catch (e) {
      debugPrint('Error fetching NGOs: $e');
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  Future<void> _deleteUser(String userId, String userName) async {
    try {
      // Show confirmation dialog
      final bool? confirm = await showDialog(
        context: context,
        builder: (BuildContext context) {
          return AlertDialog(
            title: Text(
              'Delete NGO',
              style: GoogleFonts.poppins(
                fontWeight: FontWeight.w600,
                color: Colors.red,
              ),
            ),
            content: Text(
              'Are you sure you want to delete "$userName"? This action cannot be undone and will permanently remove all NGO data.',
              style: GoogleFonts.poppins(),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(context).pop(false),
                child: Text(
                  'Cancel',
                  style: GoogleFonts.poppins(color: Colors.grey),
                ),
              ),
              TextButton(
                onPressed: () => Navigator.of(context).pop(true),
                child: Text(
                  'Delete',
                  style: GoogleFonts.poppins(color: Colors.red),
                ),
              ),
            ],
          );
        },
      );

      if (confirm != true) return;

      // Show loading indicator
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (context) => const Center(
          child: CircularProgressIndicator(),
        ),
      );

      // Call the edge function to delete the user
      final response = await _supabase.functions.invoke(
        'delete-user',
        body: {'target_user_id': userId},
      );

      // Hide loading indicator
      if (mounted) Navigator.of(context).pop();

      // final error = response.error;
      // if (error != null) {
      //   if (mounted) {
      //     ScaffoldMessenger.of(context).showSnackBar(
      //       SnackBar(
      //         content: Text(
      //           'Failed to delete NGO: ${error.message}',
      //           style: GoogleFonts.poppins(),
      //         ),
      //         backgroundColor: Colors.red,
      //       ),
      //     );
      //   }
      //   return;
      // }

      // Show success message
      if (mounted) {
        showCustomSnackbar(
          context: context,
          message: 'NGO "$userName" deleted successfully',
          isError: false,
        );
      }

      // Refresh the NGOs list and close detail view
      if (mounted) {
        setState(() {
          _selectedNgo = null;
        });
        await _fetchNgos();
      }
    } catch (e) {
      // Hide loading indicator
      if (mounted) Navigator.of(context).pop();

      debugPrint('Error deleting NGO: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Error deleting NGO: $e',
              style: GoogleFonts.poppins(),
            ),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  Widget _buildNgosList() {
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
              'Loading NGOs...',
              style: GoogleFonts.poppins(
                color: Colors.grey,
                fontSize: 16,
              ),
            ),
          ],
        ),
      );
    }

    if (_ngos.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.volunteer_activism_rounded,
              size: 80,
              color: Colors.grey.shade300,
            ),
            const SizedBox(height: 16),
            Text(
              "No NGOs Found",
              style: GoogleFonts.poppins(
                fontSize: 20,
                fontWeight: FontWeight.w600,
                color: Colors.grey.shade600,
              ),
            ),
          ],
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: _fetchNgos,
      child: ListView.builder(
        padding: const EdgeInsets.all(16),
        itemCount: _ngos.length,
        itemBuilder: (context, index) {
          final ngo = _ngos[index];
          final profile = ngo['user_profiles'] is Map
              ? ngo['user_profiles'] as Map<String, dynamic>
              : {};
          final ngoProfile = ngo['ngo_profiles'] is Map
              ? ngo['ngo_profiles'] as Map<String, dynamic>
              : {};

          final name = ngoProfile['name'] ?? 'Unknown NGO';
          final city = profile['city'] ?? 'Unknown City';
          final profilePic = profile['profile_pic_url'];

          return Card(
            margin: const EdgeInsets.only(bottom: 12),
            elevation: 4,
            color: Colors.white,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(15),
            ),
            child: ListTile(
              leading: Container(
                width: 50,
                height: 50,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.orange.shade50,
                ),
                child: profilePic != null && profilePic.isNotEmpty
                    ? ClipOval(
                  child: CachedNetworkImage(
                    imageUrl: profilePic,
                    fit: BoxFit.cover,
                    placeholder: (context, url) => Container(
                      color: Colors.grey.shade200,
                      child: const Icon(Icons.volunteer_activism_rounded, color: Colors.grey),
                    ),
                    errorWidget: (context, url, error) => const Icon(Icons.volunteer_activism_rounded),
                  ),
                )
                    : const Icon(Icons.volunteer_activism_rounded, color: Colors.orange),
              ),
              title: Text(
                name,
                style: GoogleFonts.poppins(
                  fontWeight: FontWeight.w600,
                ),
              ),
              subtitle: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    city,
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
                  _selectedNgo = ngo;
                });
              },
            ),
          );
        },
      ),
    );
  }

  Widget _buildNgoDetail() {
    if (_selectedNgo == null) return const SizedBox();

    final ngo = _selectedNgo!;
    final profile = ngo['user_profiles'] is Map
        ? ngo['user_profiles'] as Map<String, dynamic>
        : {};
    final ngoProfile = ngo['ngo_profiles'] is Map
        ? ngo['ngo_profiles'] as Map<String, dynamic>
        : {};

    final name = ngoProfile['name'] ?? 'Unknown NGO';
    final license = ngoProfile['license'] ?? 'Not specified';
    final missionVision = ngoProfile['mission_vision'] ?? 'Not specified';
    final phone = profile['phone'] ?? 'Not specified';
    final city = profile['city'] ?? 'Unknown City';
    final profilePic = profile['profile_pic_url'];
    final userId = ngo['user_id'];

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () {
            setState(() {
              _selectedNgo = null;
            });
          },
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // NGO Header
            Center(
              child: Column(
                children: [
                  Container(
                    width: 120,
                    height: 120,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(color: Colors.white, width: 4),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withOpacity(0.1),
                          blurRadius: 8,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                    child: ClipOval(
                      child: profilePic != null && profilePic.isNotEmpty
                          ? CachedNetworkImage(
                        imageUrl: profilePic,
                        fit: BoxFit.cover,
                        placeholder: (context, url) => Container(
                          color: Colors.grey.shade200,
                          child: const Center(child: CircularProgressIndicator()),
                        ),
                        errorWidget: (context, url, error) => _buildDefaultAvatar(),
                      )
                          : _buildDefaultAvatar(),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    name,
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
                      color: Colors.orange.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: Colors.orange),
                    ),
                    child: Text(
                      'NON-GOVERNMENT ORGANIZATION',
                      style: GoogleFonts.poppins(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: Colors.orange,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 30),

            // Contact Information
            _buildSection(
              icon: Icons.contact_mail_rounded,
              title: 'Contact Information',
              children: [
                _buildDetailRow(
                  icon: Icons.phone_rounded,
                  label: 'Phone',
                  value: phone,
                ),
                _buildDetailRow(
                  icon: Icons.location_city_rounded,
                  label: 'City',
                  value: city,
                ),
                _buildDetailRow(
                  icon: Icons.vpn_key_rounded,
                  label: 'User ID',
                  value: userId,
                  isMultiLine: true,
                ),
              ],
            ),
            const SizedBox(height: 20),

            // NGO Information
            _buildSection(
              icon: Icons.business_rounded,
              title: 'NGO Information',
              children: [
                _buildDetailRow(
                  icon: Icons.badge_rounded,
                  label: 'License Number',
                  value: license,
                ),
                const SizedBox(height: 12),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(Icons.rounded_corner_sharp, size: 20, color: Colors.grey.shade600),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Mission & Vision',
                            style: GoogleFonts.poppins(
                              fontSize: 12,
                              color: Colors.grey.shade600,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            missionVision,
                            style: GoogleFonts.poppins(
                              fontSize: 16,
                              fontWeight: FontWeight.w500,
                              color: const Color(0xFF1A237E),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ),

            // Danger Zone
            const SizedBox(height: 30),
            _buildSection(
              icon: Icons.warning_rounded,
              title: 'Admin Actions',
              children: [
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      icon: const Icon(Icons.delete_forever, size: 20),
                      label: Text(
                        'Delete This NGO',
                        style: GoogleFonts.poppins(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.red,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      onPressed: () => _deleteUser(userId, name),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'This will permanently delete the NGO account and all associated data. This action cannot be undone.',
                  style: GoogleFonts.poppins(
                    fontSize: 12,
                    color: Colors.grey.shade600,
                  ),
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDefaultAvatar() {
    return Container(
      color: Colors.orange.shade50,
      child: const Icon(
        Icons.volunteer_activism_rounded,
        size: 50,
        color: Colors.orange,
      ),
    );
  }

  Widget _buildSection({
    required IconData icon,
    required String title,
    required List<Widget> children,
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
                  fontSize: 18,
                  fontWeight: FontWeight.w600,
                  color: const Color(0xFF1A237E),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          ...children,
        ],
      ),
    );
  }

  Widget _buildDetailRow({
    required IconData icon,
    required String label,
    required String value,
    bool isMultiLine = false,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        crossAxisAlignment: isMultiLine ? CrossAxisAlignment.start : CrossAxisAlignment.center,
        children: [
          Icon(icon, size: 20, color: Colors.grey.shade600),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: GoogleFonts.poppins(
                    fontSize: 12,
                    color: Colors.grey.shade600,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  value,
                  style: GoogleFonts.poppins(
                    fontSize: 16,
                    fontWeight: FontWeight.w500,
                    color: const Color(0xFF1A237E),
                  ),
                  maxLines: isMultiLine ? null : 1,
                  overflow: isMultiLine ? TextOverflow.visible : TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_selectedNgo != null) {
      return _buildNgoDetail();
    }

    return Scaffold(
      body: _buildNgosList(),
    );
  }
}