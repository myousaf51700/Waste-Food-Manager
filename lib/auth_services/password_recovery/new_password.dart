import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart' as supabase;
import '../../my_components/my_textfields.dart';
import '../../my_components/round_button.dart';
import '../../my_components/custom_snackbar.dart'; // ← Your custom snackbar

class NewPassword extends StatefulWidget {
  const NewPassword({super.key});

  @override
  State<NewPassword> createState() => _NewPasswordState();
}

class _NewPasswordState extends State<NewPassword> {
  final TextEditingController _newPasswordController = TextEditingController();
  final TextEditingController _confirmPasswordController = TextEditingController();
  final _supabaseClient = supabase.Supabase.instance.client;
  bool _isLoading = false;

  Future<void> _updatePassword() async {
    setState(() => _isLoading = true);

    final newPassword = _newPasswordController.text.trim();
    final confirmPassword = _confirmPasswordController.text.trim();

    if (newPassword.isEmpty || confirmPassword.isEmpty) {
      showCustomSnackbar(context: context, message: 'Please fill both fields', isError: true);
      setState(() => _isLoading = false);
      return;
    }

    if (newPassword != confirmPassword) {
      showCustomSnackbar(context: context, message: 'Passwords do not match', isError: true);
      setState(() => _isLoading = false);
      return;
    }

    if (newPassword.length < 6) {
      showCustomSnackbar(context: context, message: 'Password must be at least 6 characters', isError: true);
      setState(() => _isLoading = false);
      return;
    }

    try {
      await _supabaseClient.auth.updateUser(
        supabase.UserAttributes(password: newPassword),
      );

      // ← Critical: Sign out so user MUST log in again with new password
      await _supabaseClient.auth.signOut();

      showCustomSnackbar(
        context: context,
        message: 'Password changed successfully! Please sign in.',
      );

      await Future.delayed(const Duration(seconds: 2));
      if (mounted) {
        Navigator.pushReplacementNamed(context, '/sign-in');
      }
    } catch (e) {
      showCustomSnackbar(
        context: context,
        message: 'Failed to update password. Try again.',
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
                'Create New Password',
                style: TextStyle(fontSize: 18, fontFamily: 'RubikMedium'),
              ),
            ),
            const SizedBox(height: 20),
            const Align(
              alignment: Alignment.centerLeft,
              child: Text(
                'Enter your new password',
                style: TextStyle(fontSize: 14, color: Colors.grey, fontFamily: 'RubikRegular'),
              ),
            ),
            const SizedBox(height: 10),
            LoginTextField(
              title: 'New Password',
              controller: _newPasswordController,
              prefixIcon: Icons.lock,
              keyboardType: TextInputType.text,
            ),
            const SizedBox(height: 20),
            LoginTextField(
              title: 'Confirm Password',
              controller: _confirmPasswordController,
              prefixIcon: Icons.lock,
              keyboardType: TextInputType.text,
            ),
            const SizedBox(height: 40),
            RoundButton(
              title: 'Confirm',
              onTap: _updatePassword,
              loading: _isLoading,
            ),
          ],
        ),
      ),
    );
  }

  @override
  void dispose() {
    _newPasswordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }
}