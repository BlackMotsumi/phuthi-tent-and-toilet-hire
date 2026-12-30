
import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'firebase_options.dart';

import 'screens/splash_screen.dart';
import 'theme/app_theme.dart';
import 'screens/login_screen.dart';
import 'screens/admin_dashboard.dart';
import 'screens/customer_home_screen.dart';
import 'screens/access_denied_screen.dart';

import 'services/supabase_service.dart';
import 'services/push_notification_service.dart';

// SUPABASE CONNECTION
const String supabaseUrl =
    'https://wfygepixcnoqlxvrqhpr.supabase.co';

// IMPORTANT:
// Replace this placeholder with your existing Supabase publishable key.
const String supabasePublishableKey =
    'sb_publishable_nJcnw2BXa1ukjVGhwaiyxw_dnqrMcYn';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // INITIALISE FIREBASE
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );

  // INITIALISE SUPABASE
  await Supabase.initialize(
    url: supabaseUrl,
    publishableKey: supabasePublishableKey,
  );

  runApp(const PhuthiApp());
}

// MAIN APPLICATION
class PhuthiApp extends StatelessWidget {
  const PhuthiApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'PHUTHI Tent and Toilet Hire',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      home: const SplashScreen(
        nextScreen: AuthGate(),
      ),
    );
  }
}

// AUTHENTICATION GATE
class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<AuthState>(
      stream: SupabaseService.client.auth.onAuthStateChange,
      builder: (context, snapshot) {
        if (SupabaseService.currentUser == null) {
          return const LoginScreen();
        }

        return RoleGate(
          key: ValueKey(
            SupabaseService.currentUser!.id,
          ),
        );
      },
    );
  }
}

// ROLE VERIFICATION
class RoleGate extends StatefulWidget {
  const RoleGate({super.key});

  @override
  State<RoleGate> createState() => _RoleGateState();
}

class _RoleGateState extends State<RoleGate> {
  late Future<String?> roleFuture;

  @override
  void initState() {
    super.initState();
    debugPrint('PHUTHI DEBUG: RoleGate initState reached.');

    roleFuture = SupabaseService.getCurrentUserRole();

    // INITIALISE PUSH NOTIFICATIONS AFTER LOGIN
    _initializePushNotifications();
  }

  Future<void> _initializePushNotifications() async {
  debugPrint('PHUTHI DEBUG: Starting push initialization.');

  try {
    final role = await roleFuture;

    debugPrint('PHUTHI DEBUG: User role = $role');

    if (!mounted) {
      debugPrint('PHUTHI DEBUG: RoleGate is no longer mounted.');
      return;
    }

    if (role == 'admin' || role == 'customer') {
      debugPrint('PHUTHI DEBUG: Calling PushNotificationService.');

      await PushNotificationService.initialize();

      debugPrint('PHUTHI DEBUG: Push service call completed.');
    } else {
      debugPrint('PHUTHI DEBUG: Invalid role; push not initialized.');
    }
  } catch (e, stackTrace) {
    debugPrint('PHUTHI DEBUG ERROR: $e');
    debugPrint('$stackTrace');
  }
}

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<String?>(
      future: roleFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState ==
            ConnectionState.waiting) {
          return const Scaffold(
            backgroundColor: Color(0xFFF5F7FA),
            body: Center(
              child: CircularProgressIndicator(),
            ),
          );
        }

        if (snapshot.hasError || snapshot.data == null) {
          return const AccessDeniedScreen();
        }

        if (snapshot.data == 'admin') {
          return const AdminDashboard();
        }

        if (snapshot.data == 'customer') {
          return const CustomerHomeScreen();
        }

        return const AccessDeniedScreen();
      },
    );
  }
}
