import 'package:flutter/material.dart';
import 'widgets/per_user_total_minutes_widget.dart';

/// Screen that displays total minutes recorded for each user
class PerUserMinutesScreen extends StatefulWidget {
  const PerUserMinutesScreen({super.key});

  @override
  State<PerUserMinutesScreen> createState() => _PerUserMinutesScreenState();
}

class _PerUserMinutesScreenState extends State<PerUserMinutesScreen> {
  bool _showUserIds = false;
  int _maxUsers = 50;
  bool _sortByMinutes = true;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('User Recording Statistics'),
        backgroundColor: Colors.deepPurple,
        foregroundColor: Colors.white,
        actions: [
          PopupMenuButton<String>(
            onSelected: (value) {
              setState(() {
                switch (value) {
                  case 'toggle_ids':
                    _showUserIds = !_showUserIds;
                    break;
                  case 'sort_minutes':
                    _sortByMinutes = true;
                    break;
                  case 'sort_recordings':
                    _sortByMinutes = false;
                    break;
                  case 'limit_25':
                    _maxUsers = 25;
                    break;
                  case 'limit_50':
                    _maxUsers = 50;
                    break;
                  case 'limit_100':
                    _maxUsers = 100;
                    break;
                  case 'no_limit':
                    _maxUsers = 0;
                    break;
                }
              });
            },
            itemBuilder: (context) => [
              PopupMenuItem(
                value: 'toggle_ids',
                child: Row(
                  children: [
                    Icon(
                      _showUserIds ? Icons.visibility_off : Icons.visibility,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      _showUserIds
                          ? 'Hide Full User IDs'
                          : 'Show Full User IDs',
                    ),
                  ],
                ),
              ),
              const PopupMenuDivider(),
              PopupMenuItem(
                value: 'sort_minutes',
                child: Row(
                  children: [
                    Icon(_sortByMinutes ? Icons.check : Icons.access_time),
                    const SizedBox(width: 8),
                    const Text('Sort by Total Minutes'),
                  ],
                ),
              ),
              PopupMenuItem(
                value: 'sort_recordings',
                child: Row(
                  children: [
                    Icon(!_sortByMinutes ? Icons.check : Icons.mic),
                    const SizedBox(width: 8),
                    const Text('Sort by Recording Count'),
                  ],
                ),
              ),
              const PopupMenuDivider(),
              PopupMenuItem(
                value: 'limit_25',
                child: Row(
                  children: [
                    Icon(_maxUsers == 25 ? Icons.check : Icons.filter_list),
                    const SizedBox(width: 8),
                    const Text('Show Top 25'),
                  ],
                ),
              ),
              PopupMenuItem(
                value: 'limit_50',
                child: Row(
                  children: [
                    Icon(_maxUsers == 50 ? Icons.check : Icons.filter_list),
                    const SizedBox(width: 8),
                    const Text('Show Top 50'),
                  ],
                ),
              ),
              PopupMenuItem(
                value: 'limit_100',
                child: Row(
                  children: [
                    Icon(_maxUsers == 100 ? Icons.check : Icons.filter_list),
                    const SizedBox(width: 8),
                    const Text('Show Top 100'),
                  ],
                ),
              ),
              PopupMenuItem(
                value: 'no_limit',
                child: Row(
                  children: [
                    Icon(_maxUsers == 0 ? Icons.check : Icons.all_inclusive),
                    const SizedBox(width: 8),
                    const Text('Show All Users'),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: PerUserTotalMinutesWidget(
          key: ValueKey(
            '$_showUserIds-$_maxUsers-$_sortByMinutes',
          ), // Force rebuild on changes
          showUserIds: _showUserIds,
          maxUsers: _maxUsers,
          sortByMinutes: _sortByMinutes,
        ),
      ),
    );
  }
}
