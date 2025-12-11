import 'package:flutter/material.dart';
import 'package:app_links/app_links.dart';
import 'dart:async';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:onesignal_flutter/onesignal_flutter.dart';
import 'package:waste_food_manager/utils/Notifications.dart';
import 'auth_services/auth_wrapper.dart';
import 'auth_services/password_recovery/enter_email.dart';
import 'auth_services/password_recovery/new_password.dart';
import 'auth_services/sign_in.dart';
import 'auth_services/auth_services.dart';
import 'admin_screens/admin_dashboard.dart';
import 'ngo_screens/ngo_dashboard.dart';
import 'restaurant_screens/restaurant_dashboard.dart';

// GLOBAL FLAG: true only when app is opened via notification click
bool isOpenedFromNotification = false;

class OneSignalNotificationService {
  static bool _initialized = false;

  static Future<void> initialize() async {
    if (_initialized) return;

    OneSignal.Debug.setLogLevel(OSLogLevel.verbose);
    OneSignal.Debug.setAlertLevel(OSLogLevel.none);

    OneSignal.initialize("864630d5-e19e-4e59-8036-126f9fbdd2cd");
    OneSignal.Notifications.requestPermission(true);

    OneSignal.Notifications.addClickListener((event) {
      isOpenedFromNotification = true; // ← THIS IS THE KEY
      _handleNotificationClick(event);
    });

    OneSignal.Notifications.addForegroundWillDisplayListener((event) {
      event.notification;
    });

    OneSignal.Notifications.clearAll();
    _initialized = true;
  }

  static void _handleNotificationClick(OSNotificationClickEvent event) {
    final notification = event.notification;
    final additionalData = notification.additionalData;

    Future.delayed(Duration.zero, () {
      try {
        final session = supabase.auth.currentSession;

        if (session == null) {
          navigatorKey.currentState?.pushAndRemoveUntil(
            MaterialPageRoute(builder: (context) => const SignIn()),
                (route) => false,
          );
        } else {
          _redirectBasedOnUserRole(session.user.id);
        }
      } catch (e) {
        navigatorKey.currentState?.pushAndRemoveUntil(
          MaterialPageRoute(builder: (context) => const SignIn()),
              (route) => false,
        );
      }
    });

    if (additionalData != null) {
      final type = additionalData['type'];
      if (type == 'new_donation') {
        // analytics if needed
      }
    }
  }

  static Future<void> _redirectBasedOnUserRole(String userId) async {
    try {
      final AuthServices authServices = AuthServices();
      final roleData = await authServices.getUserRole(userId);
      final role = roleData['role'];
      final permitted = roleData['permitted'];

      if (!permitted) {
        navigatorKey.currentState?.pushAndRemoveUntil(
          MaterialPageRoute(builder: (context) => const SignIn()),
              (route) => false,
        );
        return;
      }

      late Widget dashboard;
      switch (role) {
        case 'admin':
          dashboard = const AdminDashboard();
          break;
        case 'restaurant':
          dashboard = const RestaurantDashboard();
          break;
        case 'ngo':
          dashboard = const NgoDashboard();
          break;
        default:
          dashboard = const SignIn();
      }

      navigatorKey.currentState?.pushAndRemoveUntil(
        MaterialPageRoute(builder: (context) => dashboard),
            (route) => false,
      );
    } catch (e) {
      navigatorKey.currentState?.pushAndRemoveUntil(
        MaterialPageRoute(builder: (context) => const SignIn()),
            (route) => false,
      );
    }
  }

  static Future<void> sendUserTags(Map<String, String> tags) async {
    OneSignal.User.addTags(tags);
  }

  static Future<void> getOneSignalId() async {
    await OneSignal.User.getOnesignalId();
  }
}

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp();

  await Supabase.initialize(
    url: 'https://qhyfdjwxtdjhgvabbhsv.supabase.co',
    anonKey:
    'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6InFoeWZkand4dGRqaGd2YWJiaHN2Iiwicm9sZSI6ImFub24iLCJpYXQiOjE3NjAzNjk0NzAsImV4cCI6MjA3NTk0NTQ3MH0.n0fSptMM57Nb-0muJ2D6ne4jtEHfKfsLomS-HB56hXs',
  );

  runApp(const MyApp());
}

