import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../my_components/custom_snackbar.dart';
import '../my_components/round_button.dart';

class Complaints extends StatefulWidget {
  const Complaints({super.key});

  @override
  State<Complaints> createState() => _ComplaintsState();
}

class _ComplaintsState extends State<Complaints> {
  final TextEditingController _titleController = TextEditingController();
  final TextEditingController _descriptionController = TextEditingController();
  final _formKey = GlobalKey<FormState>();
  bool _isLoading = false;
  final SupabaseClient _supabase = Supabase.instance.client;

  // Function to get current user's name from either ngo_profiles or restaurant_profiles
  Future<String?> _getCurrentUserName() async {
    try {
      final currentUserId = _supabase.auth.currentUser?.id;
      if (currentUserId == null) return null;

      // First try to find in restaurant_profiles
      try {
        final restaurantResponse = await _supabase
            .from('restaurant_profiles')
            .select('display_name')
            .eq('user_id', currentUserId)
            .single();

        if (restaurantResponse['display_name'] != null) {
          return restaurantResponse['display_name'] as String;
        }
      } catch (e) {
        // User not found in restaurant_profiles, continue to check ngo_profiles
        print('User not found in restaurant_profiles: $e');
      }

      // Try ngo_profiles
      try {
        final ngoResponse = await _supabase
            .from('ngo_profiles')
            .select('name')
            .eq('user_id', currentUserId)
            .single();

        if (ngoResponse['name'] != null) {
          return ngoResponse['name'] as String;
        }
      } catch (e) {
        // User not found in ngo_profiles
        print('User not found in ngo_profiles: $e');
      }

      return null; // User not found in either table
    } catch (e) {
      print('Error fetching user name: $e');
      return null;
    }
  }

  void _submitComplaint() async {
    if (_formKey.currentState!.validate()) {
      setState(() {
        _isLoading = true;
      });

      try {
        // Get current user's name
        final String? userName = await _getCurrentUserName();

        if (userName == null) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Error: Could not find user profile'),
              backgroundColor: Colors.red,
            ),
          );
          setState(() {
            _isLoading = false;
          });
          return;
        }

        // Insert complaint into notifications table
        await _supabase.from('notifications').insert({
          'restaurant_name': userName, // Using restaurant_name column for the user's name
          'notification_title': _titleController.text.trim(),
          'message': _descriptionController.text.trim(),
          'notification_type': 'Complaint', // Adding complaint type
          'created_at': DateTime.now().toIso8601String(),
        });

        // Clear form and show success message
        _titleController.clear();
        _descriptionController.clear();
        showCustomSnackbar(
          context: context,
          message: 'Complaint submitted successfully!',
        );
        Navigator.pop(context);
      } catch (e) {
        print('Error submitting complaint: $e');
        showCustomSnackbar(
          context: context,
          message: 'Failed to submit complaint!',
        );
      } finally {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24.0),
        child: Form(
          key: _formKey,
          child: Padding(
            padding: const EdgeInsets.only(top: 28.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Header Section
                _buildHeaderSection(),
                const SizedBox(height: 32),

                // Complaint Title Field
                _buildTitleField(),
                const SizedBox(height: 24),

                // Description Field
                _buildDescriptionField(),
                const SizedBox(height: 40),

                // Submit Button
                RoundWhiteButton(
                  title: 'Submit Complaint',
                  loading: _isLoading,
                  onTap: _submitComplaint,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildHeaderSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 60,
          height: 60,
          decoration: BoxDecoration(
            color: Color(0xff8FE1D7),
            shape: BoxShape.circle,
          ),
          child: Icon(
            Icons.report_problem_outlined,
            color: Color(0xff0662aa),
            size: 32,
          ),
        ),
        const SizedBox(height: 16),
        Text(
          'Report an Issue',
          style: TextStyle(
            color: Colors.black,
            fontFamily: 'RubikRegular',
            fontSize: 28,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          'Please provide detailed information about your complaint. Our team will review it and take appropriate action.',
          style: TextStyle(
            color: Colors.grey[600],
            fontFamily: 'RubikRegular',
            fontSize: 16,
            height: 1.5,
          ),
        ),
      ],
    );
  }

  Widget _buildTitleField() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Complaint Title',
          style: TextStyle(
            color: Colors.black87,
            fontFamily: 'RubikRegular',
            fontSize: 16,
            fontWeight: FontWeight.w500,
          ),
        ),
        const SizedBox(height: 8),
        Container(
          decoration: BoxDecoration(
            color: Colors.grey[50],
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: Colors.grey[300]!),
          ),
          child: TextFormField(
            controller: _titleController,
            validator: (value) {
              if (value == null || value.isEmpty) {
                return 'Please enter a title for your complaint';
              }
              if (value.length < 5) {
                return 'Title should be at least 5 characters long';
              }
              return null;
            },
            decoration: InputDecoration(
              hintText: 'Enter a brief title for your complaint',
              hintStyle: TextStyle(
                color: Colors.grey[500],
                fontFamily: 'RubikRegular',
              ),
              border: InputBorder.none,
              contentPadding: EdgeInsets.symmetric(horizontal: 16, vertical: 16),
              prefixIcon: Icon(Icons.title, color: Color(0xff0662aa)),
              errorStyle: TextStyle(
                fontFamily: 'RubikRegular',
              ),
            ),
            style: TextStyle(
              fontFamily: 'RubikRegular',
              fontSize: 16,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildDescriptionField() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Description',
          style: TextStyle(
            color: Colors.black87,
            fontFamily: 'RubikRegular',
            fontSize: 16,
            fontWeight: FontWeight.w500,
          ),
        ),
        const SizedBox(height: 8),
        Container(
          decoration: BoxDecoration(
            color: Colors.grey[50],
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: Colors.grey[300]!),
          ),
          child: TextFormField(
            controller: _descriptionController,
            validator: (value) {
              if (value == null || value.isEmpty) {
                return 'Please describe your complaint in detail';
              }
              if (value.length < 20) {
                return 'Description should be at least 20 characters long';
              }
              return null;
            },
            maxLines: 6,
            decoration: InputDecoration(
              hintText: 'Provide detailed information about your complaint...',
              hintStyle: TextStyle(
                color: Colors.grey[500],
                fontFamily: 'RubikRegular',
              ),
              border: InputBorder.none,
              contentPadding: EdgeInsets.symmetric(horizontal: 16, vertical: 16),
              alignLabelWithHint: true,
              errorStyle: TextStyle(
                fontFamily: 'RubikRegular',
              ),
            ),
            style: TextStyle(
              fontFamily: 'RubikRegular',
              fontSize: 16,
            ),
          ),
        ),
        const SizedBox(height: 8),
        Text(
          'Please be specific and include relevant details to help us understand your concern better.',
          style: TextStyle(
            color: Colors.grey[600],
            fontFamily: 'RubikRegular',
            fontSize: 12,
          ),
        ),
      ],
    );
  }

  @override
  void dispose() {
    _titleController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }
}