import 'package:flutter/material.dart';
import 'package:core/api/endpoints.dart';
import 'splash_screen.dart';
import 'src/api_host_stub.dart' if (dart.library.io) 'src/api_host_io.dart' as api_host;

// Re-export so all apps (management, teacher, parent, super_admin) see the same
// role-selection LoginScreen after logout as on first launch.
export 'main_login.dart' show LoginScreen;

/// Placeholder for route names and builders used after login (populated by role-specific apps).
class ManagementRoutePages {
  ManagementRoutePages._();
  static const Map<String, WidgetBuilder> routes = {};
}

void main() {
  // Use 10.0.2.2 on Android emulator so the app can reach the backend on the host
  Endpoints.baseUrl = 'http://${api_host.getApiHost()}:8000/api';
  runApp(const SchoolApp());
}

class SchoolApp extends StatelessWidget {
  const SchoolApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'School Management Login',
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF667EEA)),
        fontFamily: 'Segoe UI',
      ),
      home: const SplashScreen(),
      routes: ManagementRoutePages.routes,
      onUnknownRoute: (settings) {
        // Fallback for unknown routes - return to splash
        return MaterialPageRoute(
          builder: (_) => const SplashScreen(),
        );
      },
    );
  }
}