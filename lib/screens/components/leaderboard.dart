import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:plant_pal/api_service.dart';

class LeaderboardScreen extends StatefulWidget {
  @override
  _LeaderboardScreenState createState() => _LeaderboardScreenState();
}

class _LeaderboardScreenState extends State<LeaderboardScreen>
    with TickerProviderStateMixin {
  List<Map<String, dynamic>> leaderboard = [];
  bool isLoading = true;
  String error = '';
  late AnimationController _refreshController;
  late AnimationController _podiumController;
  late AnimationController _listController;
  late Animation<double> _podiumAnimation;
  late Animation<double> _listAnimation;

  @override
  void initState() {
    super.initState();
    _refreshController = AnimationController(
      duration: Duration(milliseconds: 1000),
      vsync: this,
    );
    _podiumController = AnimationController(
      duration: Duration(milliseconds: 800),
      vsync: this,
    );
    _listController = AnimationController(
      duration: Duration(milliseconds: 600),
      vsync: this,
    );
    
    _podiumAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _podiumController, curve: Curves.elasticOut),
    );
    _listAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _listController, curve: Curves.easeOutBack),
    );
    
    fetchLeaderboard();
  }

  @override
  void dispose() {
    _refreshController.dispose();
    _podiumController.dispose();
    _listController.dispose();
    super.dispose();
  }

  Future<void> fetchLeaderboard() async {
    try {
      final response = await ApiService.getLeaderboardCached();
      List? data = response.data['topUsers'] as List?;
      if (data != null && data.isNotEmpty) {
        final safeList = data.map((e) => e is Map<String, dynamic> ? e : Map<String, dynamic>.from(e as Map)).toList();
        if (mounted) {
          setState(() {
            error = '';
            leaderboard = safeList;
            isLoading = false;
          });
          // Start animations after data loads
          Future.delayed(Duration(milliseconds: 300), () {
            if (mounted) {
              _podiumController.forward();
              Future.delayed(Duration(milliseconds: 400), () {
                if (mounted) _listController.forward();
              });
            }
          });
        }
      } else {
        if (mounted) {
          setState(() {
            error = '';
            leaderboard = [];
            isLoading = false;
          });
        }
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          error = ApiService.extractErrorMessage(e, fallback: 'Error fetching leaderboard');
          isLoading = false;
        });
      }
    }
  }

  Future<void> _onRefresh() async {
    HapticFeedback.lightImpact();
    _refreshController.repeat();
    _podiumController.reset();
    _listController.reset();
    
    setState(() {
      isLoading = true;
      error = '';
    });
    
    ApiService.clearLeaderboardCache();
    await fetchLeaderboard();
    
    _refreshController.stop();
    _refreshController.reset();
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: 120,
            height: 120,
            decoration: BoxDecoration(
              color: Colors.green[50],
              shape: BoxShape.circle,
            ),
            child: Icon(
              Icons.leaderboard,
              size: 60,
              color: Colors.green[300],
            ),
          ),
          SizedBox(height: 24),
          Text(
            'No Rankings Yet',
            style: TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.w600,
              color: Colors.grey[800],
            ),
          ),
          SizedBox(height: 8),
          Text(
            'Start growing your plants to\nsee the community rankings!',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 16,
              color: Colors.grey[600],
              height: 1.5,
            ),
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
              title: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.emoji_events,
                    color: Colors.amber[600],
                    size: 24,
                  ),
                  SizedBox(width: 8),
                  Text(
                    'Leaderboard',
                    style: TextStyle(
                      color: Colors.green[800],
                      fontWeight: FontWeight.w700,
                      fontSize: 24,
                    ),
                  ),
                ],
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
                margin: EdgeInsets.only(right: 16),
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
                      'Loading rankings...',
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
          else if (leaderboard.isEmpty)
            SliverFillRemaining(
              hasScrollBody: false,
              child: Padding(
                padding: EdgeInsets.all(24),
                child: _buildEmptyState(),
              ),
            ),
          if (!isLoading && error.isEmpty && leaderboard.isNotEmpty)
            SliverToBoxAdapter(
              child: Padding(
                padding: EdgeInsets.all(20),
                child: Column(
                  children: [
                    // Podium Section
                    AnimatedBuilder(
                      animation: _podiumAnimation,
                      builder: (context, child) {
                        // Clamp opacity to [0,1] — curves like elasticOut may overshoot >1.0
                        final double p = _podiumAnimation.value.clamp(0.0, 1.0);
                        return Transform.scale(
                          scale: _podiumAnimation.value,
                          child: Opacity(
                            opacity: p,
                            child: PodiumWidget(leaderboard: leaderboard),
                          ),
                        );
                      },
                    ),
                    SizedBox(height: 24),
                    
                    // Rest of the leaderboard
                    if (leaderboard.length > 3)
                      AnimatedBuilder(
                        animation: _listAnimation,
                        builder: (context, child) {
                          // Clamp animated value to [0,1] to avoid opacity assertion and
                          // unexpected translation overshoot from easeOutBack.
                          final double t = _listAnimation.value.clamp(0.0, 1.0);
                          return Transform.translate(
                            offset: Offset(0, 30 * (1 - t)),
                            child: Opacity(
                              opacity: t,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Padding(
                                    padding: EdgeInsets.only(left: 4, bottom: 16),
                                    child: Text(
                                      'Community Rankings',
                                      style: TextStyle(
                                        fontSize: 20,
                                        fontWeight: FontWeight.w700,
                                        color: Colors.grey[800],
                                      ),
                                    ),
                                  ),
                                  ListView.separated(
                                    shrinkWrap: true,
                                    physics: NeverScrollableScrollPhysics(),
                                    itemCount: leaderboard.length - 3,
                                    separatorBuilder: (_, __) => SizedBox(height: 12),
                                    itemBuilder: (context, i) {
                                      final entry = leaderboard[i + 3];
                                      final rank = i + 4;
                                      return TweenAnimationBuilder<double>(
                                        duration: Duration(milliseconds: 300 + (i * 100)),
                                        tween: Tween(begin: 0.0, end: 1.0),
                                        curve: Curves.easeOutBack,
                                        builder: (context, value, child) {
                                          // Clamp value to valid opacity range and to
                                          // avoid translation overshoot from curve.
                                          final double t = value.clamp(0.0, 1.0);
                                          return Transform.translate(
                                            offset: Offset(50 * (1 - t), 0),
                                            child: Opacity(
                                              opacity: t,
                                              child: child,
                                            ),
                                          );
                                        },
                                        child: LeaderboardCard(
                                          rank: rank,
                                          name: entry['name'] ?? 'Unknown',
                                          count: entry['count'] ?? 0,
                                        ),
                                      );
                                    },
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class PodiumWidget extends StatelessWidget {
  final List<Map<String, dynamic>> leaderboard;

  const PodiumWidget({Key? key, required this.leaderboard}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.all(24),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Colors.white,
            Colors.green[25] ?? Colors.green[50]!,
          ],
        ),
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.08),
            blurRadius: 20,
            offset: Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        children: [
          Text(
            '🏆 Top Plant Parents',
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w700,
              color: Colors.grey[800],
            ),
          ),
          SizedBox(height: 24),
          LayoutBuilder(
            builder: (context, constraints) {
              return Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  // Second place
                  if (leaderboard.length > 1)
                    Expanded(
                      child: PodiumItem(
                        rank: 2,
                        name: leaderboard[1]['name'] ?? '—',
                        count: leaderboard[1]['count'] ?? 0,
                        height: 80,
                        color: Colors.grey[300]!,
                        iconColor: Colors.grey[600]!,
                        textColor: Colors.grey[800]!,
                      ),
                    )
                  else
                    Expanded(child: SizedBox()),
                  
                  // First place
                  Expanded(
                    child: PodiumItem(
                      rank: 1,
                      name: leaderboard[0]['name'] ?? '—',
                      count: leaderboard[0]['count'] ?? 0,
                      height: 120,
                      color: Colors.amber[400]!,
                      iconColor: Colors.amber[700]!,
                      textColor: Colors.grey[800]!,
                      isWinner: true,
                    ),
                  ),
                  
                  // Third place
                  if (leaderboard.length > 2)
                    Expanded(
                      child: PodiumItem(
                        rank: 3,
                        name: leaderboard[2]['name'] ?? '—',
                        count: leaderboard[2]['count'] ?? 0,
                        height: 60,
                        color: Colors.brown[300]!,
                        iconColor: Colors.brown[600]!,
                        textColor: Colors.grey[800]!,
                      ),
                    )
                  else
                    Expanded(child: SizedBox()),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}

class PodiumItem extends StatelessWidget {
  final int rank;
  final String name;
  final int count;
  final double height;
  final Color color;
  final Color iconColor;
  final Color textColor;
  final bool isWinner;

  const PodiumItem({
    Key? key,
    required this.rank,
    required this.name,
    required this.count,
    required this.height,
    required this.color,
    required this.iconColor,
    required this.textColor,
    this.isWinner = false,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        // Avatar with rank
        Stack(
          alignment: Alignment.center,
          children: [
            Container(
              width: isWinner ? 80 : 60,
              height: isWinner ? 80 : 60,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: isWinner
                      ? [Colors.green[400]!, Colors.green[600]!]
                      : [Colors.grey[300]!, Colors.grey[400]!],
                ),
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: (isWinner ? Colors.green[200]! : Colors.grey[300]!)
                        .withOpacity(0.5),
                    blurRadius: 12,
                    offset: Offset(0, 6),
                  ),
                ],
              ),
              child: Icon(
                Icons.person,
                size: isWinner ? 36 : 28,
                color: Colors.white,
              ),
            ),
            if (isWinner)
              Positioned(
                top: -8,
                right: -8,
                child: Container(
                  padding: EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    color: Colors.amber[400],
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                        color: Colors.amber[200]!.withOpacity(0.5),
                        blurRadius: 8,
                        offset: Offset(0, 2),
                      ),
                    ],
                  ),
                  child: Icon(
                    Icons.emoji_events,
                    size: 20,
                    color: Colors.amber[800],
                  ),
                ),
              ),
          ],
        ),
        SizedBox(height: 12),
        
        // Name and count
        Padding(
          padding: EdgeInsets.symmetric(horizontal: 4),
          child: Column(
            children: [
              Text(
                name,
                style: TextStyle(
                  fontSize: isWinner ? 16 : 14,
                  fontWeight: FontWeight.w700,
                  color: textColor,
                ),
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              SizedBox(height: 4),
              Container(
                padding: EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: Colors.green[50],
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: Colors.green[200]!),
                ),
                child: Text(
                  '$count plants',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: Colors.green[700],
                  ),
                ),
              ),
            ],
          ),
        ),
        SizedBox(height: 16),
        
        // Podium base
        Container(
          height: height,
          margin: EdgeInsets.symmetric(horizontal: 6),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                color,
                color.withOpacity(0.8),
              ],
            ),
            borderRadius: BorderRadius.vertical(top: Radius.circular(8)),
            boxShadow: [
              BoxShadow(
                color: color.withOpacity(0.3),
                blurRadius: 8,
                offset: Offset(0, 4),
              ),
            ],
          ),
          child: Center(
            child: Text(
              '$rank',
              style: TextStyle(
                fontSize: isWinner ? 32 : 24,
                fontWeight: FontWeight.w900,
                color: Colors.white,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class LeaderboardCard extends StatelessWidget {
  final int rank;
  final String name;
  final int count;

  const LeaderboardCard({
    Key? key,
    required this.rank,
    required this.name,
    required this.count,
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
      child: ListTile(
        contentPadding: EdgeInsets.symmetric(horizontal: 20, vertical: 12),
        leading: Container(
          width: 48,
          height: 48,
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                Colors.green[100]!,
                Colors.green[200]!,
              ],
            ),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Center(
            child: Text(
              '$rank',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                color: Colors.green[800],
              ),
            ),
          ),
        ),
        title: Text(
          name,
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w600,
            color: Colors.grey[800],
          ),
        ),
        subtitle: Text(
          'Plant enthusiast',
          style: TextStyle(
            fontSize: 13,
            color: Colors.grey[600],
          ),
        ),
        trailing: Container(
          padding: EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                Colors.green[50]!,
                Colors.green[100]!,
              ],
            ),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: Colors.green[200]!),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.eco,
                size: 16,
                color: Colors.green[700],
              ),
              SizedBox(width: 4),
              Text(
                '$count',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: Colors.green[800],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}