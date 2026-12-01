import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../core/constants.dart';
import '../core/game.dart';

/// Phase 2 HUD displaying live score, distance, and active zone name.
class HudOverlay extends StatelessWidget {
  const HudOverlay({
    super.key,
    required this.game,
  });

  final DavutpasaRunGame game;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        child: AnimatedBuilder(
          animation: game.gameState,
          builder: (context, _) {
            final state = game.gameState;
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                IgnorePointer(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _StatBadge(
                        label: GameConstants.hudScoreLabel,
                        value: '${state.score}',
                      ),
                      const SizedBox(width: 8),
                      _StatBadge(
                        label: GameConstants.hudDistanceLabel,
                        value: '${state.distanceMeters} m',
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _StatBadge(
                          label: GameConstants.hudZoneLabel,
                          value: state.currentZoneName,
                          accentColor: state.currentZoneAccent,
                          compactValue: true,
                        ),
                      ),
                    ],
                  ),
                ),
                const Spacer(),
                if (state.isPlaying)
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      IgnorePointer(
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0x88000000),
                            borderRadius: BorderRadius.circular(16),
                          ),
                          child: const Text(
                            GameConstants.hudControlsHint,
                            style: TextStyle(
                              color: Color(0xFFE2E8F0),
                              fontSize: 11,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                      ),
                      if (kDebugMode) ...[
                        const SizedBox(width: 8),
                        ElevatedButton(
                          onPressed: game.debugSkipToNextZone,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xCC0F172A),
                            foregroundColor: const Color(0xFF38BDF8),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 6,
                            ),
                            minimumSize: Size.zero,
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            side: const BorderSide(
                              color: Color(0xFF38BDF8),
                              width: 1,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                          child: const Text(
                            GameConstants.debugSkipZoneLabel,
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _StatBadge extends StatelessWidget {
  const _StatBadge({
    required this.label,
    required this.value,
    this.accentColor,
    this.compactValue = false,
  });

  final String label;
  final String value;
  final Color? accentColor;
  final bool compactValue;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: const Color(0x990F172A),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: accentColor?.withValues(alpha: 0.7) ?? const Color(0x44FFFFFF),
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            style: const TextStyle(
              color: Color(0xFF94A3B8),
              fontSize: 10,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.8,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: const Color(0xFFFFFFFF),
              fontSize: compactValue ? 13 : 15,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }
}
