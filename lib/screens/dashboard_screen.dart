import 'package:flutter/material.dart';
import 'package:plant_pal/screens/components/leaderboard.dart';
import 'package:plant_pal/screens/components/plant_list.dart';
import 'package:plant_pal/screens/components/profile.dart';

class DashboardScreen extends StatefulWidget{
  @override 
  _DashboardScreenState createState() => _DashboardScreenState();

}

class _DashboardScreenState extends State<DashboardScreen>{

  int _selectedIndex = 0;

  void dispose(){
    super.dispose();
  }

  void _onItemTapped(int index){
    setState((){
      _selectedIndex = index;
    }
    );
  }

  static final List<Widget> _widgetOptions = <Widget> [
    PlantListScreen(),
    LeaderboardScreen(),
    ProfileScreen(),
  ];

  @override 
  Widget build (BuildContext context){
    return Scaffold(
  backgroundColor: Colors.grey[50],
  body: _widgetOptions.elementAt(_selectedIndex),
  bottomNavigationBar: BottomNavigationBar(
        items: const <BottomNavigationBarItem>[
          BottomNavigationBarItem(
            icon: Icon(Icons.local_florist),
            label: 'My Plants',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.emoji_events),
            label: 'Leaderboard',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.nature_people),
            label: 'Profile',
          ),
        ],
  currentIndex: _selectedIndex,
  selectedItemColor: Colors.green[600],
  unselectedItemColor: Colors.grey[600],
  backgroundColor: Colors.white,
  type: BottomNavigationBarType.fixed,
  selectedLabelStyle: TextStyle(fontWeight: FontWeight.w700),
  showUnselectedLabels: false,
  showSelectedLabels: true,
  onTap: _onItemTapped,
      ),
    );
  }
}