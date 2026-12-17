# Plant Pal

## Stack
- **Framework:** Flutter (Dart SDK `^3.8.1`)
- **HTTP Client:** `dio` (`^5.9.0`)
- **Local Storage:** `shared_preferences` (`^2.1.0`)
- **Lints:** `flutter_lints` (`^5.0.0`)
- **Backend:** REST API at `https://plant-pal-be.vercel.app` (`/auth/v1`, `/api/v1`) — Postman collection in `Plant Pal.postman_collection.json`

## Project Structure
- `lib/main.dart`: App entry point (`MyApp` -> `SplashScreen`)
- `lib/constants.dart`: `ApiConstants` (base URLs, endpoints) and `AppColors`
- `lib/api_service.dart`: `ApiService` (static `Dio` client, bearer token persistence via `SharedPreferences`, in-memory caches for plants, leaderboard, profile, and API methods)
- `lib/screens/`:
  - `splash_screen.dart`: Animated splash; checks persisted `access_token` and routes to `DashboardScreen` or `SigninScreen`
  - `signin_screen.dart`, `signup_screen.dart`, `forgot_password_screen.dart`: Auth screens (`forgot_password_screen.dart` has an unimplemented reset button)
  - `dashboard_screen.dart`: Bottom navigation host (`PlantListScreen`, `LeaderboardScreen`, `ProfileScreen`)
  - `components/`: `plant_list.dart`, `plant_dashboard.dart` (plant details, soil moisture gauge, water/soil logs, watering schedule), `leaderboard.dart`, `profile.dart`

## Tests & Commands
- **Test framework:** `flutter_test`
- **Test directory:** `test/` (currently only template `test/widget_test.dart`)
- **Run tests:** `flutter test`
- **Static analysis:** `flutter analyze`
