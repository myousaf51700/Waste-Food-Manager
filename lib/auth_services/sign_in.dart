import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:waste_food_manager/auth_services/password_recovery/enter_email.dart';
import '../about_screen.dart';
import '../my_components/custom_snackbar.dart';
import '../ngo_screens/ngo_registration.dart';
import '../restaurant_screens/restaurant_registration.dart';
import 'auth_services.dart';
import '../admin_screens/admin_dashboard.dart';
import '../ngo_screens/ngo_dashboard.dart';
import '../restaurant_screens/restaurant_dashboard.dart';

class SignIn extends StatefulWidget {
  const SignIn({super.key});

  @override
  State<SignIn> createState() => _SignInState();
}

class _SignInState extends State<SignIn> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final AuthServices _authServices = AuthServices();

  bool _isLoading = false;
  bool _obscurePassword = true; // Controls password visibility

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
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

  Future<void> _login() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isLoading = true);

    try {
      final response = await _authServices.login(
        _emailController.text.trim(),
        _passwordController.text,
      );

      if (response.user != null) {
        final roleData = await _authServices.getUserRole(response.user!.id);
        final role = roleData['role'];
        final permitted = roleData['permitted'];

        if (!permitted) {
          await _authServices.signOut();
          if (context.mounted) {
            showCustomSnackbar(
              context: context,
              message: 'Account pending admin approval. Please wait.',
              isError: true,
            );
          }
          return;
        }

        showCustomSnackbar(context: context, message: 'Login successful!');

        switch (role) {
          case 'admin':
            if (mounted) {
              Navigator.pushReplacement(
                context,
                MaterialPageRoute(builder: (_) => const AdminDashboard()),
              );
            }
            break;
          case 'restaurant':
            if (mounted) {
              Navigator.pushReplacement(
                context,
                MaterialPageRoute(builder: (_) => const RestaurantDashboard()),
              );
            }
            break;
          case 'ngo':
            if (mounted) {
              Navigator.pushReplacement(
                context,
                MaterialPageRoute(builder: (_) => const NgoDashboard()),
              );
            }
            break;
          default:
            await _authServices.signOut();
            if (context.mounted) {
              showCustomSnackbar(
                context: context,
                message: 'Invalid user role. Please register again.',
                isError: true,
              );
            }
        }
      }
    } catch (e) {
      if (context.mounted) {
        showCustomSnackbar(
          context: context,
          message: 'Login failed: Wrong Credentials',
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
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: horizontalPadding),
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SizedBox(height: 48),
                  Center(
                    child: Text(
                      "Sign In",
                      style: GoogleFonts.poppins(
                        fontSize: 18,
                        fontWeight: FontWeight.w600,
                        color: Colors.black,
                      ),
                    ),
                  ),
                  const SizedBox(height: verticalSpacing * 1.5),

                  // Email Field
                  TextFormField(
                    controller: _emailController,
                    keyboardType: TextInputType.emailAddress,
                    decoration: InputDecoration(
                      hintText: "Email",
                      hintStyle: GoogleFonts.poppins(
                        fontWeight: FontWeight.w300,
                        fontSize: 13,
                        color: const Color(0xff000000),
                      ),
                      filled: true,
                      fillColor: const Color(0xffFFFFFF),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(50),
                        borderSide: BorderSide.none,
                      ),
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 20,
                        vertical: 14,
                      ),
                    ),
                    validator: _validateEmail,
                    enabled: !_isLoading,
                  ),
                  const SizedBox(height: verticalSpacing),

                  // Password Field with Eye Icon
                  TextFormField(
                    controller: _passwordController,
                    obscureText: _obscurePassword,
                    decoration: InputDecoration(
                      hintText: "Password",
                      hintStyle: GoogleFonts.poppins(
                        fontWeight: FontWeight.w300,
                        fontSize: 13,
                        color: const Color(0xff000000),
                      ),
                      filled: true,
                      fillColor: const Color(0xffFFFFFF),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(50),
                        borderSide: BorderSide.none,
                      ),
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 20,
                        vertical: 14,
                      ),
                      suffixIcon: IconButton(
                        icon: Icon(
                          _obscurePassword
                              ? Icons.visibility_off
                              : Icons.visibility,
                          color: const Color(0xff23B8A6),
                        ),
                        onPressed: () {
                          setState(() {
                            _obscurePassword = !_obscurePassword;
                          });
                        },
                      ),
                    ),
                    validator: _validatePassword,
                    enabled: !_isLoading,
                  ),
                  const SizedBox(height: verticalSpacing),

                  // Forgot Password Link
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      InkWell(
                        onTap: _isLoading
                            ? null
                            : () => Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => const EnterEmail(),
                          ),
                        ),
                        child: Text(
                          "Forget Password?",
                          style: GoogleFonts.poppins(
                            fontSize: 10,
                            color: const Color(0xff23B8A6),
                            fontWeight: FontWeight.w400,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: verticalSpacing * 1.5),

                  // Sign In Button
                  MainButton(
                    text: "Sign In",
                    isLoading: _isLoading,
                    onPressed: _login,
                  ),
                  const SizedBox(height: verticalSpacing * 2),

                  // OR Divider
                  Row(
                    children: [
                      const Expanded(child: Divider(thickness: 1, color: Colors.black)),
                      const SizedBox(width: 10),
                      Container(
                        width: 40,
                        height: 40,
                        decoration: const BoxDecoration(
                          color: Color(0xff8FE1D7),
                          shape: BoxShape.circle,
                        ),
                        child: Center(
                          child: Text(
                            "OR",
                            style: GoogleFonts.poppins(
                              fontWeight: FontWeight.w400,
                              fontSize: 13,
                              color: Colors.black,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      const Expanded(child: Divider(thickness: 1, color: Colors.black)),
                    ],
                  ),
                  const SizedBox(height: verticalSpacing * 1),

                  // Register As Text
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 7),
                    child: Text(
                      "Register as:",
                      style: GoogleFonts.poppins(
                        fontSize: 10,
                        color: const Color(0xff23B8A6),
                        fontWeight: FontWeight.w400,
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),

                  // NGO & Restaurant Buttons
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 7),
                    child: Row(
                      children: [
                        Expanded(
                          child: InkWell(
                            onTap: _isLoading
                                ? null
                                : () => Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => const NgoRegistration(),
                              ),
                            ),
                            borderRadius: BorderRadius.circular(50),
                            child: Container(
                              height: 50,
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(50),
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.black.withOpacity(0.1),
                                    blurRadius: 4,
                                    offset: const Offset(0, 2),
                                  ),
                                ],
                              ),
                              child: Center(
                                child: Text(
                                  "NGO",
                                  style: GoogleFonts.poppins(
                                    fontWeight: FontWeight.w400,
                                    fontSize: 13,
                                    color: Colors.black,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: InkWell(
                            onTap: _isLoading
                                ? null
                                : () => Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => const RestaurantRegistration(),
                              ),
                            ),
                            borderRadius: BorderRadius.circular(50),
                            child: Container(
                              height: 50,
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(50),
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.black.withOpacity(0.1),
                                    blurRadius: 4,
                                    offset: const Offset(0, 2),
                                  ),
                                ],
                              ),
                              child: Center(
                                child: RichText(
                                  textAlign: TextAlign.center,
                                  text: TextSpan(
                                    children: [
                                      TextSpan(
                                        text: "Restaurant/\n",
                                        style: GoogleFonts.poppins(
                                          fontWeight: FontWeight.w400,
                                          fontSize: 10,
                                          color: Colors.black,
                                        ),
                                      ),
                                      TextSpan(
                                        text: "Marriage Hall",
                                        style: GoogleFonts.poppins(
                                          fontWeight: FontWeight.w400,
                                          fontSize: 10,
                                          color: Colors.black,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: verticalSpacing * 2),

// About Us Link - Add this section
                  Center(
                    child: InkWell(
                      onTap: _isLoading
                          ? null
                          : () {
                        // Navigate to About Screen
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => const AboutScreen(),
                          ),
                        );
                      },
                      child: Text(
                        "About Waste Food Manager",
                        style: GoogleFonts.poppins(
                          fontSize: 12,
                          color: const Color(0xff23B8A6),
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                  ),

                  const SizedBox(height: verticalSpacing * 2),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}