import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../auth_services/sign_in.dart';
import '../my_components/custom_snackbar.dart';
import '../auth_services/auth_services.dart';

class NgoRegistration extends StatefulWidget {
  const NgoRegistration({super.key});

  @override
  State<NgoRegistration> createState() => _NgoRegistrationState();
}

class _NgoRegistrationState extends State<NgoRegistration> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _phoneController = TextEditingController();
  final _licenseController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();
  String? selectedCity; // Moved to state
  final _missionVisionController = TextEditingController();
  final AuthServices _authServices = AuthServices();
  bool _isLoading = false;

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    _licenseController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    _missionVisionController.dispose();
    super.dispose();
  }

  String? _validateName(String? value) {
    if (value == null || value.isEmpty) return 'Please enter your name';
    return null;
  }

  String? _validatePhone(String? value) {
    if (value == null || value.isEmpty) return 'Please enter a phone number';
    final phoneRegex = RegExp(r'^\d{10,}$');
    if (!phoneRegex.hasMatch(value)) return 'Please enter a valid phone number (at least 10 digits)';
    return null;
  }

  String? _validateLicense(String? value) {
    if (value == null || value.isEmpty) return 'Please enter license/registration number';
    return null;
  }

  String? _validateEmail(String? value) {
    if (value == null || value.isEmpty) return 'Please enter an email';
    final emailRegex = RegExp(r'^[\w-\.]+@([\w-]+\.)+[\w-]{2,4}$');
    if (!emailRegex.hasMatch(value)) return 'Please enter a valid email';
    return null;
  }

  String? _validatePassword(String? value) {
    if (value == null || value.isEmpty) return 'Please enter a password';
    if (value.length < 6) return 'Password must be at least 6 characters';
    return null;
  }

  String? _validateConfirmPassword(String? value) {
    if (value == null || value.isEmpty) return 'Please confirm your password';
    if (value != _passwordController.text) return 'Passwords do not match';
    return null;
  }

  String? _validateCity(String? value) {
    if (selectedCity == null || selectedCity!.isEmpty) return 'Please select a city';
    return null;
  }

  String? _validateMissionVision(String? value) {
    if (value == null || value.isEmpty) return 'Please enter mission/vision';
    return null;
  }

  Future<void> _register() async {
    if (!_formKey.currentState!.validate()) return;
    if (selectedCity == null) {
      showCustomSnackbar(context: context, message: 'Please select a city', isError: true);
      return;
    }
    setState(() => _isLoading = true);
    try {
      await _authServices.registerNgo(
        name: _nameController.text,
        phone: _phoneController.text,
        license: _licenseController.text,
        email: _emailController.text,
        password: _passwordController.text,
        city: selectedCity!,
        missionVision: _missionVisionController.text,
      );
      if (context.mounted) {
        showCustomSnackbar(
          context: context,
          message: 'Registration submitted. Awaiting admin approval.',
        );
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(builder: (_) => const SignIn()),
        );
      }
    } catch (e) {
      if (context.mounted) {
        showCustomSnackbar(
          context: context,
          message: 'Registration failed: $e',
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
    final List<String> cities = ['Islamabad', 'Rawalpindi'];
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
                const SizedBox(height: 48),
                Center(
                  child: Text(
                    "NGO Registration",
                    style: GoogleFonts.poppins(fontSize: 18, fontWeight: FontWeight.w600, color: Colors.black),
                  ),
                ),
                const SizedBox(height: verticalSpacing * 1.5),
                TextFormField(
                  controller: _nameController,
                  decoration: InputDecoration(
                    hintText: "Name",
                    hintStyle: GoogleFonts.poppins(fontWeight: FontWeight.w300, fontSize: 13, color: Color(0xff000000)),
                    filled: true,
                    fillColor: Color(0xffFFFFFF),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(50), borderSide: BorderSide.none),
                    contentPadding: EdgeInsets.symmetric(horizontal: 20, vertical: 14),
                  ),
                  validator: _validateName,
                  enabled: !_isLoading,
                ),
                const SizedBox(height: verticalSpacing),
                TextFormField(
                  controller: _phoneController,
                  keyboardType: TextInputType.phone,
                  decoration: InputDecoration(
                    hintText: "Phone Number",
                    hintStyle: GoogleFonts.poppins(fontWeight: FontWeight.w300, fontSize: 13, color: Color(0xff000000)),
                    filled: true,
                    fillColor: Color(0xffFFFFFF),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(50), borderSide: BorderSide.none),
                    contentPadding: EdgeInsets.symmetric(horizontal: 20, vertical: 14),
                  ),
                  validator: _validatePhone,
                  enabled: !_isLoading,
                ),
                const SizedBox(height: verticalSpacing),
                TextFormField(
                  controller: _licenseController,
                  decoration: InputDecoration(
                    hintText: "License",
                    hintStyle: GoogleFonts.poppins(fontWeight: FontWeight.w300, fontSize: 13, color: Color(0xff000000)),
                    filled: true,
                    fillColor: Color(0xffFFFFFF),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(50), borderSide: BorderSide.none),
                    contentPadding: EdgeInsets.symmetric(horizontal: 20, vertical: 14),
                  ),
                  validator: _validateLicense,
                  enabled: !_isLoading,
                ),
                const SizedBox(height: verticalSpacing),
                TextFormField(
                  controller: _emailController,
                  keyboardType: TextInputType.emailAddress,
                  decoration: InputDecoration(
                    hintText: "Email Address",
                    hintStyle: GoogleFonts.poppins(fontWeight: FontWeight.w300, fontSize: 13, color: Color(0xff000000)),
                    filled: true,
                    fillColor: Color(0xffFFFFFF),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(50), borderSide: BorderSide.none),
                    contentPadding: EdgeInsets.symmetric(horizontal: 20, vertical: 14),
                  ),
                  validator: _validateEmail,
                  enabled: !_isLoading,
                ),
                const SizedBox(height: verticalSpacing),
                DropdownButtonFormField<String>(
                  value: selectedCity,
                  decoration: InputDecoration(
                    hintText: "City",
                    hintStyle: GoogleFonts.poppins(fontWeight: FontWeight.w300, fontSize: 13, color: Color(0xff000000)),
                    filled: true,
                    fillColor: Color(0xffFFFFFF),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(50), borderSide: BorderSide.none),
                    contentPadding: EdgeInsets.symmetric(horizontal: 20, vertical: 14),
                  ),
                  items: cities.map((String city) {
                    return DropdownMenuItem<String>(
                      value: city,
                      child: Text(city, style: GoogleFonts.poppins(fontSize: 13)),
                    );
                  }).toList(),
                  onChanged: _isLoading ? null : (String? newValue) {
                    setState(() {
                      selectedCity = newValue;
                    });
                  },
                  validator: _validateCity,
                ),
                const SizedBox(height: verticalSpacing),
                TextFormField(
                  controller: _passwordController,
                  obscureText: true,
                  decoration: InputDecoration(
                    hintText: "Password",
                    hintStyle: GoogleFonts.poppins(fontWeight: FontWeight.w300, fontSize: 13, color: Color(0xff000000)),
                    filled: true,
                    fillColor: Color(0xffFFFFFF),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(50), borderSide: BorderSide.none),
                    contentPadding: EdgeInsets.symmetric(horizontal: 20, vertical: 14),
                  ),
                  validator: _validatePassword,
                  enabled: !_isLoading,
                ),
                const SizedBox(height: verticalSpacing),
                TextFormField(
                  controller: _confirmPasswordController,
                  obscureText: true,
                  decoration: InputDecoration(
                    hintText: "Confirm Password",
                    hintStyle: GoogleFonts.poppins(fontWeight: FontWeight.w300, fontSize: 13, color: Color(0xff000000)),
                    filled: true,
                    fillColor: Color(0xffFFFFFF),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(50), borderSide: BorderSide.none),
                    contentPadding: EdgeInsets.symmetric(horizontal: 20, vertical: 14),
                  ),
                  validator: _validateConfirmPassword,
                  enabled: !_isLoading,
                ),
                const SizedBox(height: verticalSpacing),
                TextFormField(
                  controller: _missionVisionController,
                  maxLines: 3,
                  decoration: InputDecoration(
                    hintText: "Mission/Vision",
                    hintStyle: GoogleFonts.poppins(fontWeight: FontWeight.w300, fontSize: 13, color: Color(0xff000000)),
                    filled: true,
                    fillColor: Color(0xffFFFFFF),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(50), borderSide: BorderSide.none),
                    contentPadding: EdgeInsets.symmetric(horizontal: 20, vertical: 20),
                  ),
                  validator: _validateMissionVision,
                  enabled: !_isLoading,
                ),
                const SizedBox(height: verticalSpacing * 1.5),
                Center(
                  child: SizedBox(
                    width: double.infinity,
                    height: 55,
                    child: ElevatedButton(
                      onPressed: _isLoading ? null : _register,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Color(0xff8FE1D7),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(50)),
                      ),
                      child: _isLoading
                          ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2, valueColor: AlwaysStoppedAnimation<Color>(Colors.black)),
                      )
                          : Text(
                        "Submit",
                        style: GoogleFonts.poppins(fontSize: 15, color: Color(0xff000000)),
                        textAlign: TextAlign.center,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: verticalSpacing * 2),
                Center(
                  child: TextButton(
                    onPressed: _isLoading ? null : () => Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => const SignIn())),
                    child: Text(
                      "Sign In Instead",
                      style: GoogleFonts.poppins(fontWeight: FontWeight.w500, fontSize: 13, color: Color(0xff0085FF)),
                    ),
                  ),
                ),
                const SizedBox(height: verticalSpacing * 2),
              ],
            ),
          ),
        ),
      ),
    );
  }
}