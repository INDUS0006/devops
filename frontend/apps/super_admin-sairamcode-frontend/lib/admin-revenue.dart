import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'dart:math';
import 'main.dart' as main_dashboard;
import 'admin-schools.dart' as schools_page;
import 'services/admin_api_service.dart';
import 'widgets/sidebar.dart' as sidebar_widget;

void main() {
  runApp(const RevenueApp());
}

// --- 1. DATA MODEL ---
class School {
  final String id;
  final String name;
  final String location;
  final int students;
  final int revenue;
  final int ratePerStudent;
  final String avatarLetter;
  // HTML-derived data (assumed static for demo or calculated)
  final String studentChange;
  final bool isStudentChangePositive;
  final String revenueChange;
  final bool isRevenueChangePositive;

  School({
    required this.id,
    required this.name,
    required this.location,
    required this.students,
    required this.revenue,
    required this.ratePerStudent,
    this.studentChange = '+0%', // Default/Placeholder
    this.isStudentChangePositive = true,
    this.revenueChange = '+0%',
    this.isRevenueChangePositive = true,
  }) : avatarLetter = (name.isNotEmpty ? name.substring(0, 1) : 'S').toUpperCase();

  factory School.fromMap(Map<String, dynamic> json) {
    final stats = json['stats'] as Map<String, dynamic>?;
    final totalStudents = stats != null ? (stats['total_students'] as int? ?? 0) : 0;
    // Revenue might be in the object or calculated.
    // Assuming revenue is passed or defaulting to 0. 
    // Rate per student is not standard in the school list API typically, defaulting.
    final revenueVal = json['revenue'] != null ? (json['revenue'] as int) : 0;
    
    return School(
      id: json['school_id']?.toString() ?? json['id']?.toString() ?? '',
      name: json['school_name'] as String? ?? json['name'] as String? ?? 'Unknown School',
      location: json['location'] as String? ?? 'Unknown Location',
      students: totalStudents,
      revenue: revenueVal,
      ratePerStudent: totalStudents > 0 ? (revenueVal ~/ totalStudents) : 0, 
    );
  }
}

// --- APP SETUP ---
class RevenueApp extends StatelessWidget {
  const RevenueApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Revenue Management - Admin Dashboard',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        primaryColor: const Color(0xff28a745),
        textTheme: GoogleFonts.interTextTheme(Theme.of(context).textTheme),
        scaffoldBackgroundColor: const Color(0xfff8f9fa),
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xff28a745)),
        useMaterial3: true,
      ),
      home: const RevenueDashboard(),
    );
  }
}

// --- CUSTOM BAR CHART WIDGET ---
class RevenueBarChart extends StatelessWidget {
  final List<Map<String, dynamic>> data;
  final String title;

  const RevenueBarChart({super.key, required this.data, required this.title});

  @override
  Widget build(BuildContext context) {
    final values = data.map<int>((e) => e['revenue'] as int).toList();
    final labels = data.map<String>((e) => e['label'] as String).toList();
    final maxValue = values.isNotEmpty ? values.reduce(max).toDouble() : 100.0;
    final minValue = 0.0; 

    if (data.isEmpty) {
      return Container(
        height: 450,
        padding: const EdgeInsets.all(25),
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
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: const TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w600,
                color: Color(0xff333333),
              ),
            ),
            const Expanded(
              child: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.bar_chart, size: 48, color: Colors.grey),
                    SizedBox(height: 10),
                    Text(
                      "No revenue data available for this period",
                      style: TextStyle(color: Colors.grey),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(25),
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
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w600,
              color: Color(0xff333333),
            ),
          ),
          const SizedBox(height: 20),
          // Chart Area
          SizedBox(
            height: 350,
            width: double.infinity,
            child: CustomPaint(
              painter: _BarChartPainter(values, maxValue, minValue, labels),
            ),
          ),
          // X-Axis Labels
          Padding(
            padding: const EdgeInsets.only(top: 10.0, left: 20, right: 20),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: labels
                  .map(
                    (label) => Text(
                      label,
                      style: const TextStyle(
                        fontSize: 12,
                        color: Color(0xff666666),
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  )
                  .toList(),
            ),
          ),
        ],
      ),
    );
  }
}

