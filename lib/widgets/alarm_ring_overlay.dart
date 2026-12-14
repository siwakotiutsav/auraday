import 'dart:math';
import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../models/models.dart';
import '../state/aura_provider.dart';
import '../theme/aura_theme.dart';

class AlarmRingOverlay extends StatefulWidget {
  final AlarmModel alarm;

  const AlarmRingOverlay({super.key, required this.alarm});

  @override
  State<AlarmRingOverlay> createState() => _AlarmRingOverlayState();
}

class _AlarmRingOverlayState extends State<AlarmRingOverlay>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulse;
  final _mathController = TextEditingController();
  late final int _a;
  late final int _b;
  late final List<int> _tapOrder;
  int _nextTapExpected = 1;
  String? _errorMsg;

  @override
  void initState() {
    super.initState();
    _pulse = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    )..repeat(reverse: true);
    final rng = Random();
    _a = 12 + rng.nextInt(18);
    _b = 7 + rng.nextInt(14);
    _tapOrder = [1, 2, 3, 4]..shuffle(rng);
  }

  @override
  void dispose() {
    _pulse.dispose();
    _mathController.dispose();
    super.dispose();
  }

  Future<void> _completeChallenge() async {
    await context.read<AuraProvider>().dismissRingingAlarm(playBriefing: true);
  }

  void _checkMath() {
    final ans = int.tryParse(_mathController.text.trim());
    if (ans == _a + _b) {
      _completeChallenge();
    } else {
      setState(() => _errorMsg = 'Not quite — try again to unlock your morning briefing!');
    }
  }

  void _handleTapNumber(int num) {
    if (num == _nextTapExpected) {
      if (_nextTapExpected == 4) {
        _completeChallenge();
      } else {
        setState(() {
          _nextTapExpected++;
          _errorMsg = null;
        });
      }
    } else {
      setState(() {
        _nextTapExpected = 1;
        _errorMsg = 'Sequence reset — tap 1 → 2 → 3 → 4 in order.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final aura = context.aura;
    return Material(
      color: Colors.transparent,
      child: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: aura.heroGradient,
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
          ),
        ),
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 440),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    ScaleTransition(
                      scale: Tween(begin: 0.94, end: 1.08).animate(
                        CurvedAnimation(
                          parent: _pulse,
                          curve: Curves.easeInOut,
                        ),
                      ),
                      child: Container(
                        width: 96,
                        height: 96,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: Colors.white.withValues(alpha: 0.18),
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.5),
                            width: 2,
                          ),
                        ),
                        child: const Icon(
                          Icons.alarm_on_rounded,
                          size: 48,
                          color: Colors.white,
                        ),
                      ),
                    ),
                    const SizedBox(height: 20),
                    Text(
                      DateFormat('h:mm a').format(DateTime.now()),
                      style: Theme.of(context).textTheme.displayMedium?.copyWith(
                            color: Colors.white,
                            fontWeight: FontWeight.w800,
                          ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      widget.alarm.label,
                      style: Theme.of(context)
                          .textTheme
                          .titleLarge
                          ?.copyWith(color: Colors.white),
                    ),
                    if (widget.alarm.speakMorningBriefing) ...[
                      const SizedBox(height: 6),
                      Text(
                        'Morning Voice Briefing will play automatically once dismissed',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.85),
                        ),
                      ),
                    ],
                    const SizedBox(height: 28),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.25),
                        borderRadius: BorderRadius.circular(24),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.25),
                        ),
                      ),
                      child: switch (widget.alarm.challengeType) {
                        WakeChallengeType.mathPuzzle => Column(
                            children: [
                              const Text(
                                'Wake-Up Math Challenge',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w700,
                                  fontSize: 16,
                                ),
                              ),
                              const SizedBox(height: 12),
                              Text(
                                '$_a + $_b = ?',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w800,
                                  fontSize: 32,
                                ),
                              ),
                              const SizedBox(height: 12),
                              TextField(
                                controller: _mathController,
                                keyboardType: TextInputType.number,
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 20,
                                  fontWeight: FontWeight.w700,
                                ),
                                decoration: InputDecoration(
                                  hintText: 'Enter sum',
                                  hintStyle: TextStyle(
                                    color: Colors.white.withValues(alpha: 0.55),
                                  ),
                                  fillColor: Colors.white.withValues(alpha: 0.14),
                                ),
                                onSubmitted: (_) => _checkMath(),
                              ),
                              const SizedBox(height: 12),
                              SizedBox(
                                width: double.infinity,
                                child: FilledButton.icon(
                                  style: FilledButton.styleFrom(
                                    backgroundColor: Colors.white,
                                    foregroundColor: const Color(0xFF3B0764),
                                  ),
                                  onPressed: _checkMath,
                                  icon: const Icon(
                                      Icons.record_voice_over_rounded),
                                  label: const Text(
                                      'Solve & Start Morning Briefing'),
                                ),
                              ),
                            ],
                          ),
                        WakeChallengeType.tapSequence => Column(
                            children: [
                              const Text(
                                'Purple Sequence Challenge',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w700,
                                  fontSize: 16,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                'Tap 1 → 2 → 3 → 4 in order (Next: $_nextTapExpected)',
                                style: TextStyle(
                                  color: Colors.white.withValues(alpha: 0.85),
                                ),
                              ),
                              const SizedBox(height: 16),
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceEvenly,
                                children: _tapOrder.map((n) {
                                  final done = n < _nextTapExpected;
                                  return GestureDetector(
                                    onTap: () => _handleTapNumber(n),
                                    child: AnimatedContainer(
                                      duration:
                                          const Duration(milliseconds: 180),
                                      width: 58,
                                      height: 58,
                                      decoration: BoxDecoration(
                                        shape: BoxShape.circle,
                                        color: done
                                            ? const Color(0xFF10B981)
                                            : Colors.white
                                                .withValues(alpha: 0.22),
                                        border: Border.all(
                                          color: Colors.white,
                                          width: 1.8,
                                        ),
                                      ),
                                      alignment: Alignment.center,
                                      child: Text(
                                        '$n',
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontWeight: FontWeight.w800,
                                          fontSize: 22,
                                        ),
                                      ),
                                    ),
                                  );
                                }).toList(),
                              ),
                            ],
                          ),
                        WakeChallengeType.none => SizedBox(
                            width: double.infinity,
                            child: FilledButton.icon(
                              style: FilledButton.styleFrom(
                                backgroundColor: Colors.white,
                                foregroundColor: const Color(0xFF3B0764),
                              ),
                              onPressed: _completeChallenge,
                              icon: const Icon(Icons.wb_sunny_rounded),
                              label: const Text('Dismiss & Play Morning Briefing'),
                            ),
                          ),
                      },
                    ),
                    if (_errorMsg != null) ...[
                      const SizedBox(height: 10),
                      Text(
                        _errorMsg!,
                        style: const TextStyle(
                          color: Color(0xFFFDE68A),
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                    const SizedBox(height: 16),
                    TextButton.icon(
                      onPressed: () =>
                          context.read<AuraProvider>().snoozeRingingAlarm(),
                      icon: const Icon(Icons.snooze_rounded,
                          color: Colors.white70),
                      label: const Text(
                        'Snooze 5 min',
                        style: TextStyle(color: Colors.white70),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