final supabase = Supabase.instance.client;
final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();

class MyApp extends StatefulWidget {
  const MyApp({super.key});

  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> {
  final _appLinks = AppLinks();
  StreamSubscription<Uri?>? _linkSubscription;

  @override
  void initState() {
    super.initState();
    _initializeApp();
  }

  void _initializeApp() async {
    await OneSignalNotificationService.initialize();
    await OneSignalNotificationService.getOneSignalId();

    _handleIncomingLinks();
    _handleInitialLink();
  }

  void _handleInitialLink() async {
    final initialLink = await _appLinks.getInitialLink();
    if (initialLink != null) _processDeepLink(initialLink);
  }

  void _handleIncomingLinks() {
    _linkSubscription = _appLinks.uriLinkStream.listen((uri) {
      if (uri != null) _processDeepLink(uri);
    });
  }

  void _processDeepLink(Uri uri) {
    if (uri.scheme == 'wastefoodmanager' && uri.host == 'reset-password') {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        navigatorKey.currentState?.pushNamedAndRemoveUntil(
          '/new-password',
              (route) => route.settings.name == '/enter-email' || route.isFirst,
        );
      });
    }
  }

  @override
  void dispose() {
    _linkSubscription?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      navigatorKey: navigatorKey,
      initialRoute: '/',
      theme: ThemeData(
        primaryColor: const Color(0xff8FE1D7),
        scaffoldBackgroundColor: const Color(0xffF0F4F3),
        fontFamily: 'Poppins',
        appBarTheme: const AppBarTheme(
          backgroundColor: Color(0xffF0F4F3),
          elevation: 0,
          centerTitle: true,
          iconTheme: IconThemeData(color: Colors.black87),
          titleTextStyle: TextStyle(
            color: Colors.black87,
            fontSize: 20,
            fontWeight: FontWeight.w600,
            fontFamily: 'Poppins',
          ),
        ),
      ),
      routes: {
        '/': (context) => isOpenedFromNotification
            ? const DirectAuthChecker() // ← New widget for notification flow
            : const AuthWrapper(), // ← Normal flow with splash
        '/enter-email': (context) => const EnterEmail(),
        '/new-password': (context) => const NewPassword(),
        '/sign-in': (context) => const SignIn(),
        '/notifications': (context) => const Notifications(),
        '/food-items': (context) => _buildPlaceholderScreen('Food Items'),
        '/donations': (context) => _buildPlaceholderScreen('Donations'),
      },
      onUnknownRoute: (settings) => MaterialPageRoute(
        builder: (context) => Scaffold(
          backgroundColor: const Color(0xffF0F4F3),
          appBar: AppBar(title: const Text('Page Not Found')),
          body: const Center(child: Text('404 - Page not found')),
        ),
      ),
    );
  }

  Widget _buildPlaceholderScreen(String title) {
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: Center(child: Text('$title - Under Development')),
    );
  }
}

// New widget: skips splash when opened from notification
class DirectAuthChecker extends StatelessWidget {
  const DirectAuthChecker({super.key});

  @override
  Widget build(BuildContext context) {
    final session = Supabase.instance.client.auth.currentSession;

    if (session == null) {
      // Not logged in
      WidgetsBinding.instance.addPostFrameCallback((_) {
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(builder: (_) => const SignIn()),
        );
      });
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    // Logged in → get role and go directly to dashboard
    return FutureBuilder(
      future: AuthServices().getUserRole(session.user.id),
      builder: (context, snapshot) {
        if (snapshot.hasData) {
          final role = snapshot.data!['role'] as String;
          final permitted = snapshot.data!['permitted'] as bool;

          late Widget target;
          if (!permitted) {
            target = const SignIn();
          } else {
            switch (role) {
              case 'admin':
                target = const AdminDashboard();
                break;
              case 'restaurant':
                target = const RestaurantDashboard();
                break;
              case 'ngo':
                target = const NgoDashboard();
                break;
              default:
                target = const SignIn();
            }
          }

          WidgetsBinding.instance.addPostFrameCallback((_) {
            Navigator.pushReplacement(
              context,
              MaterialPageRoute(builder: (_) => target),
            );
          });
        }

        return const Scaffold(
          body: Center(child: CircularProgressIndicator()),
        );
      },
    );
  }
}