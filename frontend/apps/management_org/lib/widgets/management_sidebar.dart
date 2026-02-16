import 'package:flutter/material.dart';
import 'package:core/api/api_service.dart';
import 'package:main_login/financial_login.dart';
import '../main.dart' as app;

class ManagementSidebar extends StatelessWidget {
  final LinearGradient gradient;
  final String activeRoute;
  final VoidCallback? onLogout;

  const ManagementSidebar({
    super.key,
    this.gradient = const LinearGradient(
      colors: [Color(0xFF667EEA), Color(0xFF764BA2)],
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
    ),
    required this.activeRoute,
    this.onLogout,
  });

  Future<void> _handleLogout(BuildContext context) async {
    if (onLogout != null) {
      onLogout!();
      return;
    }
    
    // Default logout implementation
    try {
      final apiService = ApiService();
      // capture role before logout clears it
      final role = apiService.userRole;
      
      await apiService.initialize();
      await apiService.logout();
      
      if (context.mounted) {
        final navigator = app.SchoolManagementApp.navigatorKey.currentState;
        if (navigator != null) {
          if (role == 'financial') {
            navigator.pushAndRemoveUntil(
              MaterialPageRoute(builder: (context) => const FinancialLoginPage()),
              (route) => false,
            );
          } else {
            navigator.pushNamedAndRemoveUntil('/login', (route) => false);
          }
        }
      }
    } catch (e) {
      print('Error during logout: $e');
      if (context.mounted) {
        app.SchoolManagementApp.navigatorKey.currentState?.pushNamedAndRemoveUntil('/login', (route) => false);
      }
    }
  }

  /// Builds sidebar items: Dashboard, Teachers, Students first; then rest A–Z.
  List<Widget> _buildSidebarItems(BuildContext context) {
    final otherItems = [
      _SidebarItemData('🎯', 'Activities', '/activities'),
      _SidebarItemData('📝', 'Admissions', '/admissions'),
      _SidebarItemData('🏆', 'Awards', '/awards'),
      _SidebarItemData('🚌', 'Buses', '/buses'),
      _SidebarItemData('📆', 'Calendar', '/calendar'),
      _SidebarItemData('🏫', 'Campus Life', '/campus-life'),
      _SidebarItemData('📚', 'Curriculum', '/curriculum'),
      _SidebarItemData('🏢', 'Departments', '/departments'),
      _SidebarItemData('📅', 'Events', '/events'),
      _SidebarItemData('📖', 'Examinations', '/examinations'),
      _SidebarItemData('💰', 'Fees', '/fees'),
      _SidebarItemData('💼', 'Financial Staff', '/financial-profiles'),
      _SidebarItemData('🔔', 'Notifications', '/notifications'),
      _SidebarItemData('📸', 'Photo Gallery', '/gallery'),
      _SidebarItemData('📋', 'RTI Act', '/rti-act'),
      _SidebarItemData('🛠️', 'Support Required', '/support-request'),
    ]..sort((a, b) => a.title.compareTo(b.title));

    final role = ApiService().userRole;
    final showFinancialStaff = role != 'financial';

    final result = <Widget>[];

    // 1) Dashboard
    result.add(
      SidebarNavItem(
        icon: '📊',
        title: 'Dashboard',
        isActive: activeRoute == '/dashboard' || activeRoute == '/financial-dashboard',
        onTap: () {
          final targetRoute = role == 'financial' ? '/financial-dashboard' : '/dashboard';
          _navigateToRoute(context, targetRoute);
        },
      ),
    );

    // 2) Teachers
    result.add(
      SidebarNavItem(
        icon: '👨‍🏫',
        title: 'Teachers',
        isActive: activeRoute == '/teachers',
        onTap: () => _navigateToRoute(context, '/teachers'),
      ),
    );

    // 3) Students
    result.add(
      SidebarNavItem(
        icon: '👥',
        title: 'Students',
        isActive: activeRoute == '/students',
        onTap: () => _navigateToRoute(context, '/students'),
      ),
    );

    // 4) Rest in alphabetical order (skip Financial Staff for financial role)
    for (final item in otherItems) {
      if (item.title == 'Financial Staff' && !showFinancialStaff) continue;
      result.add(
        SidebarNavItem(
          icon: item.icon,
          title: item.title,
          isActive: activeRoute == item.route,
          onTap: () => _navigateToRoute(context, item.route),
        ),
      );
    }

    return result;
  }

