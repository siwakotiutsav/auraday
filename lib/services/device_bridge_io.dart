import 'dart:io';
import 'package:flutter/services.dart';

class DeviceAppEntry {
  final String name;
  final String identifier;
  final String category;

  const DeviceAppEntry({
    required this.name,
    required this.identifier,
    this.category = 'Installed',
  });
}

class DeviceBridge {
  static const MethodChannel _channel = MethodChannel('com.koshira.app/device');

  static const List<DeviceAppEntry> fallbackApps = [
    DeviceAppEntry(name: 'YouTube', identifier: 'youtube', category: 'Video'),
    DeviceAppEntry(name: 'Instagram', identifier: 'instagram', category: 'Social'),
    DeviceAppEntry(name: 'TikTok', identifier: 'tiktok', category: 'Social'),
    DeviceAppEntry(name: 'Discord', identifier: 'discord', category: 'Chat'),
    DeviceAppEntry(name: 'Reddit', identifier: 'reddit', category: 'Social'),
    DeviceAppEntry(name: 'X / Twitter', identifier: 'twitter', category: 'Social'),
    DeviceAppEntry(name: 'Twitch', identifier: 'twitch', category: 'Video'),
    DeviceAppEntry(name: 'Netflix', identifier: 'netflix', category: 'Video'),
    DeviceAppEntry(name: 'Steam', identifier: 'steam', category: 'Games'),
    DeviceAppEntry(name: 'Spotify', identifier: 'spotify', category: 'Media'),
    DeviceAppEntry(name: 'Chrome', identifier: 'chrome', category: 'Browser'),
    DeviceAppEntry(name: 'Microsoft Edge', identifier: 'msedge', category: 'Browser'),
    DeviceAppEntry(name: 'WhatsApp', identifier: 'whatsapp', category: 'Chat'),
    DeviceAppEntry(name: 'Telegram', identifier: 'telegram', category: 'Chat'),
  ];

  /// Requests Microphone, Speech Recognition & Notification permissions on-demand
  /// when the user explicitly activates Voice Mode or Push-to-Talk.
  static Future<bool> requestVoicePermissions() async {
    if (Platform.isAndroid) {
      try {
        final granted =
            await _channel.invokeMethod<bool>('requestVoicePermissions');
        return granted ?? true;
      } catch (_) {
        return true;
      }
    }
    return true;
  }

  /// Captures a single spoken utterance using the platform's built-in speech
  /// recognizer (Android SpeechRecognizer Intent or Windows System.Speech).
  static Future<String?> listenOnce({
    String prompt = 'Listening for Koshira...',
    int timeoutSeconds = 6,
  }) async {
    if (Platform.isAndroid) {
      try {
        final text = await _channel.invokeMethod<String>(
          'startSpeechCapture',
          {'prompt': prompt},
        );
        final clean = text?.trim() ?? '';
        return clean.isEmpty ? null : clean;
      } catch (_) {
        return null;
      }
    }

    if (Platform.isWindows) {
      try {
        final script = '''
try {
  Add-Type -AssemblyName System.Speech
  \$rec = New-Object System.Speech.Recognition.SpeechRecognitionEngine
  \$rec.SetInputToDefaultAudioDevice()
  \$rec.LoadGrammar((New-Object System.Speech.Recognition.DictationGrammar))
  \$res = \$rec.Recognize([TimeSpan]::FromSeconds($timeoutSeconds))
  \$rec.Dispose()
  if (\$res -ne \$null -and \$res.Text) { Write-Output \$res.Text }
} catch { }
''';
        final result = await Process.run(
          'powershell.exe',
          ['-NoProfile', '-NonInteractive', '-Command', script],
        ).timeout(Duration(seconds: timeoutSeconds + 4));
        if (result.exitCode == 0) {
          final out = (result.stdout as String).trim();
          if (out.isNotEmpty) return out;
        }
      } catch (_) {
        return null;
      }
    }

    return null;
  }

