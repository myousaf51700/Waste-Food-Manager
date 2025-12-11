// restaurant_screens/edit_restaurant_profile.dart
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:image_picker/image_picker.dart';
import 'package:uuid/uuid.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:google_fonts/google_fonts.dart';
import '../my_components/custom_snackbar.dart';

class EditRestaurantProfile extends StatefulWidget {
  const EditRestaurantProfile({super.key});

  @override
  State<EditRestaurantProfile> createState() => _EditRestaurantProfileState();
}

class _EditRestaurantProfileState extends State<EditRestaurantProfile> {
  final supabase = Supabase.instance.client;
  final _nameController = TextEditingController();
  final _phoneController = TextEditingController();
  final _addressController = TextEditingController();

  String? currentBackgroundUrl;
  String? currentLogoUrl;
  String currentDisplayName = '';
  String currentPhone = '';
  String currentAddress = '';

  File? _pickedBackground;
  File? _pickedLogo;

  bool isLoading = true;
  bool isSaving = false;

  final ImagePicker _picker = ImagePicker();
  final uuid = const Uuid();

  @override
  void initState() {
    super.initState();
    _fetchProfileData();
  }

  Future<void> _fetchProfileData() async {
    setState(() => isLoading = true);
    try {
      final userId = supabase.auth.currentUser?.id;
      if (userId == null) return;

      final userProfileResponse = await supabase
          .from('user_profiles')
          .select('profile_pic_url, background_pic_url, phone')
          .eq('user_id', userId)
          .single();

      currentLogoUrl = userProfileResponse['profile_pic_url'] as String?;
      currentBackgroundUrl = userProfileResponse['background_pic_url'] as String?;
      currentPhone = userProfileResponse['phone'] as String? ?? '';

      _phoneController.text = currentPhone;

      final restaurantProfileResponse = await supabase
          .from('restaurant_profiles')
          .select('display_name, address')
          .eq('user_id', userId)
          .single();

      currentDisplayName = restaurantProfileResponse['display_name'] as String? ?? '';
      currentAddress = restaurantProfileResponse['address'] as String? ?? '';

      _nameController.text = currentDisplayName;
      _addressController.text = currentAddress;
    } catch (e) {
      debugPrint('Error fetching profile: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error loading profile: $e')),
        );
      }
    } finally {
      if (mounted) {
        setState(() => isLoading = false);
      }
    }
  }

  Future<void> _pickImage(bool isBackground) async {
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
                  color: const Color(0xFF1A237E),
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
          if (isBackground) {
            _pickedBackground = File(image.path);
          } else {
            _pickedLogo = File(image.path);
          }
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

  String? _getFileNameFromUrl(String? url) {
    if (url == null || url.isEmpty) return null;
    final uri = Uri.parse(url);
    final pathSegments = uri.pathSegments;
    if (pathSegments.length >= 4 &&
        pathSegments[2] == 'public' &&
        pathSegments[3] == 'images_bucket') {
      return pathSegments.length > 4 ? pathSegments[4] : null;
    }
    return null;
  }

  Future<String?> _uploadImage(File imageFile, String type) async {
    try {
      final fileName = '${uuid.v4()}_${DateTime.now().millisecondsSinceEpoch}.jpg';
      await supabase.storage.from('images_bucket').upload(fileName, imageFile);
      final publicUrl = supabase.storage.from('images_bucket').getPublicUrl(fileName);
      return publicUrl;
    } catch (e) {
      debugPrint('Upload error: $e');
      return null;
    }
  }

  Future<void> _deleteImage(String fileName) async {
    try {
      await supabase.storage.from('images_bucket').remove([fileName]);
      debugPrint('Deleted file: $fileName');
    } catch (e) {
      debugPrint('Delete error: $e');
    }
  }

  Future<void> _saveProfile() async {
    if (isSaving) return;
    setState(() => isSaving = true);

    try {
      final userId = supabase.auth.currentUser?.id;
      if (userId == null) return;

      String? newBackgroundUrl = currentBackgroundUrl;
      if (_pickedBackground != null) {
        if (currentBackgroundUrl != null) {
          final oldBackgroundFileName = _getFileNameFromUrl(currentBackgroundUrl);
          if (oldBackgroundFileName != null) {
            await _deleteImage(oldBackgroundFileName);
          }
        }
        newBackgroundUrl = await _uploadImage(_pickedBackground!, 'background');
        if (newBackgroundUrl == null) throw Exception('Failed to upload background');
      }

      String? newLogoUrl = currentLogoUrl;
      if (_pickedLogo != null) {
        if (currentLogoUrl != null) {
          final oldLogoFileName = _getFileNameFromUrl(currentLogoUrl);
          if (oldLogoFileName != null) {
            await _deleteImage(oldLogoFileName);
          }
        }
        newLogoUrl = await _uploadImage(_pickedLogo!, 'logo');
        if (newLogoUrl == null) throw Exception('Failed to upload logo');
      }

      await supabase.from('user_profiles').update({
        'background_pic_url': newBackgroundUrl,
        'profile_pic_url': newLogoUrl,
        'phone': _phoneController.text.trim(),
      }).eq('user_id', userId);

      await supabase.from('restaurant_profiles').update({
        'display_name': _nameController.text.trim(),
        'address': _addressController.text.trim(),
      }).eq('user_id', userId);

      if (mounted) {
        showCustomSnackbar(
          context: context,
          message: 'Profile Updated Successfully!',
        );
        Navigator.of(context).pop();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error saving profile: $e')),
        );
      }
    } finally {
      if (mounted) {
        setState(() => isSaving = false);
      }
    }
  }

  ImageProvider _getBackgroundImage() {
    if (_pickedBackground != null) {
      return FileImage(_pickedBackground!);
    }
    if (currentBackgroundUrl != null && currentBackgroundUrl!.isNotEmpty) {
      return CachedNetworkImageProvider(currentBackgroundUrl!);
    }
    return const AssetImage('assets/images/rest.jpg');
  }

  ImageProvider _getLogoImage() {
    if (_pickedLogo != null) {
      return FileImage(_pickedLogo!);
    }
    if (currentLogoUrl != null && currentLogoUrl!.isNotEmpty) {
      return CachedNetworkImageProvider(currentLogoUrl!);
    }
    return const AssetImage('assets/images/profile.jpg');
  }

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    _addressController.dispose();
    super.dispose();
  }

  Widget _buildImageSection() {
    return Column(
      children: [
        // Background Image Section
        Container(
          width: double.infinity,
          height: 180,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.1),
                blurRadius: 10,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Stack(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(20),
                child: Container(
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
                          Colors.black.withOpacity(0.3),
                          Colors.transparent,
                          Colors.black.withOpacity(0.1),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              Positioned(
                bottom: 12,
                right: 12,
                child: Container(
                  decoration: BoxDecoration(
                    color: Colors.white,
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.2),
                        blurRadius: 8,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  child: IconButton(
                    onPressed: () => _pickImage(true),
                    icon: const Icon(Icons.camera_alt_rounded, color: Color(0xFF26A69A), size: 24),
                  ),
                ),
              ),
              const Positioned(
                top: 12,
                left: 12,
                child: Text(
                  'Cover Photo',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),

        // Logo Section
        Stack(
          children: [
            Container(
              width: 120,
              height: 120,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: Colors.white, width: 4),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.15),
                    blurRadius: 12,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: ClipOval(
                child: Container(
                  decoration: BoxDecoration(
                    image: DecorationImage(
                      image: _getLogoImage(),
                      fit: BoxFit.cover,
                    ),
                  ),
                ),
              ),
            ),
            Positioned(
              bottom: 0,
              right: 0,
              child: Container(
                decoration: BoxDecoration(
                  color: const Color(0xFFFFA726),
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.2),
                      blurRadius: 6,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                child: IconButton(
                  onPressed: () => _pickImage(false),
                  icon: const Icon(Icons.camera_alt_rounded, color: Colors.white, size: 20),
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(minWidth: 40, minHeight: 40),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildInputField({
    required String label,
    required TextEditingController controller,
    int maxLines = 1,
    TextInputType keyboardType = TextInputType.text,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: GoogleFonts.poppins(
            fontSize: 16,
            fontWeight: FontWeight.w600,
            color: const Color(0xFF1A237E),
          ),
        ),
        const SizedBox(height: 8),
        Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.05),
                blurRadius: 8,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: TextFormField(
            controller: controller,
            maxLines: maxLines,
            keyboardType: keyboardType,
            style: GoogleFonts.poppins(
              fontSize: 15,
              fontWeight: FontWeight.w500,
              color: Colors.black87,
            ),
            decoration: InputDecoration(
              hintText: 'Enter $label',
              hintStyle: GoogleFonts.poppins(
                fontWeight: FontWeight.w400,
                fontSize: 14,
                color: Colors.grey.shade600,
              ),
              filled: true,
              fillColor: Colors.white,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(16),
                borderSide: BorderSide.none,
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(16),
                borderSide: BorderSide.none,
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(16),
                borderSide: const BorderSide(color: Color(0xFF26A69A), width: 2),
              ),
              contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
            ),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      body: SafeArea(
        child: isLoading
            ? _buildLoadingScreen()
            : CustomScrollView(
          slivers: [
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: Column(
                  children: [
                    const SizedBox(height: 20),
                    _buildImageSection(),
                    const SizedBox(height: 32),
                    _buildInputField(label: '  Name', controller: _nameController),
                    const SizedBox(height: 20),
                    _buildInputField(
                      label: '  Phone Number',
                      controller: _phoneController,
                      keyboardType: TextInputType.phone,
                    ),
                    const SizedBox(height: 20),
                    _buildInputField(
                      label: '  Address',
                      controller: _addressController,
                      maxLines: 3,
                    ),
                    const SizedBox(height: 40),
                    Container(
                      width: double.infinity,
                      height: 56,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(16),
                        boxShadow: [
                          BoxShadow(
                            color: const Color(0xFF26A69A).withOpacity(0.3),
                            blurRadius: 15,
                            offset: const Offset(0, 8),
                          ),
                        ],
                      ),
                      child: ElevatedButton(
                        onPressed: isSaving ? null : _saveProfile,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF26A69A),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                          ),
                          elevation: 0,
                        ),
                        child: isSaving
                            ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                          ),
                        )
                            : Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const Icon(Icons.restaurant_rounded, color: Colors.white, size: 20),
                            const SizedBox(width: 8),
                            Text(
                              "Save Changes",
                              style: GoogleFonts.poppins(
                                fontSize: 16,
                                fontWeight: FontWeight.w600,
                                color: Colors.white,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 40),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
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
                colors: [Color(0xFF26A69A), Color(0xFF00897B)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(20),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFF26A69A).withOpacity(0.3),
                  blurRadius: 10,
                  offset: const Offset(0, 5),
                ),
              ],
            ),
            child: const Icon(
              Icons.restaurant_rounded,
              color: Colors.white,
              size: 40,
            ),
          ),
          const SizedBox(height: 24),
          Text(
            'Loading Profile...',
            style: GoogleFonts.poppins(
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
              valueColor: const AlwaysStoppedAnimation<Color>(Color(0xFF26A69A)),
              borderRadius: BorderRadius.circular(10),
            ),
          ),
        ],
      ),
    );
  }
}