// --- CUSTOM BAR CHART PAINTER ---
class _BarChartPainter extends CustomPainter {
  final List<int> values;
  final double maxValue;
  final double minValue;
  final List<String> labels;

  _BarChartPainter(this.values, this.maxValue, this.minValue, this.labels);

  @override
  void paint(Canvas canvas, Size size) {
    final double width = size.width;
    final double height = size.height;
    const double padding = 40.0;
    const double bottomPadding = 30.0;
    const double topPadding = 20.0;
    final double chartHeight = height - padding - bottomPadding - topPadding;
    final double chartWidth = width - 2 * padding;
    final double range = maxValue - minValue;
    final double scaleY = range > 0 ? chartHeight / range : 0;

    final int barCount = values.length;
    final double availableWidth = chartWidth;

    const double maxBarWidth = 120.0;
    const double minBarSpacing = 20.0;

    double barWidth;
    double barSpacing;

    if (barCount <= 1) {
      barWidth = (availableWidth * 0.4).clamp(40.0, maxBarWidth);
      barSpacing = (availableWidth - barWidth) / 2;
    } else {
      final double totalSpacing = minBarSpacing * (barCount - 1);
      final double maxTotalBarWidth = availableWidth - totalSpacing;
      final double calculatedBarWidth = maxTotalBarWidth / barCount;
      barWidth = calculatedBarWidth.clamp(40.0, maxBarWidth);
      final double totalBarWidth = barWidth * barCount;
      barSpacing = (availableWidth - totalBarWidth) / (barCount + 1);
    }

    final Paint gridPaint = Paint()
      ..color = const Color(0xffe9ecef)
      ..strokeWidth = 1.0
      ..style = PaintingStyle.stroke;

    final Paint axisPaint = Paint()
      ..color = const Color(0xff666666)
      ..strokeWidth = 2.0
      ..style = PaintingStyle.stroke;

    canvas.drawLine(
      Offset(padding, topPadding),
      Offset(padding, height - bottomPadding),
      axisPaint,
    );

    canvas.drawLine(
      Offset(padding, height - bottomPadding),
      Offset(width - padding, height - bottomPadding),
      axisPaint,
    );

    const int gridLines = 5;
    for (int i = 0; i <= gridLines; i++) {
      final double y = topPadding + (chartHeight / gridLines) * i;
      canvas.drawLine(
        Offset(padding, y),
        Offset(width - padding, y),
        gridPaint,
      );
    }

    final Paint barPaint = Paint()
      ..color = const Color(0xff28a745)
      ..style = PaintingStyle.fill;

    final Paint barBorderPaint = Paint()
      ..color = const Color(0xff20c997)
      ..strokeWidth = 2.0
      ..style = PaintingStyle.stroke;

    if (values.isNotEmpty) {
      for (int i = 0; i < values.length; i++) {
        final double barHeight = (values[i] - minValue) * scaleY;
        final double x = padding + barSpacing + i * (barWidth + barSpacing);
        final double y = height - bottomPadding - barHeight;

        final double clampedX = x.clamp(padding, width - padding - barWidth);

        final Rect barRect = Rect.fromLTWH(clampedX, y, barWidth, barHeight);

        final Paint shadowPaint = Paint()
          ..color = const Color(0xff28a745).withValues(alpha: 0.2)
          ..style = PaintingStyle.fill;
        canvas.drawRect(
          Rect.fromLTWH(clampedX + 2, y + 2, barWidth, barHeight),
          shadowPaint,
        );

        canvas.drawRect(barRect, barPaint);
        canvas.drawRect(barRect, barBorderPaint);

        final textPainter = TextPainter(
          text: TextSpan(
            text: _formatValue(values[i]),
            style: const TextStyle(
              color: Color(0xff333333),
              fontSize: 11,
              fontWeight: FontWeight.w600,
            ),
          ),
          textDirection: TextDirection.ltr,
        );
        textPainter.layout();
        if (barHeight > 20) {
          textPainter.paint(
            canvas,
            Offset(
              clampedX + (barWidth - textPainter.width) / 2,
              y - textPainter.height - 4,
            ),
          );
        }
      }
    }
  }

