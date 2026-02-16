import 'package:flutter/material.dart';
import 'teacher-grades.dart';
import 'Teacher_Results.dart';

class TeacherResultsGradesHub extends StatefulWidget {
  final int initialTabIndex;
  const TeacherResultsGradesHub({super.key, this.initialTabIndex = 0});

  @override
  State<TeacherResultsGradesHub> createState() => _TeacherResultsGradesHubState();
}

class _TeacherResultsGradesHubState extends State<TeacherResultsGradesHub> {
  final ValueNotifier<int> _refreshNotifier = ValueNotifier<int>(0);
  bool _showBackToExamsAppBar = false;
  final ValueNotifier<int> _backToExamsNotifier = ValueNotifier<int>(0);

  @override
  void dispose() {
    _refreshNotifier.dispose();
    _backToExamsNotifier.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      initialIndex: widget.initialTabIndex,
      child: Scaffold(
        appBar: _showBackToExamsAppBar
            ? AppBar(
                leading: IconButton(
                  icon: const Icon(Icons.arrow_back),
                  onPressed: () {
                    _backToExamsNotifier.value++;
                  },
                ),
                title: const Text(
                  'Back to Exams',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                    fontSize: 18,
                  ),
                ),
                backgroundColor: const Color(0xFF1E3A8A),
                iconTheme: const IconThemeData(color: Colors.white),
              )
            : AppBar(
                title: const Text(
                  'Results & Grades',
                  style: TextStyle(fontWeight: FontWeight.bold, color: Colors.white),
                ),
                backgroundColor: const Color(0xFF1E3A8A),
                iconTheme: const IconThemeData(color: Colors.white),
                bottom: const TabBar(
                  labelColor: Colors.white,
                  unselectedLabelColor: Colors.white70,
                  indicatorColor: Colors.white,
                  indicatorWeight: 3,
                  tabs: [
                    Tab(icon: Icon(Icons.analytics), text: 'Results'),
                    Tab(icon: Icon(Icons.edit_note), text: 'Grades'),
                  ],
                ),
              ),
        body: TabBarView(
          children: [
            EnterResultsScreen(
              isEmbedded: true,
              refreshNotifier: _refreshNotifier,
              onEnterMarksViewChanged: (bool isInEnterMarksView) {
                setState(() => _showBackToExamsAppBar = isInEnterMarksView);
              },
              backToExamsNotifier: _backToExamsNotifier,
            ),
            GradesDashboard(
              isEmbedded: true,
              refreshNotifier: _refreshNotifier,
            ),
          ],
        ),
      ),
    );
  }
}
