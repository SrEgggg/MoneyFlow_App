import 'package:go_router/go_router.dart';
import '../../app/router.dart';
import 'package:flutter/material.dart';
import 'calendar_tab.dart';
import 'performance_summary.dart';

class PerformanceScreen extends StatelessWidget {
  const PerformanceScreen({super.key});
  @override
  Widget build(BuildContext context) => DefaultTabController(
    length: 2,
    child: Scaffold(
      appBar: AppBar(
        title: const Text('Performance'),
        actions: [
          PopupMenuButton<String>(
            tooltip: 'Performance tools',
            onSelected: (route) => context.push(route),
            itemBuilder: (_) => [
              const PopupMenuItem(
                value: Routes.performanceJournal,
                child: Row(
                  children: [
                    Icon(Icons.book_outlined, size: 20),
                    SizedBox(width: 12),
                    Text('Journal'),
                  ],
                ),
              ),
              const PopupMenuItem(
                value: Routes.performanceReviews,
                child: Row(
                  children: [
                    Icon(Icons.assessment_outlined, size: 20),
                    SizedBox(width: 12),
                    Flexible(child: Text('Monthly reviews')),
                  ],
                ),
              ),
              const PopupMenuItem(
                value: Routes.performanceStreaks,
                child: Row(
                  children: [
                    Icon(Icons.fireplace_outlined, size: 20),
                    SizedBox(width: 12),
                    Text('Streaks'),
                  ],
                ),
              ),
              const PopupMenuItem(
                value: Routes.performanceAchievements,
                child: Row(
                  children: [
                    Icon(Icons.emoji_events_outlined, size: 20),
                    SizedBox(width: 12),
                    Text('Achievements'),
                  ],
                ),
              ),
              const PopupMenuItem(
                value: Routes.performanceAdvanced,
                child: Row(
                  children: [
                    Icon(Icons.insights_outlined, size: 20),
                    SizedBox(width: 12),
                    Flexible(child: Text('Advanced analytics')),
                  ],
                ),
              ),
            ],
          ),
        ],
        bottom: const TabBar(
          tabs: [
            Tab(text: 'Overview'),
            Tab(text: 'Calendar'),
          ],
        ),
      ),
      body: const TabBarView(children: [PerformanceSummary(), CalendarTab()]),
    ),
  );
}
