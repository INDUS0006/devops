import 'package:flutter/material.dart';
import 'services/api_service.dart';

void main() {
  runApp(const ParentPortalApp());
}

class ParentPortalApp extends StatelessWidget {
  const ParentPortalApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Parent Portal - Results',
      theme: ThemeData(
        primarySwatch: Colors.deepPurple,
        primaryColor: const Color(0xFF6A67FC),
        fontFamily: 'Roboto',
      ),
      home: const ResultsPage(),
      debugShowCheckedModeBanner: false,
    );
  }
}

class ResultsPage extends StatefulWidget {
  const ResultsPage({super.key});

  @override
  State<ResultsPage> createState() => _ResultsPageState();
}

class _ResultsPageState extends State<ResultsPage> {
  bool _isLoading = true;
  List<dynamic> _results = [];
  String _overallGrade = '-';
  double _overallPercentage = 0.0;
  String? _selectedExamType;
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';

  @override
  void initState() {
    super.initState();
    _fetchResults();
    _searchController.addListener(() {
      setState(() {
        _searchQuery = _searchController.text.toLowerCase();
      });
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _fetchResults() async {
    setState(() => _isLoading = true);
    try {
      final results = await ApiService.fetchStudentResults(
        examType: _selectedExamType == 'All' ? null : _selectedExamType,
      );
      setState(() {
        _results = results;
        _calculatePerformance(results);
        _isLoading = false;
      });
    } catch (e) {
      debugPrint('Error fetching results: $e');
      setState(() => _isLoading = false);
    }
  }

  void _calculatePerformance(List<dynamic> results) {
    final Map<String, List<int>> subjectScores = {};
    
    for (var result in results) {
      final subject = result['subject']?.toString() ?? 'Subject';
      final score = double.tryParse(result['score']?.toString() ?? '0') ?? 0;
      
      if (!subjectScores.containsKey(subject)) {
        subjectScores[subject] = [];
      }
      subjectScores[subject]!.add(score.toInt());
    }

    double totalScore = 0;
    int count = 0;

    subjectScores.forEach((subject, scores) {
      if (scores.isNotEmpty) {
        final avg = scores.reduce((a, b) => a + b) / scores.length;
        totalScore += avg;
        count++;
      }
    });

    if (count > 0) {
      _overallPercentage = totalScore / count;
      _overallGrade = _calculateGrade(_overallPercentage);
    }
  }

  String _calculateGrade(double percentage) {
    if (percentage >= 90) return 'A+';
    if (percentage >= 80) return 'A';
    if (percentage >= 70) return 'B+';
    if (percentage >= 60) return 'B';
    if (percentage >= 50) return 'C+';
    if (percentage >= 40) return 'C';
    return 'F';
  }

  Color _getScoreColor(int score) {
    if (score >= 90) return const Color(0xff27dfa2);
    if (score >= 60) return Colors.orange;
    return Colors.red;
  }

  void _showResultDetailsDialog(
    BuildContext context,
    Map<String, dynamic> data,
  ) {
    final score = double.tryParse(data["score"]?.toString() ?? '0') ?? 0;
    
    showDialog(
      context: context,
      builder: (ctx) {
        return AlertDialog(
          title: Text("${data["subject"]} - ${data["examType"]}"),
          content: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                _buildDialogDetailRow(
                  context,
                  "Score",
                  "${data["score"]}%",
                  color: _getScoreColor(score.toInt()),
                ),
                _buildDialogDetailRow(
                  context,
                  "Grade",
                  data["grade"].toString(),
                  color: const Color(0xFF7246d9),
                ),
                if (data["classAverage"] != null && (data["classAverage"] is num && data["classAverage"] > 0))
                _buildDialogDetailRow(
                  context,
                  "Class Avg",
                  "${data["classAverage"]}%",
                ),
                _buildDialogDetailRow(context, "Date", _formatDate(data["date"])),
                _buildDialogDetailRow(
                  context,
                  "Teacher",
                  data["teacher"]?.toString() ?? 'Unknown',
                ),
                const Divider(height: 20),
                const Text(
                  "Teacher Feedback:",
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 4),
                Text(
                  (data["feedback"] != null && data["feedback"].toString().isNotEmpty) 
                      ? data["feedback"].toString() 
                      : "No feedback provided."
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('Close'),
            ),
          ],
        );
      },
    );
  }
  
  String _formatDate(String? dateStr) {
    if (dateStr == null) return 'N/A';
    try {
      final date = DateTime.parse(dateStr);
      return "${date.day}/${date.month}/${date.year}";
    } catch (_) {
      return dateStr;
    }
  }

  Widget _buildDialogDetailRow(
    BuildContext context,
    String label,
    String value, {
    Color color = Colors.black87,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4.0),
      child: Row(
        children: [
          SizedBox(
            width: 90,
            child: Text(
              "$label:",
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: TextStyle(color: color, fontWeight: FontWeight.w600),
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    const appBarColor = Color(0xFF6A67FC);

    return Scaffold(
      backgroundColor: const Color(0xfff5f6fa),
      appBar: AppBar(
        automaticallyImplyLeading: false,
        backgroundColor: appBarColor,
        elevation: 0,
        toolbarHeight: 60,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.white),
          onPressed: () => Navigator.pop(context),
        ),
        title: const Text(
          "Results Dashboard",
          style: TextStyle(
            fontSize: 20,
            color: Colors.white,
            fontWeight: FontWeight.w500,
          ),
        ),
        centerTitle: false,
      ),
      body: _isLoading 
          ? const Center(child: CircularProgressIndicator(color: Color(0xFF6A67FC)))
          : SingleChildScrollView(
              padding: const EdgeInsets.only(bottom: 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 20, 16, 0),
                    child: _buildOverallSummaryCard(),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 25, 16, 0),
                    child: _buildRecentResultsList(context),
                  ),
                ],
              ),
            ),
    );
  }

