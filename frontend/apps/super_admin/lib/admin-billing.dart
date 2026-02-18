import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'main.dart' as main_dashboard;
import 'admin-schools.dart' as schools_page;
import 'services/admin_api_service.dart';
import 'widgets/sidebar.dart' as sidebar_widget;

void main() {
  Intl.defaultLocale = 'en_IN';
  runApp(const BillingApp());
}

// --- Data Model ---
class School {
  final String id;
  final String name;
  final String location;
  final int students;
  final int monthlyBill;
  final int ratePerStudent;
  final String avatarLetter;

  School({
    required this.id,
    required this.name,
    required this.location,
    required this.students,
    required this.monthlyBill,
    required this.ratePerStudent,
  }) : avatarLetter = (name.isNotEmpty ? name.substring(0, 1) : 'S').toUpperCase();

  factory School.fromMap(Map<String, dynamic> json, {int defaultRate = 100}) {
    final stats = json['stats'] as Map<String, dynamic>?;
    final totalStudents = stats != null ? (stats['total_students'] as int? ?? 0) : 0;
    
    return School(
      id: json['school_id']?.toString() ?? json['id']?.toString() ?? '',
      name: json['school_name'] as String? ?? json['name'] as String? ?? 'Unknown School',
      location: json['location'] as String? ?? 'Unknown Location',
      students: totalStudents,
      monthlyBill: totalStudents * defaultRate,
      ratePerStudent: defaultRate,
    );
  }
}

// --- App Setup ---
class BillingApp extends StatelessWidget {
  const BillingApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Billing Management - Admin Dashboard',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        primarySwatch: Colors.red,
        textTheme: GoogleFonts.interTextTheme(Theme.of(context).textTheme),
        scaffoldBackgroundColor: const Color(0xfff8f9fa),
      ),
      home: const BillingDashboard(),
    );
  }
}

// --- Dashboard State Management ---
class BillingDashboard extends StatefulWidget {
  const BillingDashboard({super.key});

  @override
  State<BillingDashboard> createState() => _BillingDashboardState();
}

class _BillingDashboardState extends State<BillingDashboard> {
  int _currentTabIndex = 0; // 0: Billing, 1: Schools
  double _ratePerStudent = 100.0;
  String? _selectedSchoolId;
  String? _selectedBillingPeriod;
  DateTime _selectedBillingDate = DateTime.now();
  final _rateController = TextEditingController(text: '100');
  