  /// Discovers real installed applications available on the user's device for
  /// Detox Mode app blocking selection.
  static Future<List<DeviceAppEntry>> getInstalledDeviceApps() async {
    final discovered = <String, DeviceAppEntry>{};

    if (Platform.isAndroid) {
      try {
        final raw = await _channel.invokeMethod<List<dynamic>>('getInstalledApps');
        if (raw != null) {
          for (final item in raw.whereType<Map>()) {
            final name = (item['name'] ?? '').toString().trim();
            final pkg = (item['package'] ?? name).toString().trim();
            if (name.isNotEmpty) {
              discovered[name.toLowerCase()] = DeviceAppEntry(
                name: name,
                identifier: pkg,
                category: 'Device App',
              );
            }
          }
        }
      } catch (_) {}
    } else if (Platform.isWindows) {
      final roots = <String>[
        r'C:\ProgramData\Microsoft\Windows\Start Menu\Programs',
        if (Platform.environment['APPDATA'] != null)
          '${Platform.environment['APPDATA']}\\Microsoft\\Windows\\Start Menu\\Programs',
      ];
      for (final root in roots) {
        final dir = Directory(root);
        if (!dir.existsSync()) continue;
        try {
          await for (final entity in dir.list(recursive: true, followLinks: false)) {
            if (entity is File && entity.path.toLowerCase().endsWith('.lnk')) {
              final base = entity.uri.pathSegments.last;
              final name = base.substring(0, base.length - 4).trim();
              final lower = name.toLowerCase();
              if (name.isEmpty ||
                  lower.contains('uninstall') ||
                  lower.contains('readme') ||
                  lower.contains('help') ||
                  lower.contains('koshira')) {
                continue;
              }
              discovered[lower] = DeviceAppEntry(
                name: name,
                identifier: lower.replaceAll(' ', ''),
                category: 'Installed on PC',
              );
            }
          }
        } catch (_) {}
      }
    } else if (Platform.isMacOS) {
      final roots = <String>[
        '/Applications',
        if (Platform.environment['HOME'] != null)
          '${Platform.environment['HOME']}/Applications',
      ];
      for (final root in roots) {
        final dir = Directory(root);
        if (!dir.existsSync()) continue;
        try {
          await for (final entity in dir.list(followLinks: false)) {
            if (entity.path.endsWith('.app')) {
              final seg = entity.uri.pathSegments
                  .where((s) => s.isNotEmpty)
                  .last;
              final name = seg.replaceAll('.app', '').trim();
              if (name.isNotEmpty && name.toLowerCase() != 'koshira') {
                discovered[name.toLowerCase()] = DeviceAppEntry(
                  name: name,
                  identifier: name.toLowerCase(),
                  category: 'Mac App',
                );
              }
            }
          }
        } catch (_) {}
      }
    } else if (Platform.isLinux) {
      final roots = <String>[
        '/usr/share/applications',
        if (Platform.environment['HOME'] != null)
          '${Platform.environment['HOME']}/.local/share/applications',
      ];
      for (final root in roots) {
        final dir = Directory(root);
        if (!dir.existsSync()) continue;
        try {
          await for (final entity in dir.list(followLinks: false)) {
            if (entity is File && entity.path.endsWith('.desktop')) {
              final lines = await entity.readAsLines();
              for (final line in lines) {
                if (line.startsWith('Name=')) {
                  final name = line.substring(5).trim();
                  if (name.isNotEmpty && name.toLowerCase() != 'koshira') {
                    discovered[name.toLowerCase()] = DeviceAppEntry(
                      name: name,
                      identifier: name.toLowerCase(),
                      category: 'Linux App',
                    );
                  }
                  break;
                }
              }
            }
          }
        } catch (_) {}
      }
    }

    if (discovered.isEmpty) {
      return fallbackApps;
    }

    final list = discovered.values.toList()
      ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    return list;
  }

  /// Checks whether any user-blocked desktop application is currently running
  /// during an active Detox session so Koshira can surface the Detox Overlay.
  static Future<String?> detectRunningBlockedApp(
    List<String> blockedApps,
  ) async {
    if (blockedApps.isEmpty) return null;
    try {
      String output = '';
      if (Platform.isWindows) {
        final r = await Process.run('tasklist', ['/FO', 'CSV', '/NH'])
            .timeout(const Duration(seconds: 3));
        if (r.exitCode == 0) output = (r.stdout as String).toLowerCase();
      } else if (Platform.isMacOS || Platform.isLinux) {
        final r = await Process.run('ps', ['-eo', 'comm'])
            .timeout(const Duration(seconds: 3));
        if (r.exitCode == 0) output = (r.stdout as String).toLowerCase();
      } else {
        return null;
      }

      if (output.isEmpty) return null;
      for (final app in blockedApps) {
        final token = app
            .toLowerCase()
            .replaceAll(RegExp(r'[^a-z0-9]+'), '')
            .trim();
        if (token.length < 3) continue;
        if (output.contains(token)) {
          return app;
        }
      }
    } catch (_) {}
    return null;
  }
}
