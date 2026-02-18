import 'package:flutter/material.dart';
import '../main.dart';
import '../admin-schools.dart' as schools;
import '../admin-revenue.dart' as revenue;
import '../admin-billing.dart' as billing;
import '../admin-add-school.dart' as add_school;
import '../admin-school-management.dart' as school_management;
import '../admin-support-requests.dart' as support_requests;

class Sidebar extends StatefulWidget {
  final String initialActiveSection;
  
  const Sidebar({
    super.key,
    this.initialActiveSection = 'dashboard',
  });

  @override
  State<Sidebar> createState() => _SidebarState();
}

class _SidebarState extends State<Sidebar> {
  late String activeSection;
  
  @override
  void initState() {
    super.initState();
    activeSection = widget.initialActiveSection;
  }

  void navigateTo(String section) {
    setState(() {
      activeSection = section;
    });
    
    if (Scaffold.of(context).hasDrawer) {
      Navigator.of(context).pop();
    }
    
    Widget? targetScreen;
    switch (section) {
      case 'dashboard':
        Navigator.of(context).pushAndRemoveUntil(
          MaterialPageRoute(builder: (context) => const AdminDashboardScreen()),
          (route) => false,
        );
        return;
      case 'schools':
        targetScreen = const schools.AdminDashboard();
        break;
      case 'revenue':
        targetScreen = const revenue.RevenueDashboard();
        break;
      case 'licenses':
      case 'school_management':
        targetScreen = const school_management.SchoolDashboard();
        break;
      case 'billing':
        targetScreen = const billing.BillingDashboard();
        break;
      case 'support_requests':
        targetScreen = const support_requests.SupportRequestsDashboard();
        break;
      case 'reports':
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Reports page coming soon')),
        );
        return;
      case 'settings':
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Settings page coming soon')),
        );
        return;
    }
    
    if (targetScreen != null) {
      Navigator.of(context).push(
        MaterialPageRoute(builder: (context) => targetScreen!),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 280,
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(right: BorderSide(color: Color(0xFFe9ecef))),
        boxShadow: [
          BoxShadow(
            color: Color.fromRGBO(0, 0, 0, 0.1),
            offset: Offset(2, 0),
            blurRadius: 10,
          ),
        ],
      ),
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
            Container(
              margin: const EdgeInsets.only(bottom: 20),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: const Color(0xFFE0E0E0),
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
                  'assets/images/vidyarambh-logo.png',
                  package: 'super_admin_app',
                  fit: BoxFit.contain,
                  filterQuality: FilterQuality.high,
                  errorBuilder: (context, error, stackTrace) {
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
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ..._buildSortedSidebarItems(),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  List<Widget> _buildSortedSidebarItems() {
    final List<Map<String, dynamic>> items = [
      {
        'id': 'dashboard',
        'title': 'Dashboard',
        'icon': '📊',
        'onTap': () => navigateTo('dashboard'),
      },
      {
        'id': 'schools',
        'title': 'Schools',
        'icon': '🏫',
        'onTap': () => navigateTo('schools'),
      },
      {
        'id': 'add_school',
        'title': 'Add School',
        'icon': '➕',
        'onTap': () async {
          setState(() {
            activeSection = 'add_school';
          });
          if (Scaffold.of(context).hasDrawer) {
            Navigator.of(context).pop();
          }
          final result = await Navigator.of(context).push(
            MaterialPageRoute(
              builder: (context) => const add_school.AddSchoolScreen(),
            ),
          );
          if (result == true) {
            Navigator.of(context).pushReplacement(
              MaterialPageRoute(
                builder: (context) => const schools.AdminDashboard(refreshOnMount: true),
              ),
            );
          }
        },
      },
      {
        'id': 'licenses',
        'title': 'Licenses',
        'icon': '📋',
        'onTap': () => navigateTo('licenses'),
      },
      {
        'id': 'revenue',
        'title': 'Revenue',
        'icon': '💰',
        'onTap': () => navigateTo('revenue'),
      },
      {
        'id': 'billing',
        'title': 'Billing',
        'icon': '💳',
        'onTap': () => navigateTo('billing'),
      },
      {
        'id': 'reports',
        'title': 'Reports',
        'icon': '📈',
        'onTap': () => navigateTo('reports'),
      },
      {
        'id': 'settings',
        'title': 'Settings',
        'icon': '⚙️',
        'onTap': () => navigateTo('settings'),
      },
      {
        'id': 'support_requests',
        'title': 'Support Requests',
        'icon': Icons.contact_support,
        'onTap': () => navigateTo('support_requests'),
      },
    ];

    items.sort((a, b) {
      if (a['id'] == 'dashboard') return -1;
      if (b['id'] == 'dashboard') return 1;
      if (a['id'] == 'add_school') return -1;
      if (b['id'] == 'add_school') return 1;
      if (a['id'] == 'schools') return -1;
      if (b['id'] == 'schools') return 1;
      return (a['title'] as String).compareTo(b['title'] as String);
    });

    return items.map((item) {
      return SidebarNavItem(
        icon: item['icon'],
        title: item['title'],
        isActive: activeSection == item['id'],
        onTap: item['onTap'] as VoidCallback,
      );
    }).toList();
  }

}

class SidebarNavItem extends StatefulWidget {
  final dynamic icon;
  final String title;
  final bool isActive;
  final VoidCallback onTap;

  const SidebarNavItem({
    super.key,
    required this.icon,
    required this.title,
    required this.isActive,
    required this.onTap,
  });

  @override
  State<SidebarNavItem> createState() => _SidebarNavItemState();
}

class _SidebarNavItemState extends State<SidebarNavItem> {
  bool _isHovering = false;

  @override
  Widget build(BuildContext context) {
    const primaryColor = Color(0xFF007bff);

    return Padding(
      padding: const EdgeInsets.only(bottom: 10.0),
      child: MouseRegion(
        onEnter: (_) => setState(() => _isHovering = true),
        onExit: (_) => setState(() => _isHovering = false),
        child: InkWell(
          onTap: widget.onTap,
          borderRadius: BorderRadius.circular(12),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            padding: const EdgeInsets.symmetric(vertical: 15, horizontal: 20),
            decoration: BoxDecoration(
              color: widget.isActive
                  ? primaryColor
                  : (_isHovering
                        ? const Color(0xFFe9ecef)
                        : const Color(0xFFf8f9fa)),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: widget.isActive
                    ? primaryColor
                    : (_isHovering
                          ? const Color(0xFFced4da)
                          : const Color(0xFFe9ecef)),
                width: 1,
              ),
              gradient: widget.isActive
                  ? const LinearGradient(
                      colors: [primaryColor, Color(0xFF0056b3)],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    )
                  : null,
            ),
            child: Row(
              children: [
                widget.icon is IconData
                    ? Icon(
                        widget.icon,
                        size: 20,
                        color: widget.isActive ? Colors.white : Colors.black,
                      )
                    : Text(
                        widget.icon,
                        style: TextStyle(
                          fontSize: 18,
                          color: widget.isActive ? Colors.white : Colors.black,
                        ),
                      ),
                const SizedBox(width: 12),
                Text(
                  widget.title,
                  style: TextStyle(
                    color: widget.isActive
                        ? Colors.white
                        : const Color(0xFF333333),
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
