import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart' as supabase;
import '../../my_components/my_textfields.dart';
import '../../my_components/round_button.dart';
import '../../my_components/custom_snackbar.dart'; // ← Your custom snackbar

class EnterEmail extends StatefulWidget {
  const EnterEmail({super.key});

  @override
  State<EnterEmail> createState() => _EnterEmailState();
}

class _EnterEmailState extends State<EnterEmail> {
  final TextEditingController _emailController = TextEditingController();
  final _supabaseClient = supabase.Supabase.instance.client;
  bool _isLoading = false;

  Future<void> _sendResetLink() async {
    setState(() => _isLoading = true);

    final email = _emailController.text.trim();

    if (email.isEmpty || !RegExp(r'^[^@]+@[^@]+\.[^@]+').hasMatch(email)) {
      showCustomSnackbar(
        context: context,
        message: 'Please enter a valid email address',
        isError: true,
      );
      setState(() => _isLoading = false);
      return;
    }

    try {
      await _supabaseClient.auth.resetPasswordForEmail(
        email,
        redirectTo: 'wastefoodmanager://reset-password',
      );

      showCustomSnackbar(
        context: context,
        message: 'Reset link sent! Please check your inbox.',
      );

      await Future.delayed(const Duration(seconds: 2));
      if (mounted) {
        Navigator.pushReplacementNamed(context, '/sign-in');
      }
    } catch (e) {
      showCustomSnackbar(
        context: context,
        message: 'Failed to send reset link. Try again.',
        isError: true,
      );
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16.0),
        child: Column(
          children: [
            const SizedBox(height: 100),
            const Center(
              child: Text(
                'Forgot Password?',
                style: TextStyle(fontSize: 18, fontFamily: 'RubikMedium'),
              ),
            ),
            const SizedBox(height: 20),
            const Align(
              alignment: Alignment.centerLeft,
              child: Text(
                'Enter your email address',
                style: TextStyle(fontSize: 14, color: Colors.grey, fontFamily: 'RubikRegular'),
              ),
            ),
            const SizedBox(height: 10),
            LoginTextField(
              title: 'Email',
              controller: _emailController,
              prefixIcon: Icons.email,
              keyboardType: TextInputType.emailAddress,
            ),
            const SizedBox(height: 40),
            RoundButton(
              title: 'Send Link',
              onTap: _sendResetLink,
              loading: _isLoading,
            ),
          ],
        ),
      ),
    );
  }

  @override
  void dispose() {
    _emailController.dispose();
    super.dispose();
  }
}