  final AdminApiService _adminApiService = AdminApiService();
  List<School> _schools = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _rateController.text = _ratePerStudent.toStringAsFixed(0);
    _fetchSchools();
  }

  Future<void> _fetchSchools() async {
    setState(() => _isLoading = true);
    try {
      final schoolsData = await _adminApiService.fetchSchools();
      final List<School> schools = schoolsData.map((data) {
        if (data is Map<String, dynamic>) {
          return School.fromMap(data, defaultRate: _ratePerStudent.toInt());
        }
        return School.fromMap({}, defaultRate: _ratePerStudent.toInt());
      }).toList();

      if (mounted) {
        setState(() {
          _schools = schools;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isLoading = false);
        _showAlert('Error', 'Failed to load schools');
      }
    }
  }

  @override
  void dispose() {
    _rateController.dispose();
    super.dispose();
  }

  // Utility to format numbers to Indian Rupees (₹)
  String formatCurrency(int amount) {
    final formatter = NumberFormat.currency(
      locale: 'en_IN',
      symbol: '₹',
      decimalDigits: 0,
    );
    return formatter.format(amount);
  }

  String formatNumber(int number) {
    final formatter = NumberFormat('#,##0');
    return formatter.format(number);
  }

  void _showAlert(String title, String content) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('$title\n$content'),
        duration: const Duration(seconds: 4),
      ),
    );
  }

  void _updateRate() {
    double? newRate = double.tryParse(_rateController.text);
    if (newRate != null && newRate > 0) {
      setState(() {
        _ratePerStudent = newRate;
        // Update schools with new rate for display
        // In a real app, this might calculate dynamically in the getters
      });
      _showAlert(
        'Rate Updated',
        'Billing rate updated to ${formatCurrency(_ratePerStudent.toInt())} per student. This will be applied to all schools.',
      );
    } else {
      _showAlert('Invalid Rate', 'Please enter a valid rate.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final int totalStudents = _schools.fold(0, (sum, item) => sum + item.students);
    final int totalBilling = (totalStudents * _ratePerStudent).toInt();
    final int activeSchools = _schools.length;

    return LayoutBuilder(
      builder: (context, constraints) {
        bool isDesktop = constraints.maxWidth > 1100;

        return Scaffold(
          appBar: !isDesktop
              ? AppBar(
                  title: const Text('Billing System'),
                  backgroundColor: Colors.white,
                  elevation: 1,
                  titleTextStyle: const TextStyle(
                      color: Colors.black, fontSize: 20, fontWeight: FontWeight.bold),
                  iconTheme: const IconThemeData(color: Colors.black),
                )
              : null,
          drawer: !isDesktop
              ? const Drawer(child: sidebar_widget.Sidebar(initialActiveSection: 'billing'))
              : null,
          body: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (isDesktop)
                const sidebar_widget.Sidebar(initialActiveSection: 'billing'),
              Expanded(
                child: _isLoading
                    ? const Center(child: CircularProgressIndicator())
                    : SingleChildScrollView(
                        padding: const EdgeInsets.all(20),
                        child: Column(
                          children: [
                            if (isDesktop) ...[
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 15),
                                margin: const EdgeInsets.only(bottom: 30),
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(color: const Color(0xFFE9ECEF)),
                                  boxShadow: [
                                    BoxShadow(
                                      color: Colors.black.withValues(alpha: 0.03),
                                      blurRadius: 5,
                                      offset: const Offset(0, 1),
                                    ),
                                  ],
                                ),
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    const Text(
                                      "Billing System",
                                      style: TextStyle(
                                        fontSize: 24,
                                        fontWeight: FontWeight.w600,
                                        color: Color(0xFF333333),
                                      ),
                                    ),
                                    Row(
                                      children: [
                                        ElevatedButton.icon(
                                          onPressed: () {
                                            Navigator.of(context).pushAndRemoveUntil(
                                              MaterialPageRoute(
                                                builder: (context) => const main_dashboard.AdminDashboardApp(),
                                              ),
                                              (route) => false,
                                            );
                                          },
                                          icon: const Icon(Icons.arrow_back, size: 18),
                                          label: const Text('Back to Dashboard'),
                                          style: ElevatedButton.styleFrom(
                                            backgroundColor: const Color(0xFF6c757d),
                                            foregroundColor: Colors.white,
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 16,
                                              vertical: 10,
                                            ),
                                            shape: RoundedRectangleBorder(
                                              borderRadius: BorderRadius.circular(8),
                                            ),
                                            elevation: 0,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            ],

                            // Overview stats
                            LayoutBuilder(
                              builder: (context, constraints) {
                                final isWide = constraints.maxWidth > 800;
                                final children = [
                                  _buildOverviewCard('💰', formatCurrency(totalBilling), 'Projected Monthly', '+5%'),
                                  _buildOverviewCard('🏫', activeSchools.toString(), 'Active Schools', '+1'),
                                  _buildOverviewCard('👥', formatNumber(totalStudents), 'Total Students', '+2%'),
                                  _buildOverviewCard('💳', formatCurrency(_ratePerStudent.toInt()), 'Rate / Student', 'Flat'),
                                ];

                                if (isWide) {
                                  return Row(
                                    children: children.map((c) => Expanded(child: Padding(padding: const EdgeInsets.all(8.0), child: c))).toList(),
                                  );
                                } else {
                                  return Column(
                                    children: children.map((c) => Padding(padding: const EdgeInsets.symmetric(vertical: 8.0), child: c)).toList(),
                                  );
                                }
                              },
                            ),

                            const SizedBox(height: 30),

                            // Tabs
                            Container(
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(10),
                                boxShadow: const [
                                  BoxShadow(
                                    color: Color.fromRGBO(0, 0, 0, 0.05),
                                    blurRadius: 5,
                                  )
                                ],
                              ),
                              padding: const EdgeInsets.all(5),
                              child: Row(
                                children: [
                                  _buildTabButton(0, 'Billing Configuration'),
                                  _buildTabButton(1, 'School Billing Details'),
                                ],
                              ),
                            ),

                            const SizedBox(height: 30),

                            // Tab Content
                            _currentTabIndex == 0 ? _buildBillingSystemTab() : _buildSchoolBillingTab(),
                          ],
                        ),
                      ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildOverviewCard(
    String icon,
    String number,
    String label,
    String change,
  ) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(15),
        boxShadow: const [
          BoxShadow(
            color: Color.fromRGBO(0, 0, 0, 0.1),
            blurRadius: 10,
            offset: Offset(0, 2),
          ),
        ],
        border: Border.all(color: const Color(0xffe9ecef), width: 1),
      ),
      padding: const EdgeInsets.all(25),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 60,
            height: 60,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(30),
              gradient: const LinearGradient(
                colors: [Color(0xffdc3545), Color(0xffc82333)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
            ),
            child: Center(
              child: Text(
                icon,
                style: const TextStyle(fontSize: 24, color: Colors.white),
              ),
            ),
          ),
          const SizedBox(height: 15),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              number,
              style: const TextStyle(
                fontSize: 32,
                fontWeight: FontWeight.bold,
                color: Color(0xffdc3545),
              ),
            ),
          ),
          const SizedBox(height: 5),
          Text(
            label,
            style: const TextStyle(fontSize: 14, color: Color(0xff666666)),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              color: const Color.fromRGBO(40, 167, 69, 0.1),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              change,
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: Color(0xff28a745),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTabButton(int index, String title) {
    final bool isActive = _currentTabIndex == index;
    final Color primaryColor = const Color(0xffdc3545);
    final Color textColor = isActive ? Colors.white : Colors.black;
    
    return Expanded(
      child: InkWell(
        onTap: () => setState(() => _currentTabIndex = index),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 24),
          decoration: BoxDecoration(
            color: isActive ? primaryColor : Colors.white,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: isActive ? primaryColor : Colors.transparent,
              width: 1,
            ),
            gradient: isActive
              ? const LinearGradient(
                  colors: [Color(0xffdc3545), Color(0xffc82333)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                )
              : null,
          ),
          child: Center(
            child: Text(
              title,
              style: TextStyle(fontWeight: FontWeight.w600, color: textColor),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildBillingSystemTab() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Billing System Configuration',
          style: TextStyle(fontSize: 20, fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 8),
        const Text(
          'Configure billing rates and manage the billing system for all schools.',
        ),
        const SizedBox(height: 25),
        // Rate Config
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: const Color(0xfff8f9fa),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Current Billing Rate',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 15),
              Wrap(
                spacing: 15,
                runSpacing: 10,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  const Text(
                    'Rate per Student:',
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                  SizedBox(
                    width: 150,
                    child: TextFormField(
                      controller: _rateController,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        contentPadding: EdgeInsets.symmetric(horizontal: 10),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.all(Radius.circular(8)),
                          borderSide: BorderSide(color: Color(0xffe9ecef)),
                        ),
                        suffixText: '₹',
                      ),
                    ),
                  ),
                  ElevatedButton(
                    onPressed: _updateRate,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xffdc3545),
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 20,
                        vertical: 10,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                    child: const Text('Update Rate'),
                  ),
                ],
              ),
              const SizedBox(height: 15),
              Text(
                'Note: This rate will be applied to all schools. Each student will be charged ${formatCurrency(_ratePerStudent.toInt())} per month.',
                style: const TextStyle(fontStyle: FontStyle.italic),
              ),
            ],
          ),
        ),
        const SizedBox(height: 30),
        // Generate Bill Form
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: const Color(0xffe9ecef)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Generate New Bill',
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 20),
              _buildFormGroup(
                label: 'Select School',
                child: InputDecorator(
                  decoration: const InputDecoration(
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.all(Radius.circular(8)),
                      borderSide: BorderSide(color: Color(0xffe9ecef)),
                    ),
                    contentPadding: EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 5, // Reduced padding for DropdownButton
                    ),
                  ),
                  child: DropdownButtonHideUnderline(
                    child: DropdownButton<String>(
                      value: _selectedSchoolId,
                      isExpanded: true,
                      hint: const Text('Choose a school...'),
                      items: _schools.isEmpty 
                          ? [] 
                          : _schools
                              .fold<List<School>>([], (list, school) {
                                if (!list.any((s) => s.id.toString() == school.id.toString())) {
                                  list.add(school);
                                }
                                return list;
                              })
                              .map(
                                (school) => DropdownMenuItem(
                                  value: school.id.toString(),
                                  child: Text(school.name),
                                ),
                              )
                              .toList(),
                      onChanged: (value) =>
                          setState(() => _selectedSchoolId = value),
                    ),
                  ),
                ),
              ),
              _buildFormGroup(
                label: 'Billing Period',
                child: InputDecorator(
                  decoration: const InputDecoration(
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.all(Radius.circular(8)),
                      borderSide: BorderSide(color: Color(0xffe9ecef)),
                    ),
                    contentPadding: EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 5,
                    ),
                  ),
                  child: DropdownButtonHideUnderline(
                    child: DropdownButton<String>(
                      value: _selectedBillingPeriod,
                      isExpanded: true,
                      hint: const Text('Select period...'),
                      items: const [
                        DropdownMenuItem(value: 'monthly', child: Text('Monthly')),
                        DropdownMenuItem(
                          value: 'quarterly',
                          child: Text('Quarterly'),
                        ),
                        DropdownMenuItem(
                          value: 'half-yearly',
                          child: Text('Half-Yearly'),
                        ),
                        DropdownMenuItem(value: 'yearly', child: Text('Yearly')),
                      ],
                      onChanged: (value) =>
                          setState(() => _selectedBillingPeriod = value),
                    ),
                  ),
                ),
              ),
              _buildFormGroup(
                label: 'Billing Date',
                child: InkWell(
                  onTap: () => _selectDate(context),
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      border: Border.all(
                        color: const Color(0xffe9ecef),
                        width: 1,
                      ),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      '${_selectedBillingDate.year}-${_selectedBillingDate.month.toString().padLeft(2, '0')}-${_selectedBillingDate.day.toString().padLeft(2, '0')}',
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: _handleGenerateBillForm,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xffdc3545),
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 15),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                  child: const Text(
                    'Generate Bill',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Future<void> _selectDate(BuildContext context) async {
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: _selectedBillingDate,
      firstDate: DateTime(2000),
      lastDate: DateTime(2030),
    );
    if (picked != null && picked != _selectedBillingDate) {
      setState(() {
        _selectedBillingDate = picked;
      });
    }
  }

  void _handleGenerateBillForm() {
    if (_selectedSchoolId != null && _selectedBillingPeriod != null) {
      try {
        final school = _schools.firstWhere(
          (s) => s.id.toString() == _selectedSchoolId,
        );
        final billAmount = school.students * _ratePerStudent;
        _showAlert(
          'Bill Generated Successfully!',
          'School: ${school.name}\nPeriod: $_selectedBillingPeriod\nDate: ${_selectedBillingDate.year}-${_selectedBillingDate.month.toString().padLeft(2, '0')}-${_selectedBillingDate.day.toString().padLeft(2, '0')}\nStudent Count: ${school.students.toString()}\nRate per Student: ${formatCurrency(_ratePerStudent.toInt())}\nTotal Bill: ${formatCurrency(billAmount.toInt())}',
        );
      } catch (e) {
        _showAlert('Error', 'Selected school not found');
      }
    } else {
      _showAlert('Missing Fields', 'Please fill in all required fields.');
    }
  }

  Widget _buildFormGroup({required String label, required Widget child}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(
              fontWeight: FontWeight.w600,
              color: Color(0xff333333),
            ),
          ),
          const SizedBox(height: 8),
          child,
        ],
      ),
    );
  }

  Widget _buildSchoolBillingTab() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'School Billing Details',
          style: TextStyle(fontSize: 20, fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 8),
        const Text('View and manage billing for individual schools.'),
        const SizedBox(height: 25),
        // Schools Grid
        LayoutBuilder(
          builder: (context, constraints) {
            final double cardHeight = 540;

            if (_schools.isEmpty) {
              return const Center(child: Text("No schools found."));
            }

            return GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              gridDelegate: SliverGridDelegateWithMaxCrossAxisExtent(
                maxCrossAxisExtent: 450, // Max width of each card
                crossAxisSpacing: 40,
                mainAxisSpacing: 40,
                mainAxisExtent: cardHeight,
              ),
              itemCount: _schools.length,
              itemBuilder: (context, index) {
                return _buildSchoolCard(_schools[index]);
              },
            );
          },
        ),
      ],
    );
  }

  Widget _buildSchoolCard(School school) {
    // Current rate from state is used for calculations
    final currentBill = (school.students * _ratePerStudent).toInt();

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(15),
        boxShadow: const [
          BoxShadow(
            color: Color.fromRGBO(0, 0, 0, 0.1),
            blurRadius: 10,
            offset: Offset(0, 2),
          ),
        ],
        border: Border.all(color: const Color(0xffe9ecef), width: 1),
      ),
      padding: const EdgeInsets.all(25),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Container(
                width: 60,
                height: 60,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(28),
                  gradient: const LinearGradient(
                    colors: [Color(0xffdc3545), Color(0xffc82333)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                ),
                child: Center(
                  child: Text(
                    school.avatarLetter,
                    style: const TextStyle(
                      fontSize: 18,
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 15),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      school.name,
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w600,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                    Text(
                      school.location,
                      style: const TextStyle(
                        fontSize: 14,
                        color: Color(0xff666666),
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          // School Stats
          // School Stats (Using Column/Row to prevent aspect ratio overflow)
          Column(
            children: [
              Row(
                children: [
                  Expanded(
                    child: _buildStatItem(formatNumber(school.students), 'Students'),
                  ),
                  const SizedBox(width: 15),
                  Expanded(
                    child: _buildStatItem(formatCurrency(currentBill), 'Monthly Bill'),
                  ),
                ],
              ),
              const SizedBox(height: 15),
              Row(
                children: [
                  Expanded(
                    child: _buildStatItem(
                      formatCurrency(_ratePerStudent.toInt()),
                      'Per Student',
                    ),
                  ),
                  const SizedBox(width: 15),
                  Expanded(
                    child: _buildStatItem('12', 'Billing Cycle'),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 15),
          Container(
            padding: const EdgeInsets.all(15),
            decoration: BoxDecoration(
              color: const Color(0xfff8f9fa),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Column(
              children: [
                _buildBillingRow(
                  'Student Count:',
                  formatNumber(school.students),
                ),
                _buildBillingRow(
                  'Rate per Student:',
                  formatCurrency(_ratePerStudent.toInt()),
                ),
                _buildBillingRow(
                  'Total Bill:',
                  formatCurrency(currentBill),
                  isTotal: true,
                ),
              ],
            ),
          ),
          const SizedBox(height: 15),
          // Action Buttons
          Row(
            children: [
              Expanded(
                child: ElevatedButton(
                  onPressed: () => _viewBillingDetails(school),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xff007bff), 
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.all(10),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                  child: const Text(
                    'View Details',
                    style: TextStyle(fontSize: 14),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: ElevatedButton(
                  onPressed: () => _generateSchoolBill(school),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xffdc3545), 
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.all(10),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                  child: const Text(
                    'Generate Bill',
                    style: TextStyle(fontSize: 14),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildStatItem(String number, String label) {
    return Container(
      decoration: BoxDecoration(
        color: const Color(0xfff8f9fa),
        borderRadius: BorderRadius.circular(8),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        mainAxisSize: MainAxisSize.min,
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              number,
              style: const TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.bold,
                color: Color(0xffdc3545),
              ),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            label,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 11,
              color: Color(0xff666666),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBillingRow(String label, String value, {bool isTotal = false}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: TextStyle(
              color: isTotal ? Colors.black : const Color(0xff666666),
              fontWeight: isTotal ? FontWeight.bold : FontWeight.normal,
              fontSize: isTotal ? 16 : 14,
            ),
          ),
          Text(
            value,
            style: TextStyle(
              color: const Color(0xffdc3545),
              fontWeight: isTotal ? FontWeight.bold : FontWeight.w600,
              fontSize: isTotal ? 16 : 14,
            ),
          ),
        ],
      ),
    );
  }

  void _viewBillingDetails(School school) {
    _showAlert(
      'Billing Details: ${school.name}',
      'Detailed billing history and payment status would appear here.',
    );
  }

  void _generateSchoolBill(School school) {
    final billAmount = school.students * _ratePerStudent;
    _showAlert(
      'Bill Generated for ${school.name}',
      'Amount: ${formatCurrency(billAmount.toInt())}\nDue Date: ${DateFormat('yyyy-MM-dd').format(DateTime.now().add(const Duration(days: 30)))}',
    );
  }
}
