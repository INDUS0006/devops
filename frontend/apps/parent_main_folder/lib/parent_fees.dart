import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'services/api_service.dart';
import 'package:url_launcher/url_launcher.dart';
import 'services/download_service.dart';

void main() {
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Student Fees Portal',
      theme: ThemeData(primarySwatch: Colors.blue, useMaterial3: true),
      home: const StudentFeesPage(),
      debugShowCheckedModeBanner: false,
    );
  }
}

class StudentFeesPage extends StatefulWidget {
  const StudentFeesPage({super.key});

  @override
  State<StudentFeesPage> createState() => _StudentFeesPageState();
}

class _StudentFeesPageState extends State<StudentFeesPage> {
  // --- Data ---
  List<dynamic> _feeStructure = [];
  Map<String, dynamic>? _summary;
  bool _isLoading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadFeesData();
  }

  Future<void> _loadFeesData() async {
    if (!mounted) return;
    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final results = await Future.wait([
        ApiService.fetchFees(),
        ApiService.fetchFeeSummary(),
      ]);

      if (!mounted) return;
      setState(() {
        _feeStructure = (results[0] as List<dynamic>?) ?? [];
        _summary = (results[1] as Map<String, dynamic>?) ?? {};
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = "Failed to load fees data: $e";
        _isLoading = false;
      });
    }
  }



  // --- Logic Helpers ---

  void _showMsg(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  /// Build full URL for receipt (relative paths use same server as API).
  String _fullReceiptUrl(String receiptUrl) {
    if (receiptUrl.startsWith('http')) return receiptUrl;
    final String base = ApiService.baseUrl.replaceFirst(RegExp(r'/api$'), '');
    final String separator = receiptUrl.startsWith('/') ? '' : '/';
    return '$base$separator$receiptUrl';
  }

  /// Open receipt in browser / external viewer (View button).
  Future<void> _viewReceipt(String receiptUrl) async {
    try {
      final fullUrl = _fullReceiptUrl(receiptUrl);
      final uri = Uri.parse(fullUrl);
      if (await canLaunchUrl(uri)) {
        await launchUrl(uri, mode: LaunchMode.externalApplication);
      } else {
        _showMsg('Cannot open receipt');
      }
    } catch (e) {
      _showMsg('Error opening receipt: $e');
    }
  }

  /// Save receipt file to device (Download button).
  Future<void> _downloadReceipt(String receiptUrl) async {
    try {
      final fullUrl = _fullReceiptUrl(receiptUrl);

      String fileName = 'receipt.pdf';
      try {
        final uri = Uri.parse(fullUrl);
        fileName = uri.pathSegments.last;
        if (fileName.isEmpty) fileName = 'receipt.pdf';
      } catch (_) {}

      _showMsg('Starting download...');
      await DownloadService.downloadFile(fullUrl, fileName);
      _showMsg('Download started successfully');
    } catch (e) {
      _showMsg('Error downloading receipt: $e');
    }
  }

  void _showDownloadStatementModal(BuildContext context) {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (BuildContext context) {
        return Container(
          padding: const EdgeInsets.all(25),
          height: 350,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                "Download Full Statement",
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
              ),
              const Divider(),
              _modalDetailRow("Format:", "PDF (Recommended)"),
              _modalDetailRow("Period:", "2024 Academic Year"),
              _modalDetailRow("Status:", "Ready to Generate"),
              const Spacer(),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: () => _showMsg("Downloading receipt..."),
                  icon: const Icon(Icons.download, color: Colors.white),
                  label: const Text(
                    "Download Now",
                    style: TextStyle(color: Colors.white),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xff667eea),
                    padding: const EdgeInsets.symmetric(vertical: 15),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              SizedBox(
                width: double.infinity,
                child: TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text("Cancel"),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _modalDetailRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8.0),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: const TextStyle(
              color: Colors.black87,
              fontWeight: FontWeight.w500,
            ),
          ),
          Text(value, style: const TextStyle(color: Colors.grey)),
        ],
      ),
    );
  }

  void _showFeeDetailModal(BuildContext context, Map<String, dynamic> item) {
    final currencyFormatter = NumberFormat('#,##0');

    String getTitle() {
      return item['description'] ?? "Fee Detail";
    }

    Widget buildSpecificDetails() {
      return Column(
        children: [
          _modalDetailRow("Due Date:", item['due_date'] ?? "N/A"),
          _modalDetailRow("Created At:", item['created_at']?.split('T')[0] ?? "N/A"),
          _modalDetailRow(
            "Status:",
            (item['status']?.toString().toUpperCase() ?? 'PENDING'),
          ),
        ],
      );
    }

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(25)),
      ),
      builder: (BuildContext context) {
        return Padding(
          padding: EdgeInsets.only(
            top: MediaQuery.of(context).padding.top,
            bottom: MediaQuery.of(context).viewInsets.bottom,
          ),
          child: SingleChildScrollView(
            child: Container(
              padding: const EdgeInsets.all(25),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Center(
                    child: Container(
                      width: 40,
                      height: 5,
                      margin: const EdgeInsets.only(bottom: 20),
                      decoration: BoxDecoration(
                        color: Colors.grey[300],
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                  ),
                  Text(
                    getTitle(),
                    style: const TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const Divider(height: 20),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        "Amount:",
                        style: TextStyle(fontSize: 16, color: Colors.grey[700]),
                      ),
                      Text(
                        "₹${currencyFormatter.format(item['amount'])}",
                        style: const TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.w900,
                          color: Color(0xff764ba2),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 15),
                  buildSpecificDetails(),
                  
                  // Show receipt info if available
                  if (item['receipt_image'] != null || item['receipt_link'] != null) ...[
                    const SizedBox(height: 15),
                    const Divider(),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Icon(Icons.receipt_long, color: Colors.green.shade700, size: 20),
                        const SizedBox(width: 8),
                        const Text(
                          'Receipt Available',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                            color: Colors.black87,
                          ),
                        ),
                      ],
                    ),
                  ],
                  
                  const SizedBox(height: 20),
                  
                  // Action buttons
                  // Action buttons
                  // Action buttons
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () {
                            final receiptUrl = item['receipt_image'] ?? item['receipt_link'];
                            if (receiptUrl != null) {
                              _viewReceipt(receiptUrl);
                            } else {
                              _showMsg('No receipt available to view');
                            }
                          },
                          icon: const Icon(Icons.visibility),
                          label: const Text('View'),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: const Color(0xff667eea),
                            side: const BorderSide(color: Color(0xff667eea)),
                            padding: const EdgeInsets.symmetric(vertical: 15),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 15),
                      Expanded(
                        child: ElevatedButton.icon(
                          onPressed: () {
                            final receiptUrl = item['receipt_image'] ?? item['receipt_link'];
                            if (receiptUrl != null) {
                              _downloadReceipt(receiptUrl);
                            } else {
                              _showMsg('No receipt available to download');
                            }
                          },
                          icon: const Icon(Icons.download, color: Colors.white),
                          label: const Text(
                            'Download',
                            style: TextStyle(color: Colors.white),
                          ),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xff51cf66),
                            padding: const EdgeInsets.symmetric(vertical: 15),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _sectionTitle(String emoji, String text) => Padding(
    padding: const EdgeInsets.only(left: 16, right: 16, top: 16, bottom: 8),
    child: Row(
      children: [
        Text(emoji, style: const TextStyle(fontSize: 22)),
        const SizedBox(width: 8),
        Text(
          text,
          style: const TextStyle(
            fontWeight: FontWeight.bold,
            fontSize: 18,
            color: Color(0xff333333),
          ),
        ),
      ],
    ),
  );

  Widget _summaryDetailRow(String label, String value, Color valueColor) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4.0),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: TextStyle(color: Colors.grey[700], fontSize: 14)),
          Text(
            value,
            style: TextStyle(
              fontWeight: FontWeight.bold,
              fontSize: 16,
              color: valueColor,
            ),
          ),
        ],
      ),
    );
  }


  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return Scaffold(
        appBar: AppBar(
          title: const Text("Fees & Payments 💰", style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
          backgroundColor: const Color(0xff667eea),
        ),
        body: const Center(child: CircularProgressIndicator()),
      );
    }

    if (_error != null) {
      return Scaffold(
        appBar: AppBar(
          title: const Text("Fees & Payments 💰", style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
          backgroundColor: const Color(0xff667eea),
        ),
        body: SafeArea(
          child: Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(_error!, style: const TextStyle(color: Colors.red)),
                ElevatedButton(onPressed: _loadFeesData, child: const Text("Retry")),
              ],
            ),
          ),
        ),
      );
    }

    // Extract summary data
    final summary = _summary ?? {};
    final double paidAmount = double.tryParse(summary['total_paid']?.toString() ?? '0') ?? 0;
    final double pendingAmount = double.tryParse(summary['total_pending']?.toString() ?? '0') ?? 0;
    final double overdueAmount = double.tryParse(summary['total_overdue']?.toString() ?? '0') ?? 0;
    final double dueAmount = pendingAmount + overdueAmount;
    final double totalFees = paidAmount + dueAmount;
    
    // Safety check for NaN or Infinity
    int paymentProgress = 0;
    if (totalFees > 0 && !totalFees.isNaN && !totalFees.isInfinite) {
      paymentProgress = ((paidAmount / totalFees) * 100).round().clamp(0, 100);
    }

    final primaryColor = const Color(0xff667eea);
    final currencyFormatter = NumberFormat('#,##0');

    return Scaffold(
      backgroundColor: const Color(0xfff8f9fa),
      appBar: AppBar(
        title: const Text(
          "Fees & Payments 💰",
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
        ),
        backgroundColor: primaryColor,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.white),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: _loadFeesData,
          child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 16),
              _buildSummaryCard(
                totalFees.round(),
                paidAmount.round(),
                dueAmount.round(),
                paymentProgress,
                currencyFormatter,
              ),
              const SizedBox(height: 16),
              _buildStatCards(
                totalFees.round(),
                paidAmount.round(),
                dueAmount.round(),
                paymentProgress,
                currencyFormatter,
              ),
              const SizedBox(height: 24),

              // 1. Annual Fee Structure
              _sectionTitle("📋", "Annual Fee Structure"),
              _buildFeeStructureList(),
              const SizedBox(height: 30),
            ],
          ),
        ),
        ),
      ),
    );
  }


  Widget _buildSummaryCard(
    int total,
    int paid,
    int due,
    int progress,
    NumberFormat formatter,
  ) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16.0),
      child: Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(15),
          boxShadow: [
            BoxShadow(
              color: const Color(0xff667eea).withValues(alpha: 0.15),
              blurRadius: 15,
              offset: const Offset(0, 5),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              "Annual Payment Summary",
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
            ),
            const Divider(height: 25),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  "Payment Progress",
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                ),
                Text(
                  "$progress%",
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                    color: Color(0xff667eea),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            ClipRRect(
              borderRadius: BorderRadius.circular(5),
              child: LinearProgressIndicator(
                value: progress / 100,
                backgroundColor: const Color(0xffe9ecef),
                valueColor: const AlwaysStoppedAnimation<Color>(
                  Color(0xff667eea),
                ),
                minHeight: 10,
              ),
            ),
            const Divider(height: 25),
            _summaryDetailRow(
              "Total Annual Fees",
              "₹${formatter.format(total)}",
              Colors.black87,
            ),
            _summaryDetailRow(
              "Amount Paid",
              "₹${formatter.format(paid)}",
              const Color(0xff51cf66),
            ),
            _summaryDetailRow(
              "Remaining Due",
              "₹${formatter.format(due)}",
              Colors.red,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStatCards(
    int totalFees,
    int paidAmount,
    int dueAmount,
    int paymentProgress,
    NumberFormat formatter,
  ) {
    final stats = [
      {
        'emoji': '💸',
        'number': "₹${formatter.format(dueAmount)}",
        'label': 'Amount Due',
        'color': Colors.red,
      },
      {
        'emoji': '✅',
        'number': "₹${formatter.format(paidAmount)}",
        'label': 'Paid',
        'color': const Color(0xff51cf66),
      },
    ];

    return SizedBox(
      height: 110,
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        itemCount: stats.length,
        itemBuilder: (context, index) {
          final stat = stats[index];
          final Color accentColor = stat['color'] as Color;
          return Container(
            width: 140,
            height: 110, // Matching the requested rectangle look
            margin: const EdgeInsets.only(right: 12),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(15),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.06),
                  blurRadius: 10,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Column(
              children: [
                // Top Bar
                Container(
                  height: 4,
                  decoration: BoxDecoration(
                    color: accentColor,
                    borderRadius: const BorderRadius.only(
                      topLeft: Radius.circular(15),
                      topRight: Radius.circular(15),
                    ),
                  ),
                ),
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        stat['emoji'] as String,
                        style: const TextStyle(fontSize: 24),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        stat['number'] as String,
                        style: const TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                          color: Colors.black87,
                        ),
                      ),
                      Text(
                        stat['label'] as String,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: Colors.grey.shade600,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildFeeStructureList() {
    final currencyFormatter = NumberFormat('#,##0');
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Column(
        children: (_feeStructure ?? [])
            .map(
              (fee) => GestureDetector(
                onTap: () => _showFeeDetailModal(context, fee),
                child: Card(
                  margin: const EdgeInsets.only(bottom: 12),
                  elevation: 2,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: ListTile(
                    leading: const Icon(
                      Icons.attach_money,
                      color: Color(0xff667eea),
                      size: 30,
                    ),
                    title: Text(
                      fee['description'] ?? "Fee Item",
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                    subtitle: Text(
                      "Due Date: ${fee['due_date']}",
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    trailing: Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          "₹${currencyFormatter.format(double.tryParse(fee['amount'].toString()) ?? 0)}",
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            color: (fee['status'] == 'paid')
                                ? const Color(0xff51cf66)
                                : Colors.red,
                          ),
                        ),
                        Text(
                          (fee['status']?.toString().toUpperCase() ?? 'PENDING'),
                          style: TextStyle(
                            fontSize: 12,
                            color: Colors.grey[600],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            )
            .toList(),
      ),
    );
  }

}
