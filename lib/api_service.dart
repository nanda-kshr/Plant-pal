
import 'package:dio/dio.dart';
import 'constants.dart';
import 'package:shared_preferences/shared_preferences.dart';

class ApiService {
  static final Dio _dio = Dio(
    BaseOptions(
      connectTimeout: Duration(seconds: 10),
      receiveTimeout: Duration(seconds: 10),
      headers: {
        'Content-Type': 'application/json',
      },
    ),
  )..interceptors.add(
      InterceptorsWrapper(
        onError: (error, handler) async {
          if (error.response?.statusCode == 401) {
            try {
              await clearSession();
            } catch (_) {}
          }
          handler.next(error);
        },
      ),
    );

  static String? _accessToken;

  /// Read-only access to the in-memory access token (if needed)
  static String? get accessToken => _accessToken;

  // Simple in-memory caches for list endpoints. Cached data lives for the app lifetime.
  static List<Map<String, dynamic>>? _cachedPlants;
  static List<Map<String, dynamic>>? _cachedLeaderboard;
  static Map<String, dynamic>? _cachedProfile;

  static void setAccessToken(String token) {
    _accessToken = token;
    _dio.options.headers['Authorization'] = 'Bearer $token';
  }

  /// Persist access token to device storage
  static Future<void> saveAccessToken(String token) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('access_token', token);
    setAccessToken(token);
  }

  /// Load access token from device storage, returns null if not present
  static Future<String?> loadAccessToken() async {
    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString('access_token');
    if (token != null && token.isNotEmpty) {
      setAccessToken(token);
      return token;
    }
    return null;
  }

  /// Clear persisted token, auth header, and all in-memory caches
  static Future<void> clearSession() async {
    _accessToken = null;
    _dio.options.headers.remove('Authorization');
    clearPlantsCache();
    clearLeaderboardCache();
    clearProfileCache();
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('access_token');
  }

  /// Extract a user-friendly error message from a DioException or generic error
  static String extractErrorMessage(Object error, {String fallback = 'Something went wrong'}) {
    if (error is DioException) {
      final data = error.response?.data;
      if (data is Map && data['message'] != null) {
        return data['message'].toString();
      }
      if (error.type == DioExceptionType.connectionTimeout ||
          error.type == DioExceptionType.receiveTimeout ||
          error.type == DioExceptionType.sendTimeout) {
        return 'Request timed out. Please try again.';
      }
      if (error.type == DioExceptionType.connectionError) {
        return 'Network error. Please check your connection.';
      }
      return error.message ?? fallback;
    }
    return fallback;
  }

  static Dio get dio => _dio;

  // Auth API methods
  static Future<Response> signup(Map<String, dynamic> data) async {
    return await _dio.post('${ApiConstants.authBaseUrl}${ApiConstants.signup}', data: data);
  }

  static Future<Response> signin(Map<String, dynamic> data) async {
    return await _dio.post('${ApiConstants.authBaseUrl}${ApiConstants.signin}', data: data);
  }

  // Main API methods (all require Authorization header)
  static Future<Response> logSoil(Map<String, dynamic> data) async {
    return await _dio.post('${ApiConstants.apiBaseUrl}${ApiConstants.logSoil}', data: data);
  }

  static Future<Response> getSoilLogs(String plantId, {int skip = 0, int limit = 10}) async {
    return await _dio.get(
      '${ApiConstants.apiBaseUrl}${ApiConstants.logSoil}',
      queryParameters: {'skip': skip, 'limit': limit, 'plant_id': plantId},
    );
  }

  static Future<Response> logWater(Map<String, dynamic> data) async {
    return await _dio.post('${ApiConstants.apiBaseUrl}${ApiConstants.logWater}', data: data);
  }

  static Future<Response> getWaterLogs(String plantId, {int skip = 0, int limit = 10}) async {
    return await _dio.get(
      '${ApiConstants.apiBaseUrl}${ApiConstants.logWater}',
      queryParameters: {'skip': skip, 'limit': limit, 'plant_id': plantId},
    );
  }

  static Future<Response> getProfile() async {
    return await _dio.get('${ApiConstants.apiBaseUrl}${ApiConstants.profile}');
  }

  static Future<Response> updateProfile(Map<String, dynamic> data) async {
    final resp = await _dio.put('${ApiConstants.apiBaseUrl}${ApiConstants.profile}', data: data);
    if (resp.statusCode == 200) {
      clearProfileCache();
    }
    return resp;
  }

  static Future<Response> getPlants() async {
    return await _dio.get('${ApiConstants.apiBaseUrl}${ApiConstants.plant}');
  }

  /// Get plants but use in-memory cache unless [forceRefresh] is true.
  static Future<Response> getPlantsCached({bool forceRefresh = false}) async {
    if (!forceRefresh && _cachedPlants != null) {
      return Response(
        data: {'plants': _cachedPlants},
        statusCode: 200,
        requestOptions: RequestOptions(path: '${ApiConstants.apiBaseUrl}${ApiConstants.plant}'),
      );
    }
    final resp = await getPlants();
    final data = resp.data['plants'] as List?;
    if (data != null) {
      _cachedPlants = data.map((e) => e is Map<String, dynamic> ? e : Map<String, dynamic>.from(e as Map)).toList();
    }
    return resp;
  }

  static Future<Response> addPlant(Map<String, dynamic> data) async {
    final resp = await _dio.post('${ApiConstants.apiBaseUrl}${ApiConstants.plant}', data: data);
    if (resp.statusCode == 200) {
      clearPlantsCache();
      clearLeaderboardCache();
    }
    return resp;
  }

  static Future<Response> updatePlant(Map<String, dynamic> data) async {
    // plant_id must be in the body
    final resp = await _dio.put('${ApiConstants.apiBaseUrl}${ApiConstants.plant}', data: data);
    if (resp.statusCode == 200) {
      clearPlantsCache();
    }
    return resp;
  }

  static Future<Response> deletePlant(Map<String, dynamic> data) async {
    // plant_id must be in the body
    final resp = await _dio.delete('${ApiConstants.apiBaseUrl}${ApiConstants.plant}', data: data);
    if (resp.statusCode == 200) {
      clearPlantsCache();
      clearLeaderboardCache();
    }
    return resp;
  }

  static Future<Response> getLeaderboard() async {
    return await _dio.get('${ApiConstants.apiBaseUrl}${ApiConstants.leaderboard}');
  }

  static Future<Response> getPotStatus(String plantId) async {
    return await _dio.get(
      '${ApiConstants.apiBaseUrl}${ApiConstants.potStatus}',
      queryParameters: {'plant_id': plantId},
    );
  }

  static Future<Response> waterNow(Map<String, dynamic> data) async {
    return await _dio.post(
      '${ApiConstants.apiBaseUrl}${ApiConstants.waterNow}',
      data: data,
    );
  }

  static Future<Response> getWaterNowStatus(String plantId) async {
    return await _dio.get(
      '${ApiConstants.apiBaseUrl}${ApiConstants.waterNow}',
      queryParameters: {'plant_id': plantId},
    );
  }
  /// Get profile but use in-memory cache unless [forceRefresh] is true.
  static Future<Response> getProfileCached({bool forceRefresh = false}) async {
    if (!forceRefresh && _cachedProfile != null) {
      return Response(
        data: {'profile': _cachedProfile},
        statusCode: 200,
        requestOptions: RequestOptions(path: '${ApiConstants.apiBaseUrl}${ApiConstants.profile}'),
      );
    }
    final resp = await getProfile();
    final data = resp.data['profile'] as Map?;
    if (data != null) {
      _cachedProfile = data.map((k, v) => MapEntry(k.toString(), v));
    }
    return resp;
  }

  /// Get leaderboard but use in-memory cache unless [forceRefresh] is true.
  static Future<Response> getLeaderboardCached({bool forceRefresh = false}) async {
    if (!forceRefresh && _cachedLeaderboard != null) {
      return Response(
        data: {'topUsers': _cachedLeaderboard},
        statusCode: 200,
        requestOptions: RequestOptions(path: '${ApiConstants.apiBaseUrl}${ApiConstants.leaderboard}'),
      );
    }
    final resp = await getLeaderboard();
    final data = resp.data['topUsers'] as List?;
    if (data != null) {
      _cachedLeaderboard = data.map((e) => e is Map<String, dynamic> ? e : Map<String, dynamic>.from(e as Map)).toList();
    }
    return resp;
  }

  /// Optional helpers to clear caches if needed.
  static void clearPlantsCache() => _cachedPlants = null;
  static void clearLeaderboardCache() => _cachedLeaderboard = null;
  static void clearProfileCache() => _cachedProfile = null;
}
