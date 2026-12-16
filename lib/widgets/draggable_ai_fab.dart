import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../state/aura_provider.dart';
import '../theme/aura_theme.dart';
import 'productivity_assistant_sheet.dart';

/// Floating purple AI assistant button that users can drag anywhere on screen.
/// Automatically persists its normalized position across app launches.
class DraggableAiAssistantFab extends StatefulWidget {
  final VoidCallback? onJumpToFocus;
  final VoidCallback? onOpenAiSettings;

  const DraggableAiAssistantFab({
    super.key,
    this.onJumpToFocus,
    this.onOpenAiSettings,
  });

  @override
  State<DraggableAiAssistantFab> createState() =>
      _DraggableAiAssistantFabState();
}

class _DraggableAiAssistantFabState extends State<DraggableAiAssistantFab> {
  static const double _size = 58;
  Offset? _dragOffset;

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AuraProvider>();
    final aura = context.aura;

    return LayoutBuilder(
      builder: (context, constraints) {
        final maxX = (constraints.maxWidth - _size - 8).clamp(8.0, double.infinity);
        final maxY = (constraints.maxHeight - _size - 8).clamp(8.0, double.infinity);

        final currentX = _dragOffset != null
            ? _dragOffset!.dx.clamp(8.0, maxX)
            : (provider.assistantFabX * maxX).clamp(8.0, maxX);
        final currentY = _dragOffset != null
            ? _dragOffset!.dy.clamp(8.0, maxY)
            : (provider.assistantFabY * maxY).clamp(8.0, maxY);

        return Stack(
          children: [
            Positioned(
              left: currentX,
              top: currentY,
              child: GestureDetector(
                key: const ValueKey('draggable_ai_fab_orb'),
                onPanStart: (_) {
                  setState(() => _dragOffset = Offset(currentX, currentY));
                },
                onPanUpdate: (details) {
                  setState(() {
                    final prev = _dragOffset ?? Offset(currentX, currentY);
                    _dragOffset = Offset(
                      (prev.dx + details.delta.dx).clamp(8.0, maxX),
                      (prev.dy + details.delta.dy).clamp(8.0, maxY),
                    );
                  });
                },
                onPanEnd: (_) {
                  final end = _dragOffset;
                  setState(() => _dragOffset = null);
                  if (end != null && maxX > 0 && maxY > 0) {
                    provider.setAssistantFabPosition(
                      end.dx / maxX,
                      end.dy / maxY,
                    );
                  }
                },
                onTap: () => showProductivityAssistantSheet(
                  context,
                  onJumpToFocus: widget.onJumpToFocus,
                  onOpenAiSettings: widget.onOpenAiSettings,
                ),
                child: Semantics(
                  button: true,
                  label: 'Open Koshira Productivity Assistant',
                  child: Tooltip(
                    message:
                        '${provider.voicePrefs.assistantName} Productivity Assistant (Drag to move)',
                    child: Container(
                      width: _size,
                      height: _size,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: LinearGradient(
                          colors: [
                            aura.primaryAccent,
                            const Color(0xFF5B21B6),
                          ],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.38),
                          width: 1.5,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: aura.primaryAccent.withValues(alpha: 0.45),
                            blurRadius: 16,
                            offset: const Offset(0, 6),
                          ),
                        ],
                      ),
                      child: const Icon(
                        Icons.auto_awesome_rounded,
                        color: Colors.white,
                        size: 28,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}
