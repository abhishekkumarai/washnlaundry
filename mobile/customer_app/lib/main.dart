import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'providers/app_state.dart';
import 'screens/catalog_screen.dart';
import 'screens/home_screen.dart';
import 'screens/profile_screen.dart';
import 'screens/tracking_screen.dart';
import 'theme/app_theme.dart';
import 'widgets/app_chrome.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(
    ChangeNotifierProvider(
      create: (_) => AppState(),
      child: const WashNLaundryCustomerApp(),
    ),
  );
}

class WashNLaundryCustomerApp extends StatelessWidget {
  const WashNLaundryCustomerApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'WashNLaundry',
      debugShowCheckedModeBanner: false,
      theme: buildAppTheme(),
      home: const _RootShell(),
    );
  }
}

class _RootShell extends StatelessWidget {
  const _RootShell();

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    if (state.initializing) {
      return const Scaffold(
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.local_laundry_service_rounded, size: 48, color: AppColors.navy),
              SizedBox(height: 12),
              CircularProgressIndicator(),
            ],
          ),
        ),
      );
    }

    const tabs = [
      HomeScreen(),
      CatalogScreen(embedded: true),
      TrackingScreen(),
      ProfileScreen(),
    ];

    return Scaffold(
      body: IndexedStack(index: state.currentTab, children: tabs),
      bottomNavigationBar: WashBottomNav(
        currentIndex: state.currentTab,
        onTap: state.setTab,
      ),
    );
  }
}