  String _formatValue(int value) {
    if (value >= 1000000) {
      return '${(value / 1000000).toStringAsFixed(1)}M';
    } else if (value >= 1000) {
      return '${(value / 1000).toStringAsFixed(1)}K';
    }
    return value.toString();
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => true;
}

// --- DASHBOARD STATE MANAGEMENT ---
class RevenueDashboard extends StatefulWidget {
  const RevenueDashboard({super.key});

  @override
  State<RevenueDashboard> createState() => _RevenueDashboardState();
}

class _RevenueDashboardState extends State<RevenueDashboard> {
  int _currentChartPeriodIndex = 0;
  final AdminApiService _adminApiService = AdminApiService();
  
  bool _isLoading = true;
  List<School> _schools = [];
  Map<String, dynamic> _revenueStats = {};
  
  // Keep mock chart data for now as API might not return timeseries yet
  // If API supports it later, we can replace this.
  // Placeholder for chart data - currently empty/zeros until API supports time-series
  final Map<String, List<Map<String, dynamic>>> _chartData = {
    'Monthly': [],
    'Quarterly': [],
    'HalfYearly': [],
    'Annually': [],
  };

  final List<String> _periodKeys = [
    'Monthly',
    'Quarterly',
    'HalfYearly',
    'Annually',
  ];

  @override
  void initState() {
    super.initState();
    _fetchData();
  }

  Future<void> _fetchData() async {
    setState(() => _isLoading = true);
    
    try {
      final schoolsList = await _adminApiService.fetchSchools();
      // Fetch Monthly as default for total stats? Or Annual? 
      // AdminApiService fetchRevenue returns total_revenue likely for the period.
      final revenueData = await _adminApiService.fetchRevenue(period: 'Annually');
      
      final List<School> schools = schoolsList.map((data) {
        if (data is Map<String, dynamic>) {
          return School.fromMap(data);
        }
        return School.fromMap({});
      }).toList();

      if (mounted) {
        setState(() {
          _schools = schools;
          _revenueStats = revenueData ?? {};
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isLoading = false);
        _showAlert('Error', 'Failed to load revenue data');
      }
    }
  }

  String formatCurrency(int amount) {
    String value = amount.toString();
    RegExp reg = RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))');
    String result = value.replaceAllMapped(reg, (Match m) => '${m[1]},');
    return '₹$result';
  }

