import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:lottie/lottie.dart';

void showCustomSnackbar({
  required BuildContext context,
  required String message,
  bool isError = false,
  Duration duration = const Duration(seconds: 3),
}) {
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(
      content: Center(
        child: Text(
          message,
          style: GoogleFonts.poppins(fontSize: 12, color: Colors.black),
        ),
      ),
      backgroundColor: isError ? Colors.red.shade100 : const Color(0xffccf5f0),
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      margin: const EdgeInsets.all(16),
      duration: duration,
    ),
  );
}

class MainButton extends StatelessWidget {
  final String text; // Button text
  final VoidCallback? onPressed; // Function
  final bool isLoading; // Show loader
  final double height; // Button height
  final double width; // Button width
  final Color backgroundColor; // Button background
  final Color textColor; // Text color
  final String loadingAsset; // Lottie file path

  const MainButton({
    super.key,
    required this.text,
    required this.onPressed,
    this.isLoading = false,
    this.height = 55,
    this.width = double.infinity,
    this.backgroundColor = const Color(0xff8FE1D7),
    this.textColor = const Color(0xff000000),
    this.loadingAsset = "assets/images/loading.json",
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: SizedBox(
        width: width,
        height: height,
        child: ElevatedButton(
          onPressed: isLoading ? null : onPressed,
          style: ElevatedButton.styleFrom(
            backgroundColor: backgroundColor,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(50),
            ),
          ),
          child: isLoading
              ? SizedBox(
            width: 35,
            height: 35,
            child: Lottie.asset(
              loadingAsset,
              fit: BoxFit.contain,
            ),
          )
              : Text(
            text,
            style: GoogleFonts.poppins(
              fontSize: 15,
              color: textColor,
            ),
          ),
        ),
      ),
    );
  }
}