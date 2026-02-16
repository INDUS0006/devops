// Combined Daily Tasks & Homework page for parent portal

import 'package:flutter/material.dart';
import 'parent-daily-task.dart';
import 'parent-homework.dart';

/// Single page showing Daily Tasks and Homework in two tabs.
class DailyTasksAndHomeworkPage extends StatelessWidget {
  const DailyTasksAndHomeworkPage({super.key});

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: const Text(
            'Daily Tasks & Homework',
            style: TextStyle(fontWeight: FontWeight.bold, color: Colors.white),
          ),
          centerTitle: true,
          backgroundColor: const Color(0xFF667eea),
          leading: IconButton(
            icon: const Icon(Icons.arrow_back, color: Colors.white),
            onPressed: () => Navigator.pop(context),
          ),
          bottom: const TabBar(
            labelColor: Colors.white,
            unselectedLabelColor: Colors.white70,
            indicatorColor: Colors.white,
            tabs: [
              Tab(text: 'Daily Tasks', icon: Icon(Icons.check_circle_outline)),
              Tab(text: 'Homework', icon: Icon(Icons.assignment)),
            ],
          ),
        ),
        body: const TabBarView(
          children: [
            DailyTasksPage(showAppBar: false),
            HomeworkDashboardScreen(showAppBar: false),
          ],
        ),
      ),
    );
  }
}