  String formatNumber(int number) {
    String value = number.toString();
    RegExp reg = RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))');
    return value.replaceAllMapped(reg, (Match m) => '${m[1]},');
  }

  void _showAlert(String title, String content) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('$title\n$content'),
        duration: const Duration(seconds: 4),
      ),
    );
  }

  void _viewSchoolDetails(School school) {
    _showAlert(
      'School Details: ${school.name}',
      'Location: ${school.location}\nStudents: ${formatNumber(school.students)}\nRevenue: ${formatCurrency(school.revenue)}\nRate per Student: ${formatCurrency(school.ratePerStudent)}',
    );
  }

  void _generateBill(School school) {
    final billAmount = school.students * school.ratePerStudent;
    _showAlert(
      'Bill Generated for ${school.name}',
      'Student Count: ${formatNumber(school.students)}\nRate per Student: ${formatCurrency(school.ratePerStudent)}\nTotal Bill: ${formatCurrency(billAmount)}\nDue Date: 30 days from today',
    );
  }

  @override
  Widget build(BuildContext context) {
    // Calculate totals dynamically from fetched schools if needed
    final int totalRevenue = _revenueStats['total_revenue'] ?? 
                             _schools.fold(0, (sum, item) => sum + item.revenue);
    
    // For dashboard display
    final int activeSchools = _schools.length;
    final int totalStudents = _schools.fold(0, (sum, item) => sum + item.students);

    return LayoutBuilder(
      builder: (context, constraints) {
        bool isDesktop = constraints.maxWidth > 1100;

        return Scaffold(
          appBar: !isDesktop
              ? AppBar(
                  title: const Text('Revenue Dashboard'),
                  backgroundColor: Colors.white,
                  elevation: 1,
                  titleTextStyle: const TextStyle(
                      color: Colors.black, fontSize: 20, fontWeight: FontWeight.bold),
                  iconTheme: const IconThemeData(color: Colors.black),
                )
              : null,
          drawer: !isDesktop 
              ? const Drawer(child: sidebar_widget.Sidebar(initialActiveSection: 'revenue')) 
              : null,
          body: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (isDesktop)
                const sidebar_widget.Sidebar(initialActiveSection: 'revenue'),
              Expanded(
                child: _isLoading 
                  ? const Center(child: CircularProgressIndicator())
                  : SingleChildScrollView(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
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
                                    "Revenue Dashboard",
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
                          
                          // --- 1. Overview Cards ---
                          LayoutBuilder(
                            builder: (context, constraints) {
                              final isWide = constraints.maxWidth > 800;
                              final children = [
                                 _buildOverviewCard(
                                    '💰',
                                    formatCurrency(totalRevenue),
                                    'Total Revenue',
                                    '', // No history data yet
                                    true,
                                  ),
                                  _buildOverviewCard(
                                    '🏫',
                                    activeSchools.toString(),
                                    'Active Schools',
                                    '', 
                                     true,
                                  ),
                                  _buildOverviewCard(
                                    '👥',
                                    formatNumber(totalStudents),
                                    'Total Students',
                                    '',
                                    true,
                                  ),
                                  _buildOverviewCard(
                                    '📈',
                                    formatCurrency(totalRevenue > 0 ? (totalRevenue * 1.1).toInt() : 0), // Simple projection
                                    'Expected Revenue',
                                    '',
                                    true,
                                  ),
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

                          // --- 2. Chart Section ---
                          // Period Selection
                          Center(
                            child: Container(
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(20),
                                border: Border.all(color: const Color(0xffe9ecef)),
                              ),
                              padding: const EdgeInsets.all(5),
                              child: ToggleButtons(
                                borderRadius: BorderRadius.circular(20),
                                fillColor: const Color(0xff28a745),
                                selectedColor: Colors.white,
                                color: const Color(0xff666666),
                                renderBorder: false,
                                isSelected: List.generate(
                                  4,
                                  (index) => index == _currentChartPeriodIndex,
                                ),
                                onPressed: (int index) {
                                  setState(() {
                                    _currentChartPeriodIndex = index;
                                    // Optionally fetch new data here if API supports it
                                  });
                                },
                                children: [
                                  _buildToggleButton('Monthly'),
                                  _buildToggleButton('Quarterly'),
                                  _buildToggleButton('Half-Yearly'),
                                  _buildToggleButton('Annually'),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(height: 20),
                          
                          // Chart
                          RevenueBarChart(
                            data: _chartData[_periodKeys[_currentChartPeriodIndex]]!,
                            title: '${_periodKeys[_currentChartPeriodIndex]} Revenue Comparison',
                          ),

                          const SizedBox(height: 40),

                          // --- 3. School List ---
                          const Text(
                            'School Revenue Breakdown',
                            style: TextStyle(
                              fontSize: 22,
                              fontWeight: FontWeight.bold,
                              color: Color(0xff333333),
                            ),
                          ),
                          const SizedBox(height: 20),
                          
                          if (_schools.isEmpty)
                            const Center(child: Text("No schools found."))
                          else
                            ..._schools.map((school) => Padding(
                              padding: const EdgeInsets.only(bottom: 20.0),
                              child: _buildSchoolRevenueCard(school),
                            )),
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

  Widget _buildToggleButton(String text) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 15.0),
      child: Text(text, style: const TextStyle(fontWeight: FontWeight.w600)),
    );
  }

   Widget _buildOverviewCard(
    String icon,
    String number,
    String label,
    String change,
    bool isPositive,
  ) {
    final Color changeColor = isPositive
        ? const Color(0xff28a745)
        : const Color(0xffdc3545);
    final Color bgColor = isPositive
        ? const Color.fromRGBO(40, 167, 69, 0.1)
        : const Color.fromRGBO(220, 53, 69, 0.1);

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
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 15),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: 50,
            height: 50,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(25),
              gradient: const LinearGradient(
                colors: [Color(0xff28a745), Color(0xff20c997)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
            ),
            child: Center(
              child: Text(
                icon,
                style: const TextStyle(fontSize: 20, color: Colors.white),
              ),
            ),
          ),
          const SizedBox(height: 10),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              number,
              style: TextStyle(
                fontSize: 30,
                fontWeight: FontWeight.bold,
                color: changeColor,
              ),
            ),
          ),
          const SizedBox(height: 5),
          Text(
            label,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 14, color: Color(0xff666666)),
          ),
          const SizedBox(height: 10),
          if (change.isNotEmpty)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              color: bgColor,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              change,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: changeColor,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSchoolStatItem(String number, String label, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
      decoration: BoxDecoration(
        color: const Color(0xfff8f9fa),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: const Color(0xffe9ecef)),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        mainAxisSize: MainAxisSize.min,
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              number,
              style: TextStyle(
                fontSize: 15, // Slightly smaller
                fontWeight: FontWeight.bold,
                color: color,
              ),
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 11, color: Color(0xff666666)),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }

  Widget _buildSchoolRevenueCard(School school) {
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
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 15),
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
                  borderRadius: BorderRadius.circular(30),
                  gradient: const LinearGradient(
                    colors: [Color(0xff28a745), Color(0xff20c997)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                ),
                child: Center(
                  child: Text(
                    school.avatarLetter,
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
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
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    Text(
                      school.location,
                      style: const TextStyle(
                        fontSize: 14,
                        color: Color(0xff666666),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),

          // Replaced GridView with a compact Row for better density
          Row(
            children: [
              Expanded(
                child: _buildSchoolStatItem(
                  formatNumber(school.students),
                  'Students',
                  const Color(0xff28a745),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _buildSchoolStatItem(
                  formatCurrency(school.revenue),
                  'Revenue',
                  const Color(0xff28a745),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _buildSchoolStatItem(
                  formatCurrency(school.ratePerStudent),
                  'Per Student',
                  const Color(0xff28a745),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),

          Container(
            padding: const EdgeInsets.all(15),
            decoration: BoxDecoration(
              color: const Color(0xfff8f9fa),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildBillingRow(
                  'Student Count:',
                  formatNumber(school.students),
                ),
                _buildBillingRow(
                  'Rate per Student:',
                  formatCurrency(school.ratePerStudent),
                ),
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 8),
                  child: Divider(height: 1, color: Color(0xffe9ecef)),
                ),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: _buildBillingRow(
                    'Total Bill:',
                    formatCurrency(school.revenue),
                    isTotal: true,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),

          Row(
            children: [
              Expanded(
                child: _buildActionButton(
                  'View Details',
                  const Color(0xff007bff),
                  () => _viewSchoolDetails(school),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _buildActionButton(
                  'Generate Bill',
                  const Color(0xff28a745),
                  () => _generateBill(school),
                ),
              ),
            ],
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
        mainAxisSize: MainAxisSize.min, 
        children: [
          Text(
            label,
            style: TextStyle(
              color: isTotal ? Colors.black : const Color(0xff666666),
              fontWeight: isTotal ? FontWeight.bold : FontWeight.normal,
              fontSize: isTotal ? 16 : 14,
            ),
          ),
          const SizedBox(width: 8),
          Text(
            value,
            style: TextStyle(
              color: const Color(0xff28a745),
              fontWeight: isTotal ? FontWeight.bold : FontWeight.w600,
              fontSize: isTotal ? 16 : 14,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildActionButton(String text, Color color, VoidCallback onPressed) {
    return ElevatedButton(
      onPressed: onPressed,
      style: ElevatedButton.styleFrom(
        backgroundColor: color,
        foregroundColor: Colors.white,
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        elevation: 3,
      ),
      child: Text(
        text,
        style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
      ),
    );
  }
}
