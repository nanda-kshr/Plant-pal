class ApiConstants {
  static const String baseUrl = 'https://plant-pal-be.vercel.app';
  static const String authBaseUrl = '$baseUrl/auth/v1';
  static const String apiBaseUrl = '$baseUrl/api/v1';

  // Auth endpoints
  static const String signup = '/signup';
  static const String signin = '/signin';

  // API endpoints
  static const String logSoil = '/log-soil';
  static const String logWater = '/log-water';
  static const String profile = '/profile';
  static const String plant = '/plant';
  static const String leaderboard = '/leaderboard';
  static const String potStatus = '/pot-status';
  static const String waterNow = '/water-now';
}

class AppColors {
  static const int primaryGreen = 0xFF4CAF50;
  static const int secondaryGreen = 0xFF81C784;
  static const int accentBlue = 0xFF2196F3;
  static const int errorRed = 0xFFF44336;
}
