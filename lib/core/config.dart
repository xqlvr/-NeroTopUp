/// Konfigurasi build. Mode DEMO memakai data/mock lokal; selain itu app memanggil backend.
///   flutter run --dart-define=DEMO=true
///   flutter run --dart-define=API_BASE_URL=http://10.0.2.2:8000/api/v1
class AppConfig {
  const AppConfig({required this.demo, required this.apiBaseUrl});

  final bool demo;
  final String apiBaseUrl;

  factory AppConfig.fromEnvironment() => const AppConfig(
        demo: bool.fromEnvironment('DEMO'),
        // 10.0.2.2 = localhost komputer dari emulator Android.
        apiBaseUrl: String.fromEnvironment('API_BASE_URL', defaultValue: 'http://10.0.2.2:8000/api/v1'),
      );
}
