import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'theme.dart';

class TutorialStep {
  const TutorialStep({
    required this.anchor,
    required this.title,
    required this.description,
  });

  final GlobalKey anchor;
  final String title;
  final String description;
}

class TutorialCoach {
  static Future<void> showOnce({
    required BuildContext context,
    required String userId,
    required String role,
    required String feature,
    required List<TutorialStep> steps,
  }) async {
    if (steps.isEmpty) return;
    final prefs = await SharedPreferences.getInstance();
    final seenKey = 'tutorial.$userId.$feature';
    final skipRoleKey = 'tutorial.$userId.$role.skip_all';
    if (prefs.getBool(skipRoleKey) ?? false) return;
    if (prefs.getBool(seenKey) ?? false) return;
    if (!context.mounted) return;

    final overlay = Overlay.of(context, rootOverlay: true);
    late OverlayEntry entry;
    var index = 0;
    var closed = false;

    Future<void> close({bool skipRole = false}) async {
      if (closed) return;
      closed = true;
      entry.remove();
      await prefs.setBool(seenKey, true);
      if (skipRole) await prefs.setBool(skipRoleKey, true);
    }

    entry = OverlayEntry(
      builder:
          (overlayContext) => _TutorialLayer(
            step: steps[index],
            index: index,
            total: steps.length,
            onSkip: () => unawaited(close(skipRole: true)),
            onNext: () {
              if (index + 1 == steps.length) {
                unawaited(close());
              } else {
                index++;
                entry.markNeedsBuild();
              }
            },
          ),
    );
    overlay.insert(entry);
  }
}

class _TutorialLayer extends StatelessWidget {
  const _TutorialLayer({
    required this.step,
    required this.index,
    required this.total,
    required this.onSkip,
    required this.onNext,
  });

  final TutorialStep step;
  final int index;
  final int total;
  final VoidCallback onSkip;
  final VoidCallback onNext;

  @override
  Widget build(BuildContext context) {
    final screen = MediaQuery.sizeOf(context);
    final render = step.anchor.currentContext?.findRenderObject();
    final box = render is RenderBox && render.hasSize ? render : null;
    final rect =
        box == null
            ? null
            : Rect.fromPoints(
              box.localToGlobal(Offset.zero),
              box.localToGlobal(box.size.bottomRight(Offset.zero)),
            );
    final cardWidth = math.min(390.0, screen.width - 32).toDouble();
    final cardHeight = math.min(226.0, screen.height * .42).toDouble();
    final anchorCenter =
        rect?.center ?? Offset(screen.width / 2, screen.height / 2);
    final showBelow = anchorCenter.dy < screen.height * .55;
    final top =
        rect == null
            ? (screen.height - cardHeight) / 2
            : (showBelow ? rect.bottom + 24 : rect.top - cardHeight - 24)
                .clamp(16.0, screen.height - cardHeight - 16)
                .toDouble();
    final left =
        ((rect?.center.dx ?? screen.width / 2) - cardWidth / 2)
            .clamp(16.0, screen.width - cardWidth - 16)
            .toDouble();

    return Material(
      color: Colors.transparent,
      child: Stack(
        children: [
          const ModalBarrier(dismissible: false, color: Color(0xB8000000)),
          if (rect != null)
            Positioned.fromRect(
              rect: rect.inflate(5),
              child: IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    border: Border.all(color: Colors.white, width: 2),
                    borderRadius: BorderRadius.circular(14),
                    color: Colors.white.withValues(alpha: .08),
                  ),
                ),
              ),
            ),
          if (rect != null)
            Positioned(
              left:
                  (rect.center.dx - left)
                      .clamp(20.0, cardWidth - 20)
                      .toDouble(),
              top: showBelow ? rect.bottom + 5 : top + cardHeight,
              child: IgnorePointer(
                child: Transform.rotate(
                  angle: showBelow ? math.pi : 0,
                  child: Icon(
                    Icons.arrow_drop_up,
                    size: 30,
                    color: Colors.white,
                  ),
                ),
              ),
            ),
          Positioned(
            left: left,
            top: top,
            width: cardWidth,
            height: cardHeight,
            child: _TutorialCard(
              step: step,
              index: index,
              total: total,
              onSkip: onSkip,
              onNext: onNext,
            ),
          ),
        ],
      ),
    );
  }
}

class _TutorialCard extends StatelessWidget {
  const _TutorialCard({
    required this.step,
    required this.index,
    required this.total,
    required this.onSkip,
    required this.onNext,
  });

  final TutorialStep step;
  final int index;
  final int total;
  final VoidCallback onSkip;
  final VoidCallback onNext;

  @override
  Widget build(BuildContext context) => Material(
    color: appColor(context, paper),
    elevation: 12,
    borderRadius: BorderRadius.circular(22),
    child: Padding(
      padding: const EdgeInsets.fromLTRB(20, 17, 16, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  step.title,
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.onSurface,
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              Text(
                '${index + 1} of $total',
                style: TextStyle(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                  fontSize: 12,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Expanded(
            child: SingleChildScrollView(
              child: Text(
                step.description,
                style: TextStyle(
                  color: Theme.of(context).colorScheme.onSurface,
                  height: 1.4,
                ),
              ),
            ),
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              TextButton(onPressed: onSkip, child: Text('Skip tutorial')),
              const SizedBox(width: 8),
              FilledButton(
                onPressed: onNext,
                child: Text(index + 1 == total ? 'Got it' : 'Next'),
              ),
            ],
          ),
        ],
      ),
    ),
  );
}
