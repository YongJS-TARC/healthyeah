import 'package:flutter/material.dart';
import 'package:healthyeah/screens/home_screen.dart';
import 'package:healthyeah/screens/smart_search_screen.dart';
import 'package:healthyeah/screens/chatbot_screen.dart';
import 'package:healthyeah/screens/saved_screen.dart';
import 'package:healthyeah/screens/profile_screen.dart';
import 'package:healthyeah/services/ai_service.dart';

// --- NEW: Global Key lets any screen control the tabs! ---
final GlobalKey<_MainNavigationState> mainNavKey = GlobalKey<_MainNavigationState>();

class MainNavigation extends StatefulWidget {
  MainNavigation() : super(key: mainNavKey);

  @override
  State<MainNavigation> createState() => _MainNavigationState();
}

class _MainNavigationState extends State<MainNavigation> {
  int _currentIndex = 0;

  @override
  void initState() {
    super.initState();
    AiService().wakeUpServer(); // Starts waking up Render the moment the user logs in!
  }

  // --- NEW: Function to switch tabs dynamically ---
  void switchTab(int index) {
    setState(() {
      _currentIndex = index;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      // --- NEW: IndexedStack remembers your scroll position on each tab! ---
      body: IndexedStack(
        index: _currentIndex,
        children: [
          // TAB 0: HOME
          // Wrapped in a Nested Navigator so "See All" opens INSIDE the tab,
          // keeping the bottom bar visible!
          Navigator(
            onGenerateRoute: (settings) => MaterialPageRoute(
              builder: (context) => const HomeScreen(),
            ),
          ),

          // TAB 1: AI SEARCH
          const SmartSearchScreen(),

          // TAB 2: SAVED
          const SavedScreen(),

          // TAB 3: PROFILE
          const ProfileScreen(),
        ],
      ),

      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _currentIndex,
        onTap: switchTab, // Uses our new function
        type: BottomNavigationBarType.fixed,
        selectedItemColor: const Color(0xFF163329),
        unselectedItemColor: Colors.grey,
        items: const [
          BottomNavigationBarItem(icon: Icon(Icons.home_outlined), activeIcon: Icon(Icons.home), label: 'Home'),
          BottomNavigationBarItem(icon: Icon(Icons.search_outlined), activeIcon: Icon(Icons.search), label: 'AI Search'),
          BottomNavigationBarItem(icon: Icon(Icons.bookmark_outline), activeIcon: Icon(Icons.bookmark), label: 'Saved'),
          BottomNavigationBarItem(icon: Icon(Icons.person_outline), activeIcon: Icon(Icons.person), label: 'Profile'),
        ],
      ),
      floatingActionButtonLocation: FloatingActionButtonLocation.centerDocked,
      floatingActionButton: FloatingActionButton(
        backgroundColor: const Color(0xFF163329),
        onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ChatbotScreen())),
        child: const Icon(Icons.auto_awesome, color: Colors.white),
      ),
    );
  }
}