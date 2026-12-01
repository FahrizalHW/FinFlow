import 'package:flutter/material.dart';
import '../constants/app_colors.dart';
import '../state/app_state.dart';
import 'account/account_screen.dart';
import 'ai/ai_screen.dart';
import 'history/history_screen.dart';
import 'home/home_screen.dart';
import 'transaction/add_transaction_screen.dart';

class MainNavigationScreen extends StatefulWidget {
  const MainNavigationScreen({super.key});

  @override
  State<MainNavigationScreen> createState() => _MainNavigationScreenState();
}

class _MainNavigationScreenState extends State<MainNavigationScreen> {
  // 0: Beranda, 1: Riwayat, 2: Tanya AI, 3: Akun
  int _selectedTab = 0;

  final List<Widget> _pages = const [
    HomeScreen(),
    HistoryScreen(),
    AiScreen(),
    AccountScreen(),
  ];

  void _selectTab(int tab) {
    setState(() {
      _selectedTab = tab;
    });
    AppStateScope.of(context).setNavIndex(tab);
  }

  void _openAddTransaction() {
    Navigator.of(
      context,
    ).push(MaterialPageRoute(builder: (_) => const AddTransactionScreen()));
  }

  @override
  Widget build(BuildContext context) {
    final state = AppStateScope.of(context);
    if (state.activeNavIndex != _selectedTab) {
      _selectedTab = state.activeNavIndex;
    }

    return Scaffold(
      body: IndexedStack(index: _selectedTab, children: _pages),
      bottomNavigationBar: Container(
        decoration: const BoxDecoration(
          color: AppColors.primary,
          boxShadow: [
            BoxShadow(
              color: Colors.black12,
              blurRadius: 8,
              offset: Offset(0, -2),
            ),
          ],
        ),
        child: SafeArea(
          child: Container(
            height: 64,
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                _buildNavItem(
                  tab: 0,
                  icon: Icons.home_rounded,
                  label: 'Beranda',
                ),
                _buildNavItem(
                  tab: 1,
                  icon: Icons.receipt_long_rounded,
                  label: 'Riwayat',
                ),
                _buildCenterAddButton(),
                _buildNavItem(
                  tab: 2,
                  icon: Icons.smart_toy_rounded,
                  label: 'Tanya AI',
                ),
                _buildNavItem(
                  tab: 3,
                  icon: Icons.person_rounded,
                  label: 'Akun',
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildNavItem({
    required int tab,
    required IconData icon,
    required String label,
  }) {
    final isActive = _selectedTab == tab;
    final color = isActive ? Colors.white : Colors.white.withAlpha(190);

    return InkWell(
      onTap: () => _selectTab(tab),
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 22, color: color),
            const SizedBox(height: 3),
            Text(
              label,
              style: TextStyle(
                fontSize: 11,
                fontWeight: isActive ? FontWeight.w700 : FontWeight.w500,
                color: color,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCenterAddButton() {
    return GestureDetector(
      onTap: _openAddTransaction,
      child: Container(
        width: 44,
        height: 44,
        decoration: BoxDecoration(
          color: Colors.white,
          shape: BoxShape.circle,
          boxShadow: [
            BoxShadow(
              color: Colors.black.withAlpha(40),
              blurRadius: 8,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: const Icon(
          Icons.add_rounded,
          color: AppColors.primary,
          size: 32,
        ),
      ),
    );
  }
}