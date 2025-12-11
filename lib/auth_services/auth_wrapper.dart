import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'auth_services.dart';
import '../onboarding_screen.dart';
import '../admin_screens/admin_dashboard.dart';
import '../ngo_screens/ngo_dashboard.dart';
import '../restaurant_screens/restaurant_dashboard.dart';
import 'sign_in.dart';
import '../my_components/custom_snackbar.dart';

class AuthWrapper extends StatefulWidget {
  const AuthWrapper({super.key});

  @override
  State<AuthWrapper> createState() => _AuthWrapperState();
}

class _AuthWrapperState extends State<AuthWrapper> with TickerProviderStateMixin {
  final AuthServices _authServices = AuthServices();
  final SupabaseClient _supabase = Supabase.instance.client;
  late AnimationController _textAnimationController;

  String _displayText = "";
  int _textIndex = 0;
  final String _fullText = "Meals To Heal";
  bool _textComplete = false;

  @override
  void initState() {
    super.initState();
    _textAnimationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2000),
    );

    // Start typewriter effect after a small delay when screen loads
    Future.delayed(const Duration(milliseconds: 500), () {
      if (mounted) {
        _startTypewriterAnimation();
      }
    });
  }

  void _startTypewriterAnimation() {
    _textAnimationController.forward();

    final interval = _textAnimationController.duration!.inMilliseconds ~/ _fullText.length;

    void addNextCharacter() {
      if (_textIndex < _fullText.length && mounted) {
        setState(() {
          _displayText += _fullText[_textIndex];
          _textIndex++;
        });

        if (_textIndex < _fullText.length) {
          Future.delayed(Duration(milliseconds: interval), addNextCharacter);
        } else {
          setState(() {
            _textComplete = true;
          });
          // Immediately navigate to dashboard when typing completes
          if (mounted) {
            final session = _supabase.auth.currentSession;
            if (session != null) {
              _checkAndNavigate(session.user.id);
            } else {
              // No session found, go to onboarding
              _navigateToOnboarding();
            }
          }
        }
      }
    }

    // Start the typewriter effect
    addNextCharacter();
  }

  @override
  void dispose() {
    _textAnimationController.dispose();
    super.dispose();
  }

  // UPDATED: This method is now used by both AuthWrapper and main.dart notification handler
  Future<void> _checkAndNavigate(String userId) async {
    try {
      final roleData = await _authServices.getUserRole(userId);
      if (!mounted) return;
      final role = roleData['role'];
      final permitted = roleData['permitted'];

      if (!permitted) {
        await _authServices.signOut();
        if (mounted) {
          showCustomSnackbar(
            context: context,
            message: 'Account pending admin approval. Please wait.',
            isError: true,
          );
          _navigateToSignIn();
        }
        return;
      }

      if (!mounted) return;
      _navigateToDashboard(role);

    } catch (e) {
      // No role found, sign out
      await _authServices.signOut();
      if (mounted) {
        showCustomSnackbar(
          context: context,
          message: 'Invalid user role. Please register again.',
          isError: true,
        );
      }
      _navigateToSignIn();
    }
  }

  // NEW: Separate method for dashboard navigation (used by both AuthWrapper and main.dart)
  void _navigateToDashboard(String role) {
    if (!mounted) return;

    switch (role) {
      case 'admin':
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(builder: (context) => const AdminDashboard()),
        );
        break;
      case 'restaurant':
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(builder: (context) => const RestaurantDashboard()),
        );
        break;
      case 'ngo':
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(builder: (context) => const NgoDashboard()),
        );
        break;
      default:
        _navigateToSignIn();
    }
  }

  void _navigateToOnboarding() {
    if (mounted) {
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (context) => const OnboardingScreen()),
      );
    }
  }

  void _navigateToSignIn() {
    if (mounted) {
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (context) => const SignIn()),
      );
    }
  }

  Widget _buildTypewriterText() {
    return AnimatedBuilder(
      animation: _textAnimationController,
      builder: (context, child) {
        // Create a blinking cursor effect
        final showCursor = _textAnimationController.value * 100 % 2 < 1 && !_textComplete;

        return Row(
          mainAxisAlignment: MainAxisAlignment.center,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              _displayText,
              textAlign: TextAlign.center,
              style: GoogleFonts.dancingScript(
                fontSize: 50,
                fontWeight: FontWeight.bold,
                fontStyle: FontStyle.normal,
                color: Colors.deepOrange,
                shadows: [
                  Shadow(
                    blurRadius: 10,
                    color: Colors.deepOrange.withOpacity(0.3),
                    offset: const Offset(2, 2),
                  ),
                ],
              ),
            ),
            if (showCursor)
              Container(
                width: 3,
                height: 50,
                margin: const EdgeInsets.only(left: 2),
                color: Colors.deepOrange,
              ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    // Sync check for initial session
    final session = _supabase.auth.currentSession;
    if (session != null) {
      // Already logged in: Show image with typewriter animation
      return Scaffold(
        backgroundColor: Colors.white,
        body: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              // Simple 80x80 Food Image
              SizedBox(
                width: 300,
                height: 300,
                child: Image.asset(
                  'assets/images/food.jpg',
                  fit: BoxFit.cover,
                  errorBuilder: (context, error, stackTrace) {
                    return const Icon(
                      Icons.fastfood_rounded,
                      color: Colors.grey,
                      size: 80,
                    );
                  },
                ),
              ),

              const SizedBox(height: 20),

              // Typewriter Text
              _buildTypewriterText(),
            ],
          ),
        ),
      );
    } else {
      // No session: Show onboarding
      return const OnboardingScreen();
    }
  }
}