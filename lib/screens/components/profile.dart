import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:plant_pal/screens/signin_screen.dart';
import 'package:plant_pal/api_service.dart';

class ProfileScreen extends StatefulWidget {
  @override
  _ProfileScreenState createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen>
    with TickerProviderStateMixin {
  String name = '';
  String email = '';
  int plantCount = 0;
  bool isLoading = true;
  String error = '';
  late AnimationController _refreshController;
  late AnimationController _profileController;
  late AnimationController _cardsController;
  late Animation<double> _profileAnimation;
  late Animation<double> _cardsAnimation;

  @override
  void initState() {
    super.initState();
    _refreshController = AnimationController(
      duration: Duration(milliseconds: 1000),
      vsync: this,
    );
    _profileController = AnimationController(
      duration: Duration(milliseconds: 800),
      vsync: this,
    );
    _cardsController = AnimationController(
      duration: Duration(milliseconds: 600),
      vsync: this,
    );
    
    _profileAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _profileController, curve: Curves.elasticOut),
    );
    _cardsAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _cardsController, curve: Curves.easeOutBack),
    );
    
    fetchProfile();
  }

  @override
  void dispose() {
    _refreshController.dispose();
    _profileController.dispose();
    _cardsController.dispose();
    super.dispose();
  }

  Future<void> fetchProfile() async {
    try {
      final response = await ApiService.getProfileCached();
      final profile = response.data['profile'] ?? {};
      int count = 0;
      try {
        final plantsResponse = await ApiService.getPlantsCached();
        final plants = plantsResponse.data['plants'] as List?;
        count = plants?.length ?? 0;
      } catch (_) {}
      
      if (mounted) {
        setState(() {
          error = '';
          name = profile['name'] ?? '';
          email = profile['email'] ?? '';
          plantCount = count;
          isLoading = false;
        });
        
        // Start animations after data loads
        Future.delayed(Duration(milliseconds: 300), () {
          if (mounted) {
            _profileController.forward();
            Future.delayed(Duration(milliseconds: 400), () {
              if (mounted) _cardsController.forward();
            });
          }
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          error = ApiService.extractErrorMessage(e, fallback: 'Error fetching profile');
          isLoading = false;
        });
      }
    }
  }

  Future<void> _onRefresh() async {
    HapticFeedback.lightImpact();
    _refreshController.repeat();
    _profileController.reset();
    _cardsController.reset();
    
    setState(() {
      isLoading = true;
      error = '';
    });
    
    ApiService.clearProfileCache();
    ApiService.clearPlantsCache();
    await fetchProfile();
    
    _refreshController.stop();
    _refreshController.reset();
  }

  void _showEditProfileBottomSheet() {
    HapticFeedback.mediumImpact();
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => EditProfileBottomSheet(
        currentName: name,
        currentEmail: email,
        onProfileUpdated: (newName, newEmail) {
          setState(() {
            name = newName;
            email = newEmail;
          });
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Profile updated successfully! ✨'),
              backgroundColor: Colors.green[600],
              behavior: SnackBarBehavior.floating,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
          );
        },
      ),
    );
  }

  void _showLogoutConfirmation() {
    HapticFeedback.mediumImpact();
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Row(
          children: [
            Icon(Icons.logout, color: Colors.red[400]),
            SizedBox(width: 12),
            Text('Logout'),
          ],
        ),
        content: Text('Are you sure you want to logout?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () async {
              final navigator = Navigator.of(this.context);
              Navigator.pop(context);
              await ApiService.clearSession();
              if (!mounted) return;
              navigator.pushAndRemoveUntil(
                PageRouteBuilder(
                  pageBuilder: (context, animation, secondaryAnimation) =>
                      SigninScreen(),
                  transitionsBuilder:
                      (context, animation, secondaryAnimation, child) {
                    return AnimatedBuilder(
                      animation: animation,
                      builder: (context, child) {
                        final double v = animation.value.clamp(0.0, 1.0);
                        return Opacity(opacity: v, child: child);
                      },
                      child: child,
                    );
                  },
                ),
                (route) => false,
              );
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red[400],
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            child: Text('Logout'),
          ),
        ],
      ),
    );
  }

  Widget _buildErrorState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.error_outline,
            size: 64,
            color: Colors.red[300],
          ),
          SizedBox(height: 16),
          Text(
            'Oops! Something went wrong',
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w600,
              color: Colors.grey[800],
            ),
          ),
          SizedBox(height: 8),
          Text(
            error,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: Colors.grey[600],
              height: 1.4,
            ),
          ),
          SizedBox(height: 24),
          ElevatedButton.icon(
            onPressed: _onRefresh,
            icon: Icon(Icons.refresh),
            label: Text('Try Again'),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.green[600],
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(25),
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey[50],
      body: CustomScrollView(
        slivers: [
          SliverAppBar(
            expandedHeight: 120,
            floating: false,
            pinned: true,
            elevation: 0,
            backgroundColor: Colors.white,
            surfaceTintColor: Colors.transparent,
            iconTheme: IconThemeData(color: Colors.green[800]),
            flexibleSpace: FlexibleSpaceBar(
              title: Text(
                'Profile',
                style: TextStyle(
                  color: Colors.green[800],
                  fontWeight: FontWeight.w700,
                  fontSize: 24,
                ),
              ),
              titlePadding: EdgeInsets.only(left: 20, bottom: 16),
              background: Container(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      Colors.white,
                      Colors.green[50]!,
                    ],
                  ),
                ),
              ),
            ),
            actions: [
              Container(
                margin: EdgeInsets.only(right: 8),
                decoration: BoxDecoration(
                  color: Colors.green[50],
                  shape: BoxShape.circle,
                ),
                child: RotationTransition(
                  turns: _refreshController,
                  child: IconButton(
                    icon: Icon(Icons.refresh_rounded, color: Colors.green[700]),
                    tooltip: 'Refresh',
                    onPressed: _onRefresh,
                  ),
                ),
              ),
              Container(
                margin: EdgeInsets.only(right: 16),
                decoration: BoxDecoration(
                  color: Colors.green[50],
                  shape: BoxShape.circle,
                ),
                child: IconButton(
                  icon: Icon(Icons.edit, color: Colors.green[700]),
                  tooltip: 'Edit Profile',
                  onPressed: _showEditProfileBottomSheet,
                ),
              ),
            ],
          ),
          if (isLoading)
            SliverFillRemaining(
              hasScrollBody: false,
              child: Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Container(
                      width: 60,
                      height: 60,
                      child: CircularProgressIndicator(
                        strokeWidth: 3,
                        valueColor: AlwaysStoppedAnimation<Color>(
                          Colors.green[600]!,
                        ),
                      ),
                    ),
                    SizedBox(height: 24),
                    Text(
                      'Loading profile...',
                      style: TextStyle(
                        fontSize: 16,
                        color: Colors.grey[600],
                      ),
                    ),
                  ],
                ),
              ),
            )
          else if (error.isNotEmpty)
            SliverFillRemaining(
              hasScrollBody: false,
              child: Padding(
                padding: EdgeInsets.all(24),
                child: _buildErrorState(),
              ),
            )
          else
            SliverToBoxAdapter(
              child: Column(
                        children: [
                          // Profile Header
                          AnimatedBuilder(
                            animation: _profileAnimation,
                            builder: (context, child) {
                              // Clamp opacity to [0,1] because curves like elasticOut
                              // can overshoot, which would trigger an assertion in
                              // the Opacity widget.
                              final double p = _profileAnimation.value.clamp(0.0, 1.0);
                              return Transform.scale(
                                    scale: _profileAnimation.value,
                                    child: Opacity(
                                      opacity: p,
                                  child: ProfileHeader(
                                    name: name,
                                    email: email,
                                    onEditPressed: _showEditProfileBottomSheet,
                                  ),
                                ),
                              );
                            },
                          ),
                          SizedBox(height: 24),
                          
                          // Stats and Actions
                          AnimatedBuilder(
                            animation: _cardsAnimation,
                            builder: (context, child) {
                              // Clamp animated value to [0,1] to avoid opacity
                              // assertion and translation overshoot from curve.
                              final double t = _cardsAnimation.value.clamp(0.0, 1.0);
                              return Transform.translate(
                                offset: Offset(0, 30 * (1 - t)),
                                child: Opacity(
                                  opacity: t,
                                  child: Padding(
                                    padding: EdgeInsets.symmetric(horizontal: 20),
                                    child: Column(
                                      children: [
                                        // Stats Card
                                        StatsCard(plantCount: plantCount),
                                        SizedBox(height: 16),
                                        
                                        // Action Cards
                                        ActionCard(
                                          icon: Icons.settings,
                                          title: 'Settings',
                                          subtitle: 'App preferences & notifications',
                                          color: Colors.blue,
                                          onTap: () {
                                            HapticFeedback.lightImpact();
                                            ScaffoldMessenger.of(context).showSnackBar(
                                              SnackBar(
                                                content: Text('Notification preferences coming soon'),
                                                behavior: SnackBarBehavior.floating,
                                              ),
                                            );
                                          },
                                        ),
                                        SizedBox(height: 12),
                                        
                                        ActionCard(
                                          icon: Icons.help_outline,
                                          title: 'Help & Support',
                                          subtitle: 'FAQ, contact us, and more',
                                          color: Colors.orange,
                                          onTap: () {
                                            HapticFeedback.lightImpact();
                                            showDialog<void>(
                                              context: context,
                                              builder: (ctx) => AlertDialog(
                                                title: Text('Help & Support'),
                                                content: Text(
                                                  'Track your plants, monitor soil moisture, and manage watering schedules from the My Plants tab.',
                                                ),
                                                actions: [
                                                  TextButton(
                                                    onPressed: () => Navigator.pop(ctx),
                                                    child: Text('OK'),
                                                  ),
                                                ],
                                              ),
                                            );
                                          },
                                        ),
                                        SizedBox(height: 12),
                                        
                                        ActionCard(
                                          icon: Icons.info_outline,
                                          title: 'About',
                                          subtitle: 'App version and credits',
                                          color: Colors.purple,
                                          onTap: () {
                                            HapticFeedback.lightImpact();
                                            showAboutDialog(
                                              context: context,
                                              applicationName: 'PlantPal',
                                              applicationVersion: '1.0.0',
                                              applicationIcon: Icon(Icons.eco_rounded, color: Colors.green[600], size: 36),
                                              children: [
                                                Text('Your smart plant care companion.'),
                                              ],
                                            );
                                          },
                                        ),
                                        SizedBox(height: 12),
                                        
                                        ActionCard(
                                          icon: Icons.logout,
                                          title: 'Logout',
                                          subtitle: 'Sign out of your account',
                                          color: Colors.red,
                                          onTap: _showLogoutConfirmation,
                                          isDestructive: true,
                                        ),
                                        SizedBox(height: 24),
                                      ],
                                    ),
                                  ),
                                ),
                              );
                            },
                          ),
                        ],
                      ),
          ),
        ],
      ),
    );
  }
}

