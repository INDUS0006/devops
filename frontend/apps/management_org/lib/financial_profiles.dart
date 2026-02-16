import 'package:flutter/material.dart';
import 'package:core/api/api_service.dart';
import 'package:core/api/endpoints.dart';
import 'widgets/add_staff_dialog.dart';
import 'widgets/edit_staff_dialog.dart';
import 'financial_dashboard.dart';
import 'widgets/management_sidebar.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:main_login/financial_login.dart';
import 'package:intl/intl.dart';

class FinancialProfilesPage extends StatefulWidget {
  final VoidCallback? onBackToFees;
  
  const FinancialProfilesPage({Key? key, this.onBackToFees}) : super(key: key);

  @override
  State<FinancialProfilesPage> createState() => _FinancialProfilesPageState();
}

class _FinancialProfilesPageState extends State<FinancialProfilesPage> {
  final ApiService _apiService = ApiService();
  List<Map<String, dynamic>> _financialUsers = [];
  bool _isLoading = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadFinancialUsers();
  }

  Future<void> _loadFinancialUsers() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final response = await _apiService.get(Endpoints.financialUsers);
      
      if (response.success && response.data != null) {
        final data = response.data;
        List<Map<String, dynamic>> users = [];
        
        if (data is List) {
          users = data.cast<Map<String, dynamic>>();
        } else if (data is Map && data['results'] != null) {
          users = (data['results'] as List).cast<Map<String, dynamic>>();
        }
        
        setState(() {
          _financialUsers = users;
          _isLoading = false;
        });
      } else {
        setState(() {
          _error = response.error ?? 'Failed to load financial users';
          _isLoading = false;
        });
      }
    } catch (e) {
      setState(() {
        _error = 'Error: ${e.toString()}';
        _isLoading = false;
      });
    }
  }

  void _handleBackButton(BuildContext context) {
    if (widget.onBackToFees != null) {
      widget.onBackToFees!();
    } else {
      // Determine target based on user role or default
      if (_apiService.userRole == 'financial') {
        // Option 1: Navigate to FeesManagementPage directly
        // Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => FeesManagementPage()));
        
        // Option 2: Use route name if defined. 
        // /financial-dashboard maps to FinancialDashboardPage which contains FeesManagementPage
        Navigator.pushNamedAndRemoveUntil(
          context,
          '/financial-dashboard', // This goes to the main container
          (route) => false,
        );
      } else {
         // Non-financial users go to main dashboard
         Navigator.pushNamedAndRemoveUntil(
          context,
          '/dashboard',
          (route) => false,
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final gradient = const LinearGradient(
      colors: [Color(0xFF667EEA), Color(0xFF764BA2)],
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        final showSidebar = constraints.maxWidth >= 1100;
        
        return Scaffold(
          appBar: showSidebar ? null : AppBar(
            title: const Text('Financial Staff'),
            backgroundColor: const Color(0xFF667EEA),
            foregroundColor: Colors.white,
            automaticallyImplyLeading: false,
            actions: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8.0),
                child: TextButton.icon(
                  onPressed: () => _handleBackButton(context),
                  icon: const Icon(Icons.arrow_back, color: Colors.white, size: 20),
                  label: const Text('Back to Dashboard', style: TextStyle(color: Colors.white)),
                ),
              ),
            ],
          ),
          drawer: showSidebar
              ? null
              : Drawer(
                  child: ManagementSidebar(
                    gradient: gradient,
                    activeRoute: '/financial-profiles',
                    onLogout: _handleLogout,
                  ),
                ),
          body: Row(
            children: [
              if (showSidebar)
                ManagementSidebar(
                  gradient: gradient,
                  activeRoute: '/financial-profiles',
                  onLogout: _handleLogout,
                ),
              Expanded(
                 child: Scaffold(
                    // Nested scaffold for the content area specifically (app bar, fab, body)
                    // Or we can just put the content here.
                    // The original had an AppBar. If sidebar is shown, maybe we don't need AppBar or we keep it?
                    // Typically sidebar layouts have a header inside the content area.
                    // Let's keep the nested structure simple for now to preserve existing AppBar/FAB.
                    appBar: !showSidebar ? null : AppBar(
                        title: const Text('Financial Staff'),
                        backgroundColor: const Color(0xFF667EEA),
                        foregroundColor: Colors.white,
                        automaticallyImplyLeading: false,
                        actions: [
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 8.0),
                            child: TextButton.icon(
                              onPressed: () => _handleBackButton(context),
                              icon: const Icon(Icons.arrow_back, color: Colors.white, size: 20),
                              label: const Text('Back to Dashboard', style: TextStyle(color: Colors.white)),
                            ),
                          ),
                        ],
                    ),
                    body: SafeArea(child: _buildBody()),
                    floatingActionButton: _apiService.userRole != 'financial' ? FloatingActionButton(
                        onPressed: _showAddStaffDialog,
                        backgroundColor: const Color(0xFF667EEA),
                        child: const Icon(Icons.add),
                    ) : null,
                 ),
              ),
            ],
          ),
        );
      },
    );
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

  void _showAddStaffDialog() {
    showDialog<bool>(
      context: context,
      builder: (context) => AddStaffDialog(onSuccess: _loadFinancialUsers),
    ).then((result) {
      _loadFinancialUsers();
    });
  }

  Widget _buildBody() {
    if (_isLoading) {
      return const Center(
        child: CircularProgressIndicator(
          valueColor: AlwaysStoppedAnimation<Color>(Color(0xFF667EEA)),
        ),
      );
    }

    if (_error != null) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.error_outline,
              size: 64,
              color: Colors.red.shade300,
            ),
            const SizedBox(height: 16),
            Text(
              _error!,
              style: TextStyle(
                fontSize: 16,
                color: Colors.red.shade700,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 24),
            ElevatedButton.icon(
              onPressed: _loadFinancialUsers,
              icon: const Icon(Icons.refresh),
              label: const Text('Retry'),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF667EEA),
                foregroundColor: Colors.white,
              ),
            ),
          ],
        ),
      );
    }

    if (_financialUsers.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.people_outline,
              size: 80,
              color: Colors.grey.shade400,
            ),
            const SizedBox(height: 24),
            Text(
              'No Financial Staff Found',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.bold,
                color: Colors.grey.shade700,
              ),
            ),
            const SizedBox(height: 12),
            Text(
              'Click the + button to add financial staff',
              style: TextStyle(
                fontSize: 14,
                color: Colors.grey.shade600,
              ),
            ),
          ],
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: _loadFinancialUsers,
      child: ListView.builder(
        padding: const EdgeInsets.all(16),
        itemCount: _financialUsers.length,
        itemBuilder: (context, index) {
          final user = _financialUsers[index];
          return _buildUserCard(user);
        },
      ),
    );
  }

  Widget _buildUserCard(Map<String, dynamic> user) {
    final firstName = user['first_name'] ?? '';
    final lastName = user['last_name'] ?? '';
    final username = user['username'] ?? 'Unknown';
    final name = (firstName.isNotEmpty || lastName.isNotEmpty) 
        ? '$firstName $lastName'.trim() 
        : username;
    
    final email = user['email'] ?? 'No email';
    final phone = user['mobile'] ?? user['phone'] ?? 'No phone';
    final isActive = user['is_active'] ?? true;

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      elevation: 2,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
      ),
      child: ListTile(
        contentPadding: const EdgeInsets.all(16),
        leading: CircleAvatar(
          backgroundColor: const Color(0xFF667EEA),
          radius: 28,
          child: Text(
            name.isNotEmpty ? name[0].toUpperCase() : 'F',
            style: const TextStyle(
              color: Colors.white,
              fontSize: 24,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
        title: Row(
          children: [
            Expanded(
              child: Text(
                name,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            if (!isActive)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: Colors.red.shade100,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  'Inactive',
                  style: TextStyle(
                    fontSize: 12,
                    color: Colors.red.shade700,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
          ],
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 8),
            Row(
              children: [
                Icon(Icons.email_outlined, size: 16, color: Colors.grey.shade600),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    email,
                    style: TextStyle(fontSize: 14, color: Colors.grey.shade700),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Row(
              children: [
                Icon(Icons.phone_outlined, size: 16, color: Colors.grey.shade600),
                const SizedBox(width: 6),
                Text(
                  phone,
                  style: TextStyle(fontSize: 14, color: Colors.grey.shade700),
                ),
              ],
            ),
          ],
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconButton(
              icon: const Icon(Icons.visibility, color: Color(0xFF667EEA)),
              tooltip: 'View Details',
              onPressed: () => _showViewDialog(user),
            ),
            if (_apiService.userRole != 'financial') ...[
              IconButton(
                icon: const Icon(Icons.edit, color: Colors.orange),
                tooltip: 'Edit',
                onPressed: () => _showEditDialog(user),
              ),
              IconButton(
                icon: const Icon(Icons.delete, color: Colors.red),
                tooltip: 'Delete',
                onPressed: () => _showDeleteConfirmation(user),
              ),
            ],
          ],
        ),
        onTap: null,
      ),
    );
  }

  void _showViewDialog(Map<String, dynamic> user) {
    final firstName = user['first_name'] ?? '';
    final lastName = user['last_name'] ?? '';
    final username = user['username'] ?? 'Unknown';
    final email = user['email'] ?? 'No email';
    final phone = user['mobile'] ?? user['phone'] ?? '';
    final isActive = user['is_active'] ?? true;
    final userId = user['user_id'] ?? '';
    final address = user['address'] ?? '';
    final dateOfBirth = user['date_of_birth'] ?? '';
    final gender = user['gender'] ?? '';
    
    // Format date of birth if available
    String formattedDob = 'Not provided';
    if (dateOfBirth.isNotEmpty) {
      try {
        final date = DateTime.parse(dateOfBirth);
        formattedDob = DateFormat('MMMM dd, yyyy').format(date);
      } catch (e) {
        formattedDob = dateOfBirth;
      }
    }
    
    showDialog(
      context: context,
      builder: (ctx) => Dialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        child: Container(
          constraints: const BoxConstraints(maxWidth: 500),
          padding: const EdgeInsets.all(24),
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                // Header with name and status badge
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Text(
                        '$firstName $lastName'.trim().isEmpty ? username : '$firstName $lastName',
                        style: const TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF667EEA),
                        ),
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                      decoration: BoxDecoration(
                        color: isActive ? Colors.green : Colors.red,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        isActive ? 'Active' : 'Inactive',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                const Divider(),
                const SizedBox(height: 16),
                
                // Contact Information Section
                _buildSectionHeader('Contact Information'),
                const SizedBox(height: 12),
                _buildDetailRowWithIcon(Icons.person_outline, 'Username', username),
                _buildDetailRowWithIcon(Icons.email_outlined, 'Email', email),
                _buildDetailRowWithIcon(Icons.phone_outlined, 'Phone', phone.isEmpty ? 'Not provided' : phone),
                
                const SizedBox(height: 20),
                const Divider(),
                const SizedBox(height: 16),
                
                // Personal Information Section
                _buildSectionHeader('Personal Information'),
                const SizedBox(height: 12),
                _buildDetailRowWithIcon(Icons.cake_outlined, 'Date of Birth', formattedDob),
                _buildDetailRowWithIcon(
                  gender.toLowerCase() == 'male' ? Icons.male : 
                  gender.toLowerCase() == 'female' ? Icons.female : Icons.person,
                  'Gender',
                  gender.isEmpty ? 'Not provided' : gender.toUpperCase(),
                ),
                _buildDetailRowWithIcon(Icons.home_outlined, 'Address', address.isEmpty ? 'Not provided' : address),
                
                const SizedBox(height: 24),
                
                // Close button
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton(
                    onPressed: () => Navigator.pop(ctx),
                    style: TextButton.styleFrom(
                      backgroundColor: const Color(0xFF667EEA),
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                    ),
                    child: const Text('Close'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
  
  Widget _buildSectionHeader(String title) {
    return Text(
      title,
      style: const TextStyle(
        fontSize: 16,
        fontWeight: FontWeight.bold,
        color: Color(0xFF667EEA),
      ),
    );
  }
  
  Widget _buildDetailRowWithIcon(IconData icon, String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 20, color: Colors.grey.shade600),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 12,
                    color: Colors.grey.shade600,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  value,
                  style: const TextStyle(
                    fontSize: 14,
                    color: Colors.black87,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDetailRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 80,
            child: Text(
              '$label:',
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
          ),
          Expanded(
            child: Text(value),
          ),
        ],
      ),
    );
  }

  void _showEditDialog(Map<String, dynamic> user) {
    showDialog(
      context: context,
      builder: (ctx) => EditStaffDialog(
        user: user,
        onSuccess: _loadFinancialUsers,
      ),
    );
  }

  void _showDeleteConfirmation(Map<String, dynamic> user) {
    final name = (user['first_name'] ?? '') + ' ' + (user['last_name'] ?? '');
    final displayName = name.trim().isEmpty ? user['username'] ?? 'this user' : name.trim();
    
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Staff Member'),
        content: Text('Are you sure you want to delete $displayName? This action cannot be undone.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(ctx);
              _deleteUser(user);
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red,
              foregroundColor: Colors.white,
            ),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
  }

  Future<void> _deleteUser(Map<String, dynamic> user) async {
    final userId = user['user_id'];
    if (userId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Error: User ID not found')),
      );
      return;
    }

    try {
      final response = await _apiService.delete('${Endpoints.financialUsers}$userId/');
      
      if (response.success) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Staff member deleted successfully')),
        );
        _loadFinancialUsers(); // Refresh the list
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(response.error ?? 'Failed to delete staff member'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }
}
