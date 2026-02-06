import 'package:flutter/material.dart';
import 'package:core/api/api_service.dart';
import 'package:main_login/financial_login.dart';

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
        if (role == 'financial') {
          Navigator.of(context).pushAndRemoveUntil(
            MaterialPageRoute(builder: (context) => const FinancialLoginPage()),
            (route) => false,
          );
        } else {
          Navigator.of(context).pushNamedAndRemoveUntil('/login', (route) => false);
        }
      }
    } catch (e) {
      print('Error during logout: $e');
      if (context.mounted) {
        // Fallback navigation even if API fail
        Navigator.of(context).pushNamedAndRemoveUntil('/login', (route) => false);
      }
    }
  }

  // Safe navigation helper for sidebar
  void _navigateToRoute(BuildContext context, String route) {
    if (activeRoute == route) return;

    final navigator = Navigator.of(context);

    // For dashboard routes, clear the stack
    if (route == '/dashboard' || route == '/financial-dashboard') {
      navigator.pushNamedAndRemoveUntil(route, (route) => false);
    } else {
      // For all other routes, just push them onto the stack
      // This allows financial users and all users to navigate freely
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
                children: [
                  SidebarNavItem(
                    icon: '📊',
                    title: 'Dashboard',
                    isActive: activeRoute == '/dashboard' || activeRoute == '/financial-dashboard',
                    onTap: () {
                      final role = ApiService().userRole;
                      final targetRoute = role == 'financial' ? '/financial-dashboard' : '/dashboard';
                      _navigateToRoute(context, targetRoute);
                    },
                  ),
                  // Activities
                  SidebarNavItem(
                    icon: '🎯',
                    title: 'Activities',
                    isActive: activeRoute == '/activities',
                    onTap: () => _navigateToRoute(context, '/activities'),
                  ),
                  // Admissions
                  SidebarNavItem(
                    icon: '📝',
                    title: 'Admissions',
                    isActive: activeRoute == '/admissions',
                    onTap: () => _navigateToRoute(context, '/admissions'),
                  ),
                  // Awards
                  SidebarNavItem(
                    icon: '🏆',
                    title: 'Awards',
                    isActive: activeRoute == '/awards',
                    onTap: () => _navigateToRoute(context, '/awards'),
                  ),
                  SidebarNavItem(
                    icon: '🛠️',
                    title: 'Support Required',
                    isActive: activeRoute == '/support-request',
                    onTap: () => _navigateToRoute(context, '/support-request'),
                  ),
                  // B
                  SidebarNavItem(
                    icon: '🚌',
                    title: 'Buses',
                    isActive: activeRoute == '/buses',
                    onTap: () => _navigateToRoute(context, '/buses'),
                  ),
                  // Calendar
                  SidebarNavItem(
                    icon: '📆',
                    title: 'Calendar',
                    isActive: activeRoute == '/calendar',
                    onTap: () => _navigateToRoute(context, '/calendar'),
                  ),
                  // Campus Life
                  SidebarNavItem(
                    icon: '🏫',
                    title: 'Campus Life',
                    isActive: activeRoute == '/campus-life',
                    onTap: () => _navigateToRoute(context, '/campus-life'),
                  ),
                  // Curriculum
                  SidebarNavItem(
                    icon: '📚',
                    title: 'Curriculum',
                    isActive: activeRoute == '/curriculum',
                    onTap: () => _navigateToRoute(context, '/curriculum'),
                  ),
                  // Departments
                  SidebarNavItem(
                    icon: '🏢',
                    title: 'Departments',
                    isActive: activeRoute == '/departments',
                    onTap: () => _navigateToRoute(context, '/departments'),
                  ),
                  // Events
                  SidebarNavItem(
                    icon: '📅',
                    title: 'Events',
                    isActive: activeRoute == '/events',
                    onTap: () => _navigateToRoute(context, '/events'),
                  ),
                  // Examinations
                  SidebarNavItem(
                    icon: '📖',
                    title: 'Examinations',
                    isActive: activeRoute == '/examinations',
                    onTap: () => _navigateToRoute(context, '/examinations'),
                  ),
                  // Fees
                  SidebarNavItem(
                    icon: '💰',
                    title: 'Fees',
                    isActive: activeRoute == '/fees',
                    onTap: () => _navigateToRoute(context, '/fees'),
                  ),
                  // Financial Staff
                  if (ApiService().userRole != 'financial')
                    SidebarNavItem(
                      icon: '💼',
                      title: 'Financial Staff',
                      isActive: activeRoute == '/financial-profiles',
                      onTap: () => _navigateToRoute(context, '/financial-profiles'),
                    ),
                  // Notifications
                  SidebarNavItem(
                    icon: '🔔',
                    title: 'Notifications',
                    isActive: activeRoute == '/notifications',
                    onTap: () => _navigateToRoute(context, '/notifications'),
                  ),
                  // Photo Gallery
                  SidebarNavItem(
                    icon: '📸',
                    title: 'Photo Gallery',
                    isActive: activeRoute == '/gallery',
                    onTap: () => _navigateToRoute(context, '/gallery'),
                  ),
                  // RTI Act
                  SidebarNavItem(
                    icon: '📋',
                    title: 'RTI Act',
                    isActive: activeRoute == '/rti-act',
                    onTap: () => _navigateToRoute(context, '/rti-act'),
                  ),
                  // Students
                  SidebarNavItem(
                    icon: '👥',
                    title: 'Students',
                    isActive: activeRoute == '/students',
                    onTap: () => _navigateToRoute(context, '/students'),
                  ),
                  // Support Required
                  SidebarNavItem(
                    icon: '🛠️',
                    title: 'Support Required',
                    isActive: activeRoute == '/support-request',
                    onTap: () => _navigateToRoute(context, '/support-request'),
                  ),
                  // Teachers
                  SidebarNavItem(
                    icon: '👨‍🏫',
                    title: 'Teachers',
                    isActive: activeRoute == '/teachers',
                    onTap: () => _navigateToRoute(context, '/teachers'),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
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
