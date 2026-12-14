import 'dart:convert';
import 'package:http/http.dart' as http;
import '../models/models.dart';

class CitySearchResult {
  final String name;
  final String admin1;
  final String country;
  final double latitude;
  final double longitude;

  const CitySearchResult({
    required this.name,
    required this.admin1,
    required this.country,
    required this.latitude,
    required this.longitude,
  });

  String get displayLabel {
    final parts = [name, if (admin1.isNotEmpty) admin1, country];
    return parts.join(', ');
  }
}

class WeatherService {
  static Future<List<CitySearchResult>> searchCities(String query) async {
    final trimmed = query.trim();
    if (trimmed.length < 2) return [];
    final uri = Uri.https(
      'geocoding-api.open-meteo.com',
      '/v1/search',
      {'name': trimmed, 'count': '6', 'language': 'en', 'format': 'json'},
    );
    try {
      final resp = await http.get(uri).timeout(const Duration(seconds: 8));
      if (resp.statusCode != 200) return [];
      final data = jsonDecode(resp.body) as Map<String, dynamic>;
      final results = data['results'] as List<dynamic>? ?? [];
      return results.map((item) {
        final m = item as Map<String, dynamic>;
        return CitySearchResult(
          name: m['name'] as String? ?? '',
          admin1: m['admin1'] as String? ?? '',
          country: m['country'] as String? ?? '',
          latitude: (m['latitude'] as num).toDouble(),
          longitude: (m['longitude'] as num).toDouble(),
        );
      }).toList();
    } catch (_) {
      return [];
    }
  }

  static Future<WeatherData> fetchWeather({
    required String city,
    required double latitude,
    required double longitude,
  }) async {
    final uri = Uri.https(
      'api.open-meteo.com',
      '/v1/forecast',
      {
        'latitude': latitude.toStringAsFixed(4),
        'longitude': longitude.toStringAsFixed(4),
        'current':
            'temperature_2m,relative_humidity_2m,apparent_temperature,weather_code,wind_speed_10m',
        'hourly': 'temperature_2m,precipitation_probability,weather_code',
        'daily':
            'temperature_2m_max,temperature_2m_min,precipitation_probability_max,uv_index_max',
        'timezone': 'auto',
        'forecast_days': '1',
      },
    );

    try {
      final resp = await http.get(uri).timeout(const Duration(seconds: 10));
      if (resp.statusCode != 200) {
        return fallbackWeather(city: city, latitude: latitude, longitude: longitude);
      }
      final json = jsonDecode(resp.body) as Map<String, dynamic>;
      final current = json['current'] as Map<String, dynamic>;
      final daily = json['daily'] as Map<String, dynamic>;
      final hourlyJson = json['hourly'] as Map<String, dynamic>;

      final code = (current['weather_code'] as num?)?.toInt() ?? 0;
      final times = (hourlyJson['time'] as List<dynamic>? ?? []).cast<String>();
      final temps = (hourlyJson['temperature_2m'] as List<dynamic>? ?? []);
      final precips =
          (hourlyJson['precipitation_probability'] as List<dynamic>? ?? []);
      final codes = (hourlyJson['weather_code'] as List<dynamic>? ?? []);

      final nowHour = DateTime.now().hour;
      final hourlyList = <HourlyWeather>[];
      for (int i = 0; i < times.length; i++) {
        final dt = DateTime.tryParse(times[i]);
        if (dt == null) continue;
        if (dt.hour >= nowHour && hourlyList.length < 8) {
          hourlyList.add(
            HourlyWeather(
              hour: dt.hour,
              tempC: (temps[i] as num).toDouble(),
              precipProbability:
                  i < precips.length ? (precips[i] as num? ?? 0).toInt() : 0,
              weatherCode: i < codes.length ? (codes[i] as num? ?? 0).toInt() : 0,
            ),
          );
        }
      }

      return WeatherData(
        city: city,
        latitude: latitude,
        longitude: longitude,
        temperatureC: (current['temperature_2m'] as num).toDouble(),
        feelsLikeC: (current['apparent_temperature'] as num).toDouble(),
        highC: ((daily['temperature_2m_max'] as List).first as num).toDouble(),
        lowC: ((daily['temperature_2m_min'] as List).first as num).toDouble(),
        condition: describeWmoCode(code),
        weatherCode: code,
        humidity: (current['relative_humidity_2m'] as num).toInt(),
        windKmh: (current['wind_speed_10m'] as num).toDouble(),
        precipProbability:
            ((daily['precipitation_probability_max'] as List).first as num? ?? 0)
                .toInt(),
        uvIndex: ((daily['uv_index_max'] as List).first as num? ?? 4).toDouble(),
        hourly: hourlyList,
        fetchedAt: DateTime.now(),
        isLive: true,
      );
    } catch (_) {
      return fallbackWeather(city: city, latitude: latitude, longitude: longitude);
    }
  }

  static WeatherData fallbackWeather({
    String city = 'Austin, Texas',
    double latitude = 30.2672,
    double longitude = -97.7431,
  }) {
    final nowHour = DateTime.now().hour;
    return WeatherData(
      city: city,
      latitude: latitude,
      longitude: longitude,
      temperatureC: 19.5,
      feelsLikeC: 19.0,
      highC: 23.0,
      lowC: 12.0,
      condition: 'Partly Cloudy',
      weatherCode: 2,
      humidity: 54,
      windKmh: 13.0,
      precipProbability: 50,
      uvIndex: 5.5,
      hourly: List.generate(6, (idx) {
        final h = (nowHour + idx * 2) % 24;
        return HourlyWeather(
          hour: h,
          tempC: 18.0 + (idx <= 2 ? idx * 2.0 : (5 - idx) * 1.5),
          precipProbability: idx == 2 || idx == 3 ? 55 : 15,
          weatherCode: idx == 2 || idx == 3 ? 61 : 2,
        );
      }),
      fetchedAt: DateTime.now(),
      isLive: false,
    );
  }

  static String describeWmoCode(int code) {
    if (code == 0) return 'Clear Sky';
    if (code == 1) return 'Mostly Clear';
    if (code == 2) return 'Partly Cloudy';
    if (code == 3) return 'Overcast';
    if (code == 45 || code == 48) return 'Foggy';
    if (code >= 51 && code <= 57) return 'Light Drizzle';
    if (code >= 61 && code <= 67) return 'Rain Showers';
    if (code >= 71 && code <= 77) return 'Snowfall';
    if (code >= 80 && code <= 82) return 'Rain Showers';
    if (code >= 85 && code <= 86) return 'Snow Showers';
    if (code >= 95) return 'Thunderstorms';
    return 'Mild Conditions';
  }
}
