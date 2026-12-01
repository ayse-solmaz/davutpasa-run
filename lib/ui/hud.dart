import 'package:flutter/material.dart';

import '../core/constants.dart';
import '../core/game.dart';

/// Minimal Phase 1 HUD displaying live score, distance, and speed.
class HudOverlay extends StatelessWidget {
  const HudOverlay({
    super.key,
    required this.game,
  });

  final DavutpasaRunGame game;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: AnimatedBuilder(
            animation: game.gameState,
            builder: (context, _) {
              final state = game.gameState;
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      _StatBadge(
                        label: GameConstants.hudScoreLabel,
                        value: '${state.score}',
                      ),
                      _StatBadge(
                        label: GameConstants.hudDistanceLabel,
                        value: '${state.distanceMeters} m',
                      ),
                      _StatBadge(
                        label: GameConstants.hudSpeedLabel,
                        value: '${state.speed.toStringAsFixed(0)} m/s',
                      ),
                    ],
                  ),
                  const Spacer(),
                  if (state.isPlaying)
                    Center(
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
                            fontSize: 12,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                    ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

class _StatBadge extends StatelessWidget {
  const _StatBadge({
    required this.label,
    required this.value,
  });

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: const Color(0x990F172A),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0x44FFFFFF)),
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
            style: const TextStyle(
              color: Color(0xFFFFFFFF),
              fontSize: 16,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }
}
