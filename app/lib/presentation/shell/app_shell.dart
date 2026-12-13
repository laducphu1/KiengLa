import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../pages/collection_page.dart';
import '../pages/settings_page.dart';
import '../pages/spaces_page.dart';
import '../pages/today_page.dart';
import 'nav_cubit.dart';

/// Thanh điều hướng 5 mục: Hôm nay · Bộ sưu tập · + · Không gian · Cài đặt.
class AppShell extends StatelessWidget {
  const AppShell({super.key});

  static const _addIndex = 2;

  static int _navIndexOf(AppTab tab) => switch (tab) {
        AppTab.today => 0,
        AppTab.collection => 1,
        AppTab.spaces => 3,
        AppTab.settings => 4,
      };

  static AppTab _tabAt(int navIndex) => switch (navIndex) {
        0 => AppTab.today,
        1 => AppTab.collection,
        3 => AppTab.spaces,
        _ => AppTab.settings,
      };

  @override
  Widget build(BuildContext context) {
    final tab = context.watch<NavCubit>().state;
    return Scaffold(
      body: IndexedStack(
        index: tab.index,
        children: const [
          TodayPage(),
          CollectionPage(),
          SpacesPage(),
          SettingsPage(),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _navIndexOf(tab),
        onDestinationSelected: (i) => i == _addIndex
            ? addPlantAndReport(context)
            : context.read<NavCubit>().select(_tabAt(i)),
        destinations: const [
          NavigationDestination(
              icon: Icon(Icons.wb_sunny_outlined), label: 'Hôm nay'),
          NavigationDestination(
              icon: Icon(Icons.grid_view_outlined), label: 'Bộ sưu tập'),
          NavigationDestination(
              icon: Icon(Icons.add_circle_outline), label: 'Thêm cây'),
          NavigationDestination(
              icon: Icon(Icons.map_outlined), label: 'Không gian'),
          NavigationDestination(
              icon: Icon(Icons.settings_outlined), label: 'Cài đặt'),
        ],
      ),
    );
  }
}
