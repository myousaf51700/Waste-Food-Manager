import 'dart:io';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:image_picker/image_picker.dart';
import 'package:geolocator/geolocator.dart';
import 'package:lottie/lottie.dart';
import 'package:waste_food_manager/restaurant_screens/restaurant_dashboard.dart';
import '../my_components/custom_snackbar.dart';
import '../services/notification_helper.dart';

class MakeDonation extends StatefulWidget {
  const MakeDonation({super.key});

  @override
  State<MakeDonation> createState() => _MakeDonationState();
}

class _MakeDonationState extends State<MakeDonation> {
  final _formKey = GlobalKey<FormState>();
  final _foodNameController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _quantityController = TextEditingController();
  final _durationController = TextEditingController();
  final _pickupLocationController = TextEditingController();
  final _notesController = TextEditingController();

  final ImagePicker _picker = ImagePicker();
  final supabase = Supabase.instance.client;

  File? _selectedImage;
  Position? _currentPosition;
  bool _isLoading = false;
  bool _locationFetched = false;

  @override
  void dispose() {
    _foodNameController.dispose();
    _descriptionController.dispose();
    _quantityController.dispose();
    _durationController.dispose();
    _pickupLocationController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  String? _validateFoodName(String? value) {
    if (value == null || value.isEmpty) return 'Please enter food name';
    return null;
  }

  String? _validateQuantity(String? value) {
    if (value == null || value.isEmpty) return 'Please enter quantity (kg)';
    final numValue = double.tryParse(value);
    if (numValue == null || numValue <= 0) return 'Enter a valid quantity > 0';
    if (numValue > 999.99) return 'Quantity too large (max 999.99 kg)';
    return null;
  }

  String? _validateDuration(String? value) {
    if (value == null || value.isEmpty) return 'Please enter duration (hours)';
    final intValue = int.tryParse(value);
    if (intValue == null || intValue < 1) return 'Enter a valid integer >= 1';
    if (intValue > 24) return 'Duration too large (max 24 hours)';
    return null;
  }

  String? _validatePickupLocation(String? value) {
    if (value == null || value.isEmpty) return 'Please enter pickup location';
    return null;
  }

  Future<void> _getCurrentLocation() async {
    bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      if (context.mounted) {
        showCustomSnackbar(
          context: context,
          message: 'Please turn on your location!',
          isError: true,
        );
      }
      return;
    }

    LocationPermission permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied) return;
    }

    if (permission == LocationPermission.deniedForever) return;

    try {
      Position position = await Geolocator.getCurrentPosition(desiredAccuracy: LocationAccuracy.high);
      setState(() {
        _currentPosition = position;
        _locationFetched = true;
      });
    } catch (e) {
      if (context.mounted) {
        showCustomSnackbar(
          context: context,
          message: 'Failed to get location: $e',
          isError: true,
        );
      }
    }
  }

  // NEW: Bottom sheet for image selection (same as EditRestaurantProfile)
  Future<void> _pickImage() async {
    final action = await showModalBottomSheet<ImageSource>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (context) => Container(
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.only(
            topLeft: Radius.circular(25),
            topRight: Radius.circular(25),
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.grey.shade300,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(height: 20),
              Text(
                'Choose Image Source',
                style: GoogleFonts.poppins(
                  fontSize: 18,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFF1A237E),
                ),
              ),
              const SizedBox(height: 20),
              Row(
                children: [
                  Expanded(
                    child: _buildImageOption(
                      icon: Icons.camera_alt,
                      title: 'Camera',
                      color: const Color(0xFF26A69A),
                      onTap: () => Navigator.pop(context, ImageSource.camera),
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: _buildImageOption(
                      icon: Icons.photo_library,
                      title: 'Gallery',
                      color: const Color(0xFFFFA726),
                      onTap: () => Navigator.pop(context, ImageSource.gallery),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),
            ],
          ),
        ),
      ),
    );

    if (action != null) {
      final XFile? image = await _picker.pickImage(source: action);
      if (image != null) {
        setState(() {
          _selectedImage = File(image.path);
        });
      }
    }
  }

  Widget _buildImageOption({
    required IconData icon,
    required String title,
    required Color color,
    required VoidCallback onTap,
  }) {
    return Material(
      borderRadius: BorderRadius.circular(16),
      color: color.withOpacity(0.1),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: const EdgeInsets.all(20),
          child: Column(
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: color,
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, color: Colors.white, size: 24),
              ),
              const SizedBox(height: 8),
              Text(
                title,
                style: GoogleFonts.poppins(
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                  color: color,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<String> _fetchRestaurantName(String userId) async {
    try {
      final response = await supabase
          .from('restaurant_profiles')
          .select('display_name')
          .eq('user_id', userId)
          .single();

      return response['display_name'] ?? 'Local Restaurant';
    } catch (e) {
      return 'Local Restaurant';
    }
  }

  Future<void> _submitDonation() async {
    if (!_formKey.currentState!.validate()) return;
    if (!_locationFetched) {
      if (context.mounted) {
        showCustomSnackbar(
          context: context,
          message: 'Please fetch your location first.',
          isError: true,
        );
      }
      return;
    }

    if (supabase.auth.currentUser == null) {
      if (context.mounted) {
        showCustomSnackbar(
          context: context,
          message: 'Please log in to submit donations.',
          isError: true,
        );
      }
      return;
    }

    setState(() => _isLoading = true);

    String? imageUrl;
    if (_selectedImage != null) {
      try {
        final String fileName = '${supabase.auth.currentUser!.id}_${DateTime.now().millisecondsSinceEpoch}.jpg';
        await supabase.storage.from('food-images').upload(fileName, _selectedImage!);
        imageUrl = supabase.storage.from('food-images').getPublicUrl(fileName);
      } catch (e) {
        if (context.mounted) {
          showCustomSnackbar(
            context: context,
            message: 'Image upload failed: $e',
            isError: true,
          );
        }
        if (mounted) setState(() => _isLoading = false);
        return;
      }
    }

    try {
      final response = await supabase.rpc('create_donation', params: {
        'p_user_id': supabase.auth.currentUser!.id,
        'p_food_name': _foodNameController.text,
        'p_food_description': _descriptionController.text.isEmpty ? null : _descriptionController.text,
        'p_quantity_kg': double.parse(_quantityController.text),
        'p_available_duration_hours': int.parse(_durationController.text),
        'p_pickup_location': _pickupLocationController.text,
        'p_latitude': _currentPosition!.latitude,
        'p_longitude': _currentPosition!.longitude,
        'p_food_image_url': imageUrl,
        'p_notes': _notesController.text.isEmpty ? null : _notesController.text,
      });

      final restaurantName = await _fetchRestaurantName(supabase.auth.currentUser!.id);

      // NEW: Insert notification into notifications table
      try {
        await supabase.from('notifications').insert({
          'restaurant_name': restaurantName,
          'notification_title': 'New Food Donation!',
          'message': '${restaurantName} has donated ${_foodNameController.text}. Quantity: ${_quantityController.text} kg. Available for ${_durationController.text} hours.',
          'donation_name': _foodNameController.text,
          'image_url': imageUrl,
          'quantity_kg': double.parse(_quantityController.text),
          'pickup_location': _pickupLocationController.text,
          'created_at': DateTime.now().toUtc().toIso8601String(),
          'notification_type': 'Notification',
        });
      } catch (e) {
        print('Failed to insert notification: $e');
        // Continue with the process even if notification insertion fails
      }

      await OneSignalNotificationHelper.sendDonationNotification(
        foodName: _foodNameController.text,
        restaurantId: supabase.auth.currentUser!.id,
        restaurantName: restaurantName,
        location: _pickupLocationController.text,
        quantity: double.parse(_quantityController.text),
      );

      if (context.mounted) {
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(builder: (context) => const RestaurantDashboard()),
        );
      }
    } catch (e) {
      if (context.mounted) {
        showCustomSnackbar(
          context: context,
          message: 'Submission failed: $e',
          isError: true,
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    const double horizontalPadding = 24.0;
    const double verticalSpacing = 16.0;

    return Scaffold(
      backgroundColor: const Color(0xffF0F4F3),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: EdgeInsets.symmetric(horizontal: horizontalPadding),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(height: 30),

                // Food Name
                TextFormField(
                  controller: _foodNameController,
                  decoration: InputDecoration(
                    hintText: "Food Name",
                    hintStyle: GoogleFonts.poppins(fontWeight: FontWeight.w300, fontSize: 13, color: const Color(0xff000000)),
                    filled: true,
                    fillColor: const Color(0xffFFFFFF),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(50), borderSide: BorderSide.none),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
                  ),
                  validator: _validateFoodName,
                  enabled: !_isLoading,
                ),
                const SizedBox(height: verticalSpacing),

                // Quantity
                TextFormField(
                  controller: _quantityController,
                  keyboardType: TextInputType.numberWithOptions(decimal: true),
                  decoration: InputDecoration(
                    hintText: "Quantity (kg)",
                    hintStyle: GoogleFonts.poppins(fontWeight: FontWeight.w300, fontSize: 13, color: const Color(0xff000000)),
                    filled: true,
                    fillColor: const Color(0xffFFFFFF),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(50), borderSide: BorderSide.none),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
                  ),
                  validator: _validateQuantity,
                  enabled: !_isLoading,
                ),
                const SizedBox(height: verticalSpacing),

                // Available Duration
                TextFormField(
                  controller: _durationController,
                  keyboardType: TextInputType.number,
                  decoration: InputDecoration(
                    hintText: "Available Duration (hours, e.g., 3)",
                    hintStyle: GoogleFonts.poppins(fontWeight: FontWeight.w300, fontSize: 13, color: const Color(0xff000000)),
                    filled: true,
                    fillColor: const Color(0xffFFFFFF),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(50), borderSide: BorderSide.none),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
                  ),
                  validator: _validateDuration,
                  enabled: !_isLoading,
                ),
                const SizedBox(height: verticalSpacing),

                // Pickup Location
                TextFormField(
                  controller: _pickupLocationController,
                  decoration: InputDecoration(
                    hintText: "Pickup Location (e.g., Back Door)",
                    hintStyle: GoogleFonts.poppins(fontWeight: FontWeight.w300, fontSize: 13, color: const Color(0xff000000)),
                    filled: true,
                    fillColor: const Color(0xffFFFFFF),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(50), borderSide: BorderSide.none),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
                  ),
                  validator: _validatePickupLocation,
                  enabled: !_isLoading,
                ),
                const SizedBox(height: verticalSpacing),

                // Food Description
                TextFormField(
                  controller: _descriptionController,
                  maxLines: 2,
                  decoration: InputDecoration(
                    hintText: "Food Description",
                    hintStyle: GoogleFonts.poppins(fontWeight: FontWeight.w300, fontSize: 13, color: const Color(0xff000000)),
                    filled: true,
                    fillColor: const Color(0xffFFFFFF),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(50), borderSide: BorderSide.none),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
                  ),
                  enabled: !_isLoading,
                ),
                const SizedBox(height: verticalSpacing),

                // Instructions (Notes)
                TextFormField(
                  controller: _notesController,
                  maxLines: 3,
                  decoration: InputDecoration(
                    hintText: "Instructions (optional)",
                    hintStyle: GoogleFonts.poppins(fontWeight: FontWeight.w300, fontSize: 13, color: const Color(0xff000000)),
                    filled: true,
                    fillColor: const Color(0xffFFFFFF),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(50), borderSide: BorderSide.none),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 20),
                  ),
                  enabled: !_isLoading,
                ),
                const SizedBox(height: verticalSpacing),

                // Buttons Row
                Row(
                  children: [
                    Expanded(
                      child: ElevatedButton(
                        onPressed: _isLoading ? null : _getCurrentLocation,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.white,
                          foregroundColor: Colors.black,
                          elevation: 2,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                          padding: const EdgeInsets.symmetric(vertical: 8),
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Lottie.asset(
                              'assets/images/location.json',
                              height: 30,
                              width: 30,
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Location',
                              style: GoogleFonts.poppins(fontSize: 12, fontWeight: FontWeight.w500),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: ElevatedButton(
                        onPressed: _isLoading ? null : _pickImage, // Now uses bottom sheet
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.white,
                          foregroundColor: Colors.black,
                          elevation: 2,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                          padding: const EdgeInsets.symmetric(vertical: 8),
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.camera_alt, size: 30, color: Colors.black),
                            const SizedBox(height: 4),
                            Text(
                              'Image',
                              style: GoogleFonts.poppins(fontSize: 12, fontWeight: FontWeight.w500),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),

                // Location coordinates display
                if (_currentPosition != null)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8.0),
                    child: Text(
                      'Lat: ${_currentPosition!.latitude.toStringAsFixed(6)}, Long: ${_currentPosition!.longitude.toStringAsFixed(6)}',
                      style: GoogleFonts.poppins(fontSize: 12, color: Colors.grey),
                    ),
                  ),

                // Selected image preview
                if (_selectedImage != null)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8.0),
                    child: Center(
                      child: Image.file(_selectedImage!, height: 200, fit: BoxFit.cover),
                    ),
                  ),

                const SizedBox(height: 24),

                // Submit Button
                Center(
                  child: SizedBox(
                    width: double.infinity,
                    height: 55,
                    child: ElevatedButton(
                      onPressed: _isLoading ? null : _submitDonation,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xff8FE1D7),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(50)),
                      ),
                      child: _isLoading
                          ? SizedBox(
                        width: 60,
                        height: 60,
                        child: Lottie.asset(
                          'assets/images/loading.json',
                          repeat: true,
                          fit: BoxFit.contain,
                        ),
                      )
                          : Text(
                        "Submit Donation",
                        style: GoogleFonts.poppins(fontSize: 15, color: const Color(0xff000000)),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 32),
              ],
            ),
          ),
        ),
      ),
    );
  }
}