  // Safe navigation helper for sidebar - use global navigator so navigation
  // works correctly after closing dialogs (avoids stale context / GlobalKey issues)
  void _navigateToRoute(BuildContext context, String route) {
    if (activeRoute == route) return;

    final navigator = app.SchoolManagementApp.navigatorKey.currentState;
    if (navigator == null) return;

    // Close drawer on mobile after menu tap so it doesn't stay open after routing
    if (context.mounted && Scaffold.maybeOf(context)?.hasDrawer == true) {
      Navigator.of(context).pop();
    }

    // For dashboard routes, clear the stack
    if (route == '/dashboard' || route == '/financial-dashboard') {
      navigator.pushNamedAndRemoveUntil(route, (route) => false);
    } else {
      // For all other routes, just push them onto the stack
      navigator.pushNamed(route);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 280,
      decoration: BoxDecoration(
        gradient: gradient,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.1),
            blurRadius: 20,
            offset: const Offset(2, 0),
          ),
        ],
      ),
      child: SafeArea(
        child: Column(
          children: [
            Container(
              margin: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: Colors.white.withOpacity(0.2),
                  width: 1.5,
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.1),
                    blurRadius: 8,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: Image.asset(
                  'packages/management_org/assets/Vidyarambh.png',
                  fit: BoxFit.contain,
                  filterQuality: FilterQuality.high,
                  errorBuilder: (context, error, stackTrace) {
                    // Fallback if image is not found
                    return Container(
                      height: 120,
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Icon(
                        Icons.school,
                        size: 56,
                        color: Color(0xFF667EEA),
                      ),
                    );
                  },
                ),
              ),
            ),
            Expanded(
              child: ListView(
                padding: EdgeInsets.zero,
                children: _buildSidebarItems(context),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SidebarItemData {
  final String icon;
  final String title;
  final String route;

  const _SidebarItemData(this.icon, this.title, this.route);
}

class SidebarNavItem extends StatefulWidget {
  final String icon;
  final String title;
  final VoidCallback? onTap;
  final bool isActive;

  const SidebarNavItem({
    super.key,
    required this.icon,
    required this.title,
    this.onTap,
    this.isActive = false,
  });

  @override
  State<SidebarNavItem> createState() => _SidebarNavItemState();
}

class _SidebarNavItemState extends State<SidebarNavItem> {
  bool _isHovered = false;

  @override
  Widget build(BuildContext context) {
    // Determine background color based on state
    Color backgroundColor;
    if (widget.isActive) {
      backgroundColor = Colors.white.withOpacity(0.3);
    } else if (_isHovered) {
      backgroundColor = Colors.white.withOpacity(0.2); // Hover effect
    } else {
      backgroundColor = Colors.white.withOpacity(0.1); // Default
    }

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _isHovered = true),
      onExit: (_) => setState(() => _isHovered = false),
      child: GestureDetector(
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          margin: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          decoration: BoxDecoration(
            color: backgroundColor,
            borderRadius: BorderRadius.circular(12),
            boxShadow: _isHovered
                ? [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.1),
                      blurRadius: 4,
                      offset: const Offset(0, 2),
                    )
                  ]
                : [],
          ),
          child: ListTile(
            leading: Text(
              widget.icon,
              style: const TextStyle(fontSize: 18),
            ),
            title: Text(
              widget.title,
              style: TextStyle(
                color: Colors.white,
                fontWeight: widget.isActive ? FontWeight.bold : FontWeight.normal,
                fontSize: 14,
              ),
            ),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
            // We handle tap in GestureDetector for entire container
          ),
        ),
      ),
    );
  }
}
