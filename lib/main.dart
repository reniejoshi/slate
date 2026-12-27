import 'package:flutter/material.dart';

import 'widgets/side_nav_bar.dart';

void main() => runApp(const MyApp());

const Color catppuccinBlack = Color(0xff11111b);
const Color catppuccinText = Color(0xffcdd6f4);
const Color catppuccinSurface = Color(0xff1e1e2e);

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  static const appTitle = 'Planner';

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: appTitle,
      theme: ThemeData(
        brightness: Brightness.dark,
        scaffoldBackgroundColor: catppuccinBlack,
        colorScheme: const ColorScheme.dark(
          surface: catppuccinSurface,
          onSurface: catppuccinText,
        ),
        appBarTheme: const AppBarTheme(
          backgroundColor: catppuccinBlack,
          foregroundColor: catppuccinText,
        ),
      ),
      home: const MyHomePage(),
    );
  }
}

class MyHomePage extends StatefulWidget {
  const MyHomePage({super.key});

  @override
  State<MyHomePage> createState() => _MyHomePageState();
}

class _MyHomePageState extends State<MyHomePage> {
  int _selectedIndex = 3;
  bool _isDrawerOpen = true;
  static const TextStyle optionStyle = TextStyle(
    fontSize: 30,
    fontWeight: FontWeight.bold,
  );
  static const List<Widget> _widgetOptions = <Widget>[
    Text('Project #1', style: optionStyle),
    Text('Project #2', style: optionStyle),
    Text('Project #3', style: optionStyle),
    Text('Inbox', style: optionStyle),
    Text('Today', style: optionStyle),
    Text('Scheduled', style: optionStyle),
    Text('Labels', style: optionStyle),
  ];

  void _onItemTapped(int index) {
    setState(() {
      _selectedIndex = index;
    });
  }

  void _toggleDrawer() {
    setState(() {
      _isDrawerOpen = !_isDrawerOpen;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Row(
        children: [
          AnimatedContainer(
            key: const ValueKey('sidebar'),
            duration: const Duration(milliseconds: 250),
            curve: Curves.easeInOut,
            width: _isDrawerOpen ? sideNavBarWidth : 0,
            height: double.infinity,
            child: ClipRect(
              child: OverflowBox(
                alignment: Alignment.centerLeft,
                minWidth: sideNavBarWidth,
                maxWidth: sideNavBarWidth,
                child: SideNavBar(onItemTapped: _onItemTapped),
              ),
            ),
          ),
          Expanded(
            child: Column(
              children: [
                SizedBox(
                  height: kToolbarHeight,
                  child: Align(
                    alignment: Alignment.centerRight,
                    child: IconButton(
                      onPressed: _toggleDrawer,
                      icon: Icon(
                        _isDrawerOpen ? Icons.chevron_left : Icons.menu,
                      ),
                    ),
                  ),
                ),
                Expanded(
                  child: Center(
                    key: const ValueKey('mainContent'),
                    child: _widgetOptions[_selectedIndex],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