class ProfileHeader extends StatelessWidget {
  final String name;
  final String email;
  final VoidCallback onEditPressed;

  const ProfileHeader({
    Key? key,
    required this.name,
    required this.email,
    required this.onEditPressed,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: EdgeInsets.symmetric(horizontal: 20),
      padding: EdgeInsets.all(24),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Colors.green[400]!,
            Colors.green[600]!,
          ],
        ),
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: Colors.green[200]!.withOpacity(0.5),
            blurRadius: 20,
            offset: Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        children: [
          Stack(
            alignment: Alignment.center,
            children: [
              Container(
                width: 100,
                height: 100,
                decoration: BoxDecoration(
                  color: Colors.white,
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.1),
                      blurRadius: 10,
                      offset: Offset(0, 4),
                    ),
                  ],
                ),
                child: Icon(
                  Icons.person,
                  size: 50,
                  color: Colors.green[600],
                ),
              ),
              Positioned(
                bottom: 0,
                right: 0,
                child: Container(
                  decoration: BoxDecoration(
                    color: Colors.green[800],
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.white, width: 2),
                  ),
                  child: IconButton(
                    onPressed: onEditPressed,
                    icon: Icon(Icons.edit, color: Colors.white, size: 18),
                    padding: EdgeInsets.all(8),
                    constraints: BoxConstraints(),
                  ),
                ),
              ),
            ],
          ),
          SizedBox(height: 16),
          Text(
            name.isEmpty ? 'Your Name' : name,
            style: TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.w700,
              color: Colors.white,
            ),
            textAlign: TextAlign.center,
          ),
          SizedBox(height: 4),
          Text(
            email.isEmpty ? 'your.email@example.com' : email,
            style: TextStyle(
              fontSize: 16,
              color: Colors.white.withOpacity(0.9),
            ),
            textAlign: TextAlign.center,
          ),
          SizedBox(height: 16),
          Container(
            padding: EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.2),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Text(
              '🌱 Plant Parent',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: Colors.white,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class StatsCard extends StatelessWidget {
  final int plantCount;

  const StatsCard({Key? key, required this.plantCount}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 15,
            offset: Offset(0, 5),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Your Garden Stats',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w700,
              color: Colors.grey[800],
            ),
          ),
          SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: _StatItem(
                  icon: Icons.eco,
                  label: 'Plants',
                  value: plantCount.toString(),
                  color: Colors.green,
                ),
              ),
              Expanded(
                child: _StatItem(
                  icon: Icons.emoji_events,
                  label: 'Level',
                  value: _getLevel(plantCount),
                  color: Colors.amber,
                ),
              ),
              Expanded(
                child: _StatItem(
                  icon: Icons.favorite,
                  label: 'Care Score',
                  value: _getCareScore(plantCount),
                  color: Colors.pink,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  String _getLevel(int plantCount) {
    if (plantCount >= 20) return 'Expert';
    if (plantCount >= 10) return 'Pro';
    if (plantCount >= 5) return 'Intermediate';
    if (plantCount >= 1) return 'Beginner';
    return 'Newbie';
  }

  String _getCareScore(int plantCount) {
    return '${(plantCount * 8.5).clamp(0, 100).toInt()}';
  }
}

class _StatItem extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final Color color;

  const _StatItem({
    Key? key,
    required this.icon,
    required this.label,
    required this.value,
    required this.color,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Container(
          width: 50,
          height: 50,
          decoration: BoxDecoration(
            color: color.withOpacity(0.1),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(icon, color: color, size: 24),
        ),
        SizedBox(height: 8),
        Text(
          value,
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w700,
            color: Colors.grey[800],
          ),
        ),
        SizedBox(height: 2),
        Text(
          label,
          style: TextStyle(
            fontSize: 12,
            color: Colors.grey[600],
          ),
        ),
      ],
    );
  }
}

class ActionCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final Color color;
  final VoidCallback onTap;
  final bool isDestructive;

  const ActionCard({
    Key? key,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.color,
    required this.onTap,
    this.isDestructive = false,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 15,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(16),
          child: Padding(
            padding: EdgeInsets.all(16),
            child: Row(
              children: [
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    color: isDestructive ? color.withOpacity(0.1) : color.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    icon,
                    color: isDestructive ? color : color,
                    size: 24,
                  ),
                ),
                SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                          color: isDestructive ? color : Colors.grey[800],
                        ),
                      ),
                      SizedBox(height: 2),
                      Text(
                        subtitle,
                        style: TextStyle(
                          fontSize: 13,
                          color: Colors.grey[600],
                        ),
                      ),
                    ],
                  ),
                ),
                Icon(
                  Icons.arrow_forward_ios,
                  color: isDestructive ? color.withOpacity(0.7) : Colors.grey[400],
                  size: 16,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class EditProfileBottomSheet extends StatefulWidget {
  final String currentName;
  final String currentEmail;
  final Function(String, String) onProfileUpdated;

  const EditProfileBottomSheet({
    Key? key,
    required this.currentName,
    required this.currentEmail,
    required this.onProfileUpdated,
  }) : super(key: key);

  @override
  _EditProfileBottomSheetState createState() => _EditProfileBottomSheetState();
}

class _EditProfileBottomSheetState extends State<EditProfileBottomSheet>
    with SingleTickerProviderStateMixin {
  late TextEditingController nameController;
  late TextEditingController emailController;
  String updateMessage = '';
  bool isLoading = false;
  late AnimationController _animationController;

  @override
  void initState() {
    super.initState();
    nameController = TextEditingController(text: widget.currentName);
    emailController = TextEditingController(text: widget.currentEmail);
    _animationController = AnimationController(
      duration: Duration(milliseconds: 300),
      vsync: this,
    );
    _animationController.forward();
  }

  @override
  void dispose() {
    _animationController.dispose();
    nameController.dispose();
    emailController.dispose();
    super.dispose();
  }

  Future<void> _updateProfile() async {
    final newName = nameController.text.trim();
    final newEmail = emailController.text.trim();
    
    if (newName.isEmpty || newEmail.isEmpty) {
      setState(() {
        updateMessage = 'Please enter both name and email';
      });
      return;
    }
    if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(newEmail)) {
      setState(() {
        updateMessage = 'Please enter a valid email';
      });
      return;
    }

    setState(() {
      isLoading = true;
      updateMessage = '';
    });

    final data = {
      'name': newName,
      'email': newEmail,
    };

    try {
      final response = await ApiService.updateProfile(data);
      if (!mounted) return;
      if (response.statusCode == 200) {
        HapticFeedback.mediumImpact();
        widget.onProfileUpdated(newName, newEmail);
        Navigator.pop(context);
      } else {
        setState(() {
          updateMessage = response.data['message'] ?? 'Update failed';
          isLoading = false;
        });
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        updateMessage = ApiService.extractErrorMessage(e, fallback: 'Update failed');
        isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _animationController,
      builder: (context, child) {
        return Transform.translate(
          offset: Offset(0, 400 * (1 - _animationController.value)),
          child: Container(
            padding: EdgeInsets.only(
              bottom: MediaQuery.of(context).viewInsets.bottom,
            ),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.vertical(top: Radius.circular(25)),
            ),
            child: SingleChildScrollView(
              padding: EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      margin: EdgeInsets.only(bottom: 24),
                      decoration: BoxDecoration(
                        color: Colors.grey[300],
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  Text(
                    'Edit Profile',
                    style: TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.w700,
                      color: Colors.grey[800],
                    ),
                    textAlign: TextAlign.center,
                  ),
                  SizedBox(height: 8),
                  Text(
                    'Update your profile information',
                    style: TextStyle(
                      fontSize: 16,
                      color: Colors.grey[600],
                    ),
                    textAlign: TextAlign.center,
                  ),
                  SizedBox(height: 32),
                  TextField(
                    controller: nameController,
                    decoration: InputDecoration(
                      labelText: 'Full Name',
                      hintText: 'Enter your full name',
                      prefixIcon: Icon(Icons.person, color: Colors.green[600]),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(15),
                        borderSide: BorderSide(color: Colors.grey[300]!),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(15),
                        borderSide: BorderSide(color: Colors.green[600]!, width: 2),
                      ),
                      filled: true,
                      fillColor: Colors.grey[50],
                    ),
                  ),
                  SizedBox(height: 16),
                  TextField(
                    controller: emailController,
                    keyboardType: TextInputType.emailAddress,
                    decoration: InputDecoration(
                      labelText: 'Email Address',
                      hintText: 'Enter your email address',
                      prefixIcon: Icon(Icons.email, color: Colors.green[600]),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(15),
                        borderSide: BorderSide(color: Colors.grey[300]!),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(15),
                        borderSide: BorderSide(color: Colors.green[600]!, width: 2),
                      ),
                      filled: true,
                      fillColor: Colors.grey[50],
                    ),
                  ),
                  if (updateMessage.isNotEmpty) ...[
                    SizedBox(height: 16),
                    Container(
                      padding: EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Colors.red[50],
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: Colors.red[200]!,
                        ),
                      ),
                      child: Text(
                        updateMessage,
                        style: TextStyle(
                          color: Colors.red[700],
                          fontWeight: FontWeight.w500,
                        ),
                        textAlign: TextAlign.center,
                      ),
                    ),
                  ],
                  SizedBox(height: 24),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () => Navigator.pop(context),
                          style: OutlinedButton.styleFrom(
                            side: BorderSide(color: Colors.grey[300]!),
                            padding: EdgeInsets.symmetric(vertical: 16),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(15),
                            ),
                          ),
                          child: Text(
                            'Cancel',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                              color: Colors.grey[600],
                            ),
                          ),
                        ),
                      ),
                      SizedBox(width: 16),
                      Expanded(
                        child: ElevatedButton(
                          onPressed: isLoading ? null : _updateProfile,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.green[600],
                            foregroundColor: Colors.white,
                            padding: EdgeInsets.symmetric(vertical: 16),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(15),
                            ),
                            elevation: 2,
                          ),
                          child: isLoading
                              ? SizedBox(
                                  width: 20,
                                  height: 20,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                                  ),
                                )
                              : Text(
                                  'Update Profile',
                                  style: TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                        ),
                      ),
                    ],
                  ),
                  SizedBox(height: 16),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}