  Widget _buildRecentResultsList(BuildContext context) {
    if (_results.isEmpty) {
       return const Center(
         child: Padding(
           padding: EdgeInsets.all(20.0),
           child: Text("No exam results found.", style: TextStyle(color: Colors.grey)),
         ),
       );
    }
  
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Text(
              "📋 Recent Results",
              style: TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 18,
                color: Color(0xFF34376a),
              ),
            ),
            SizedBox(
              width: 180,
              height: 40,
              child: TextField(
                controller: _searchController,
                decoration: InputDecoration(
                  hintText: 'Search exam...',
                  prefixIcon: const Icon(Icons.search, size: 20),
                  isDense: true,
                  contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(20),
                    borderSide: BorderSide(color: Colors.grey.shade300),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(20),
                    borderSide: BorderSide(color: Colors.grey.shade300),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(20),
                    borderSide: const BorderSide(color: Color(0xFF6A67FC)),
                  ),
                  filled: true,
                  fillColor: Colors.white,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 15),
        ..._results.where((r) {
          if (_searchQuery.isEmpty) return true;
          final subject = (r['subject'] ?? '').toString().toLowerCase();
          final examType = (r['examType'] ?? '').toString().toLowerCase();
          return subject.contains(_searchQuery) || examType.contains(_searchQuery);
        }).map(
          (r) => _ResultTile(
            data: r,
            onTap: () => _showResultDetailsDialog(context, r),
          ),
        ),
      ],
    );
  }

  Widget _buildOverallSummaryCard() {
    if (_results.isEmpty) return const SizedBox.shrink();
    
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF6A67FC), Color(0xFF8E8BFC)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(15),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF6A67FC).withOpacity(0.3),
            blurRadius: 10,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      padding: const EdgeInsets.all(20),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                "Overall Performance",
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                "Final Grade",
                style: TextStyle(
                  color: Colors.white.withOpacity(0.8),
                  fontSize: 14,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                _overallGrade,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 32,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
          Container(
            padding: const EdgeInsets.all(15),
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.2),
              shape: BoxShape.circle,
            ),
            child: Column(
              children: [
                const Icon(Icons.show_chart, color: Colors.white, size: 24),
                const SizedBox(height: 4),
                Text(
                  "${_overallPercentage.toStringAsFixed(1)}%",
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                  ),
                ),
              ],
            ),
          )
        ],
      ),
    );
  }

}

class _ResultTile extends StatelessWidget {
  final Map<String, dynamic> data;
  final VoidCallback onTap;

  const _ResultTile({required this.data, required this.onTap});

  Color _getGradeColor(String grade) {
    if (grade.contains('+') || grade.startsWith('A') || grade.startsWith('B')) {
      return const Color(0xFF7246d9);
    }
    return Colors.grey;
  }
  
  String _formatDate(String? dateStr) {
    if (dateStr == null) return '';
    try {
      final date = DateTime.parse(dateStr);
      return "${date.day}/${date.month}/${date.year}";
    } catch (_) {
      return dateStr;
    }
  }

  @override
  Widget build(BuildContext context) {
    final score = data['score']?.toString() ?? '0';
    final grade = data['grade']?.toString() ?? '-';
    final subject = data['subject']?.toString() ?? 'Subject';
    final examType = data['examType']?.toString() ?? 'Exam';
    final date = _formatDate(data['date']?.toString());
  
    return Card(
      elevation: 2,
      margin: const EdgeInsets.only(bottom: 10),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      subject,
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 16.5,
                        color: Color(0xFF34376a),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      "$examType • $date",
                      style: const TextStyle(color: Colors.grey, fontSize: 13),
                    ),
                  ],
                ),
              ),
              Container(
                margin: const EdgeInsets.symmetric(horizontal: 10),
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xff27dfa2).withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  "$score%",
                  style: const TextStyle(
                    color: Color(0xff27dfa2),
                    fontWeight: FontWeight.bold,
                    fontSize: 15,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: _getGradeColor(grade),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  grade,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w600,
                    fontSize: 15,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
