import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'fees.dart';
import 'financial_profiles.dart';
import 'package:main_login/financial_login.dart';
import 'widgets/management_sidebar.dart';

// InheritedWidget to pass navigation function down the tree
class FinancialDashboardController extends InheritedWidget {
  final Function(String) onViewChanged;
  
  const FinancialDashboardController({
    Key? key,
    required this.onViewChanged,
    required Widget child,
  }) : super(key: key, child: child);
  
  static FinancialDashboardController? of(BuildContext context) {
    return context.dependOnInheritedWidgetOfExactType<FinancialDashboardController>();
  }
  
  @override
  bool updateShouldNotify(FinancialDashboardController oldWidget) => false;
}

class FinancialDashboardPage extends StatefulWidget {
  const FinancialDashboardPage({super.key});

  @override
  State<FinancialDashboardPage> createState() => _FinancialDashboardPageState();
}

class _FinancialDashboardPageState extends State<FinancialDashboardPage> {
  String _currentView = 'fees'; // Default view
  final _scaffoldKey = GlobalKey<ScaffoldState>();

  void _changeView(String view) {
    print('Changing view to: $view');
    setState(() {
      _currentView = view;
    });
  }

  Widget _buildCurrentView() {
    print('Building view: $_currentView');
    switch (_currentView) {
      case 'fees':
        return const FeesManagementPage();
      case 'financial-profiles':
        return FinancialProfilesPage(
          onBackToFees: () {
            print('Back callback invoked');
            _changeView('fees');
          },
        );
      default:
        return const FeesManagementPage();
    }
  }

  void _handleLogout() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Logout'),
        content: const Text('Are you sure you want to logout?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red,
              foregroundColor: Colors.white,
            ),
            child: const Text('Logout'),
          ),
        ],
      ),
    );

    if (confirmed == true && mounted) {
      final prefs = await SharedPreferences.getInstance();
      await prefs.clear();

      if (mounted) {
        Navigator.pushAndRemoveUntil(
          context,
          MaterialPageRoute(
            builder: (context) => const FinancialLoginPage(),
          ),
          (route) => false,
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    // Just return the current view since the pages (Fees, Profiles) handle their own layout/sidebar
    return _buildCurrentView();
  }
}
