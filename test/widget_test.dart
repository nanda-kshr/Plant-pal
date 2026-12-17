import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:plant_pal/api_service.dart';
import 'package:plant_pal/screens/components/leaderboard.dart';
import 'package:plant_pal/screens/components/plant_dashboard.dart';
import 'package:plant_pal/screens/components/plant_list.dart';
import 'package:plant_pal/screens/components/pot_setup_guide.dart';
import 'package:plant_pal/screens/signin_screen.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('ApiService', () {
    setUp(() {
      SharedPreferences.setMockInitialValues({});
    });

    test('saveAccessToken, loadAccessToken, and clearSession manage token state', () async {
      await ApiService.saveAccessToken('jwt-token-123');
      expect(ApiService.accessToken, 'jwt-token-123');
      expect(ApiService.dio.options.headers['Authorization'], 'Bearer jwt-token-123');

      final loaded = await ApiService.loadAccessToken();
      expect(loaded, 'jwt-token-123');

      await ApiService.clearSession();
      expect(ApiService.accessToken, isNull);
      expect(ApiService.dio.options.headers.containsKey('Authorization'), isFalse);
      expect(await ApiService.loadAccessToken(), isNull);
    });

    test('extractErrorMessage extracts backend message from DioException', () {
      final err = DioException(
        requestOptions: RequestOptions(path: '/auth/v1/signin'),
        response: Response(
          requestOptions: RequestOptions(path: '/auth/v1/signin'),
          statusCode: 400,
          data: {'message': 'Invalid credentials'},
        ),
        type: DioExceptionType.badResponse,
      );

      expect(ApiService.extractErrorMessage(err), 'Invalid credentials');
    });

    test('extractErrorMessage handles timeouts and connection errors', () {
      final timeoutErr = DioException(
        requestOptions: RequestOptions(path: '/api/v1/plant'),
        type: DioExceptionType.connectionTimeout,
      );
      final connErr = DioException(
        requestOptions: RequestOptions(path: '/api/v1/plant'),
        type: DioExceptionType.connectionError,
      );

      expect(ApiService.extractErrorMessage(timeoutErr), 'Request timed out. Please try again.');
      expect(ApiService.extractErrorMessage(connErr), 'Network error. Please check your connection.');
    });
  });

  group('Widgets', () {
    testWidgets('PlantCard maps active status, soil_moisture, and pot connection', (tester) async {
      final recent = DateTime.now().toUtc().toIso8601String();
      final stale = DateTime.now().subtract(const Duration(minutes: 5)).toUtc().toIso8601String();

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Column(
              children: [
                PlantCard(
                  plant: {'name': 'Monstera', 'nickname': 'Monty', 'status': 'active', 'lastSeenAt': recent},
                  onTap: () {},
                ),
                PlantCard(
                  plant: {'name': 'Fern', 'nickname': 'Ferny', 'status': 'active', 'soil_moisture': 80, 'lastSeenAt': stale},
                  onTap: () {},
                ),
              ],
            ),
          ),
        ),
      );

      expect(find.text('Active'), findsOneWidget);
      expect(find.text('Healthy'), findsOneWidget);
      expect(find.text('Pot Connected'), findsOneWidget);
      expect(find.text('Pot Offline'), findsOneWidget);
    });

    testWidgets('PlantDashboardScreen shows Schedule durations and Water Now offline SnackBar', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: PlantDashboardScreen(
            plant: {'name': 'Monstera', 'nickname': 'Monty', 'waterInterval': 1, 'waterDuration': 10},
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 900));

      expect(find.text('Daily · 10s'), findsOneWidget);
      expect(find.text('Water Now'), findsOneWidget);

      await tester.ensureVisible(find.text('Schedule'));
      await tester.pump();
      await tester.tap(find.text('Schedule'));
      await tester.pumpAndSettle();

      for (final label in ['1s', '2s', '5s', '10s', '15s', '30s']) {
        expect(find.text(label), findsOneWidget);
      }
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.text('Water Now'));
      await tester.pump();
      await tester.tap(find.text('Water Now'));
      await tester.pump();

      expect(find.text('Pot is offline. Connect your pot to water now.'), findsOneWidget);
    });

    testWidgets('PotSetupGuideSheet renders steps and browser button', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: PotSetupGuideSheet(),
          ),
        ),
      );

      expect(find.text('Connect Your Pot'), findsOneWidget);
      expect(find.text('Open 192.168.4.1 in Browser'), findsOneWidget);
      expect(find.textContaining('FLASH button'), findsNothing);
    });

    testWidgets('PodiumWidget renders on narrow screen without overflow', (tester) async {
      await tester.binding.setSurfaceSize(const Size(320, 640));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: PodiumWidget(
                leaderboard: [
                  {'name': 'VeryLongUserNameOne', 'count': 12},
                  {'name': 'UserTwo', 'count': 8},
                  {'name': 'UserThree', 'count': 5},
                ],
              ),
            ),
          ),
        ),
      );

      expect(tester.takeException(), isNull);
      expect(find.text('VeryLongUserNameOne'), findsOneWidget);
    });

    testWidgets('SigninScreen shows validation messages on empty submit', (tester) async {
      await tester.pumpWidget(MaterialApp(home: SigninScreen()));
      await tester.pump(const Duration(milliseconds: 1200));

      await tester.ensureVisible(find.text('Sign In').last);
      await tester.tap(find.text('Sign In').last);
      await tester.pump();

      expect(find.text('Please enter your email'), findsOneWidget);
      expect(find.text('Please enter your password'), findsOneWidget);
    });

    testWidgets('SigninScreen renders on narrow screen without overflow', (tester) async {
      await tester.binding.setSurfaceSize(const Size(320, 480));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(MaterialApp(home: SigninScreen()));
      await tester.pump(const Duration(milliseconds: 1200));

      expect(tester.takeException(), isNull);
    });
  });
}
