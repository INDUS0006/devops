import 'package:flutter/material.dart';
import 'admin_login.dart';
import 'management_login.dart';
import 'teacher_login.dart';
import 'parent_login.dart';

void main() {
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
      home: const LoginScreen(),
    );
  }
}

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  String selectedRole = 'admin';

  final Map<String, String> roleNames = {
    'admin': 'Admin',
    'management': 'Management',
    'teacher': 'Teacher',
    'parent': 'Parent/Student',
  };

  void _navigateToLoginPage(BuildContext context, String role) {
    Widget loginPage;
    
    switch (role) {
      case 'admin':
        loginPage = const AdminLoginPage();
        break;
      case 'management':
        loginPage = const ManagementLoginPage();
        break;
      case 'teacher':
        loginPage = const TeacherLoginPage();
        break;
      case 'parent':
        loginPage = const ParentLoginPage();
        break;
      default:
        loginPage = const AdminLoginPage();
    }
    
    Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => loginPage),
    );
  }

  Widget roleTile(String role, IconData icon, String title, String subtitle) {
    final bool active = selectedRole == role;

    return GestureDetector(
      onTap: () => setState(() => selectedRole = role),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 260),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          gradient: active
              ? const LinearGradient(
                  colors: [Color(0xFF667EEA), Color(0xFF764BA2)],
                )
              : const LinearGradient(
                  colors: [Color(0xFFF8F9FA), Color(0xFFE9ECEF)],
                ),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: active ? const Color(0xFF667EEA) : const Color(0xFFDEE2E6),
            width: 2,
          ),
          boxShadow: active
              ? [
                  BoxShadow(
                    color: const Color(0xFF667EEA).withOpacity(0.35),
                    blurRadius: 30,
                    offset: const Offset(0, 14),
                  ),
                ]
              : [],
        ),
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            LayoutBuilder(
              builder: (_, BoxConstraints c) {
                final maxH = c.maxHeight > 0 && c.maxHeight.isFinite
                    ? c.maxHeight
                    : 80.0;
                return SizedBox(
                  height: maxH,
                  width: double.infinity,
                  child: Center(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            icon,
                            size: 32,
                            color: active ? Colors.white : Colors.black87,
                          ),
                          const SizedBox(height: 4),
                          Text(
                            title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 18,
                              color: active ? Colors.white : Colors.black,
                            ),
                          ),
                          Text(
                            subtitle,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 14,
                              color: active ? Colors.white70 : Colors.black54,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
            if (active)
              Positioned(
                right: 2,
                top: 2,
                child: CircleAvatar(
                  radius: 12,
                  backgroundColor: Colors.white.withOpacity(0.25),
                  child: const Icon(Icons.check, size: 20, color: Colors.white),
                ),
              ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final screenWidth = media.size.width;
    final screenHeight = media.size.height;
    final pad = media.padding;
    final isNarrow = screenWidth < 400;
    final isDesktop = screenWidth >= 800;
    final padding = isNarrow ? 12.0 : (isDesktop ? 32.0 : 24.0);
    final innerPadding = isNarrow ? 14.0 : (isDesktop ? 32.0 : 25.0);
    final gridSpacing = isNarrow ? 10.0 : (isDesktop ? 24.0 : 18.0);
    final titleFontSize = isNarrow
        ? 26.0
        : (screenWidth < 600
            ? 28.0
            : (isDesktop ? 36.0 : 32.0));
    final subtitleFontSize = isNarrow ? 16.0 : (isDesktop ? 17.0 : 16.0);
    final gridAspectRatio = isNarrow
        ? 0.88
        : (screenWidth < 600 ? 0.95 : (isDesktop ? 1.05 : 1.0));

    final maxCardHeight = screenHeight - pad.top - pad.bottom - (2 * padding) - 16;

    return Scaffold(
      body: Container(
        width: double.infinity,
        height: double.infinity,
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: [Color(0xFF667EEA), Color(0xFF764BA2), Color(0xFFF093FB)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
        ),
        child: SafeArea(
          child: Center(
            child: Padding(
              padding: EdgeInsets.all(padding),
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth: isDesktop ? 560.0 : 520.0,
                  maxHeight: maxCardHeight.clamp(260.0, double.infinity),
                ),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: const Color(0xF2FFFFFF),
                    borderRadius: BorderRadius.circular(24),
                    boxShadow: const [
                      BoxShadow(
                        color: Color(0x2E000000),
                        blurRadius: 35,
                        offset: Offset(0, 12),
                      ),
                    ],
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(24),
                    child: Padding(
                      padding: EdgeInsets.all(innerPadding),
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.topCenter,
                        child: SizedBox(
                          width: isDesktop ? 520.0 : 460.0,
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              FittedBox(
                              fit: BoxFit.scaleDown,
                              child: ShaderMask(
                                shaderCallback: (Rect bounds) =>
                                    const LinearGradient(
                                  colors: [Color(0xFF667EEA), Color(0xFF764BA2)],
                                ).createShader(bounds),
                                child: Text(
                                  'School Management',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    fontSize: titleFontSize,
                                    fontWeight: FontWeight.bold,
                                    color: Colors.white,
                                  ),
                                ),
                              ),
                            ),
                            SizedBox(height: isNarrow ? 4 : 6),
                            Text(
                              'Choose your role to continue',
                              textAlign: TextAlign.center,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: subtitleFontSize,
                                color: Colors.black54,
                              ),
                            ),
                            SizedBox(height: isNarrow ? 14 : 25),
                            GridView.count(
                              crossAxisCount: 2,
                              shrinkWrap: true,
                              physics: const NeverScrollableScrollPhysics(),
                              crossAxisSpacing: gridSpacing,
                              mainAxisSpacing: gridSpacing,
                              childAspectRatio: gridAspectRatio,
                              children: [
                                roleTile(
                                  'admin',
                                  Icons.business_center_rounded,
                                  'Admin',
                                  'Full access',
                                ),
                                roleTile(
                                  'management',
                                  Icons.apartment_rounded,
                                  'Management',
                                  'Control access',
                                ),
                                roleTile(
                                  'teacher',
                                  Icons.school,
                                  'Teacher',
                                  'Academic access',
                                ),
                                roleTile(
                                  'parent',
                                  Icons.family_restroom,
                                  'Parent',
                                  'Student access',
                                ),
                              ],
                            ),
                            SizedBox(height: isNarrow ? 18 : 30),
                            SizedBox(
                              height: 52,
                              width: isDesktop ? 520.0 : 460.0,
                              child: ElevatedButton(
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: const Color(0xFF667EEA),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                ),
                                onPressed: () {
                                  _navigateToLoginPage(context, selectedRole);
                                },
                                child: FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Text(
                                    "Login with your ${roleNames[selectedRole]} credentials",
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 18,
                                      fontWeight: FontWeight.bold,
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(height: 8),
                          ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
