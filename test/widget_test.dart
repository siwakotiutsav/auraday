import 'package:auraday/main.dart';
import 'package:auraday/models/models.dart';
import 'package:auraday/services/calendar_sync_service.dart';
import 'package:auraday/services/natural_language_parser.dart';
import 'package:auraday/services/voice_briefing_service.dart';
import 'package:auraday/services/weather_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('NaturalLanguageParser extracts time, date, priority, tag & recurrence', () {
    final base = DateTime(2026, 12, 14, 9, 0);
    final parsed = NaturalLanguageParser.parse(
      'Gym tomorrow 7am !high #Health every day',
      now: base,
    );

    expect(parsed.title, 'Gym');
    expect(parsed.dueDate, DateTime(2026, 12, 15, 7, 0));
    expect(parsed.priority, TaskPriority.high);
    expect(parsed.listTag, 'Health');
    expect(parsed.recurrence, RecurrenceRule.daily);
  });

  test('VoiceBriefingService composes greeting, weather tip, calendars & todos', () {
    final service = VoiceBriefingService();
    final weather = WeatherService.fallbackWeather(city: 'Austin');
    final demo = CalendarSyncService.buildDemoSyncData(
      now: DateTime(2026, 12, 14, 8, 0),
    );
    final script = service.buildBriefingScript(
      config: const MorningBriefingConfig(greetingName: 'Utsav'),
      weather: weather,
      useFahrenheit: true,
      todayEvents: demo.events
          .where((e) => e.startTime.day == 14)
          .toList(),
      todayTodos: demo.scheduledTodos,
      now: DateTime(2026, 12, 14, 7, 30),
    );

    expect(script, contains('Good morning, Utsav!'));
    expect(script, contains('Austin'));
    expect(script, contains('umbrella'));
    expect(script, contains('Outlook'));
    expect(script, contains('to-do list'));
  });

  testWidgets('AuraDay app renders My Day and navigates across core tabs', (
    WidgetTester tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(
      const AuraDayApp(useGoogleFonts: false, fetchLiveWeather: false),
    );
    await tester.pumpAndSettle();

    expect(find.text('Play Morning Briefing'), findsOneWidget);

    await tester.tap(find.text('To-Do').last);
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('To-Do Wizard'), findsOneWidget);

    await tester.tap(find.text('Calendar').last);
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Unified Calendar'), findsOneWidget);

    await tester.tap(find.text('Briefing').last);
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Test Morning Briefing'), findsOneWidget);

    await tester.tap(find.text('Focus').last);
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Focus & Habits'), findsOneWidget);

    await tester.tap(find.text('Sync').last);
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Sync & Purple Theme Studio'), findsOneWidget);
  });
}
