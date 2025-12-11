import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:smooth_page_indicator/smooth_page_indicator.dart';
import 'auth_services/sign_in.dart';

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final PageController controller = PageController();
  int currentPage = 0;
  final List<Onboarding> onboardingList = [
    Onboarding(
      image: "assets/images/onboarding1.png",
      title: "You have two hands one to help yourself, the second to help others.",
    ),
    Onboarding(
      image: "assets/images/onboarding2.png",
      title: "If you cant feed a hundred people, then just feed one. ",
    ),
    Onboarding(
      image: "assets/images/onboarding3.png",
      title: "Giving is not just about making a donation, it is about making a difference.",
    ),
    Onboarding(
      image: "assets/images/onboarding4.png",
      title: "Be the change you want to see in this world",
    ),
  ];

  @override
  void initState() {
    super.initState();
    controller.addListener(() {
      setState(() {
        currentPage = controller.page!.round();
      });
    });
  }

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xffF0F4F3),
      body: Stack(
        children: [
          Column(
            children: [
              Expanded(
                child: PageView.builder(
                  controller: controller,
                  scrollDirection: Axis.horizontal,
                  itemCount: onboardingList.length,
                  itemBuilder: (context, i) {
                    return SingleChildScrollView(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const SizedBox(height: 74),
                          Center(
                            child: Image.asset(
                              onboardingList[i].image,
                              width: 324,
                              height: 283,
                            ),
                          ),
                          const SizedBox(height: 59),
                          Padding(
                            padding: const EdgeInsets.only(left: 54, right: 55),
                            child: Container(
                              width: 300,
                              height: 110,
                              child: Text(
                                onboardingList[i].title,
                                style: GoogleFonts.poppins(
                                  fontSize: 18,
                                  fontWeight: FontWeight.w600,
                                  color: Colors.black,
                                ),
                                textAlign: TextAlign.center,
                              ),
                            ),
                          ),
                          const SizedBox(height: 50),
                          Center(
                            child: Container(
                              width: 60,
                              height: 8,
                              child: SmoothPageIndicator(
                                controller: controller,
                                count: onboardingList.length,
                                effect: const ExpandingDotsEffect(
                                  activeDotColor: Color(0xff407BFF),
                                  dotColor: Color(0xff000000),
                                  dotWidth: 8.0,
                                  dotHeight: 8.0,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
              if (currentPage == onboardingList.length - 1)
                Padding(
                  padding: const EdgeInsets.only(bottom: 88.0),
                  child: SizedBox(
                    width: 229,
                    height: 52,
                    child: Padding(
                      padding: const EdgeInsets.only(left: 8),
                      child: ElevatedButton(
                        onPressed: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(builder: (context) => const SignIn()),
                          );
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xff8FE1D7),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(50),
                          ),
                        ),
                        child: Text(
                          "Get Started",
                          style: GoogleFonts.poppins(
                            fontWeight: FontWeight.w700,
                            fontSize: 15,
                            color: const Color(0xff000000),
                          ),
                          textAlign: TextAlign.center,
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
          Positioned(
            top: 30,
            right: 30,
            child: TextButton(
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (context) => const SignIn()),
                );
              },
              child: Text(
                "Skip",
                style: GoogleFonts.poppins(
                  fontSize: 16,
                  fontWeight: FontWeight.w500,
                  color: Colors.grey,
                  decoration: TextDecoration.underline, // 👈 Underline added
                ),
              ),

            ),
          ),
        ],
      ),
    );
  }
}

class Onboarding {
  final String image;
  final String title;

  Onboarding({
    required this.image,
    required this.title,
  });
}