import 'package:flutter/material.dart';

import '../core/game.dart';
import '../shared/constants.dart';
import '../systems/mission_system.dart';

/// Game Over overlay showing score, high score, reached zone, collected logos,
/// multiplier upgrade notice, active mission progress, and Play Again action.
class GameOverOverlay extends StatelessWidget {
  const GameOverOverlay({
    super.key,
    required this.game,
  });

  final DavutpasaRunGame game;

  @override
  Widget build(BuildContext context) {
    final state = game.gameState;
    return Material(
      color: const Color(0xBB0B1120),
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(vertical: 20),
          child: Container(
            constraints: const BoxConstraints(maxWidth: 360),
            margin: const EdgeInsets.symmetric(horizontal: 20),
            padding: const EdgeInsets.all(22),
            decoration: BoxDecoration(
              color: const Color(0xFF1E293B),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: const Color(0xFF334155), width: 1.5),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x88000000),
                  blurRadius: 24,
                  offset: Offset(0, 12),
                ),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  GameConstants.gameOverTitle,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: Color(0xFFFFFFFF),
                    fontSize: 26,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                if (state.wasCaughtByDog ||
                    state.lastHitObstacleLabel != null) ...[
                  const SizedBox(height: 4),
                  Text(
                    state.wasCaughtByDog
                        ? GameConstants.chaserCaughtText
                        : 'Çarpılan engel: ${state.lastHitObstacleLabel}',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: Color(0xFFFCA5A5),
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
                if (state.multiplierGainedThisRun > 0) ...[
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0x3322C55E),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: const Color(0xFF22C55E)),
                    ),
                    child: Text(
                      '${GameConstants.gameOverNewMultiplierPrefix}: ${state.permanentMultiplier}x!',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: Color(0xFF86EFAC),
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 16),
                _ResultRow(
                  label: GameConstants.gameOverScoreLabel,
                  value: '${state.score}',
                ),
                const SizedBox(height: 8),
                _ResultRow(
                  label: GameConstants.gameOverHighScoreLabel,
                  value: '${state.highScore}',
                ),
                const SizedBox(height: 8),
                _ResultRow(
                  label: GameConstants.gameOverZoneLabel,
                  value: state.currentZoneName,
                ),
                const SizedBox(height: 8),
                _ResultRow(
                  label: GameConstants.gameOverLogosLabel,
                  value: '${state.runLogos} (${state.walletLogos})',
                ),
                const SizedBox(height: 14),
                const Text(
                  GameConstants.missionsTitle,
                  style: TextStyle(
                    color: Color(0xFF38BDF8),
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 6),
                for (final mission in state.activeMissions) ...[
                  _GameOverMissionRow(mission: mission),
                  const SizedBox(height: 6),
                ],
                const SizedBox(height: 16),
                ElevatedButton(
                  onPressed: game.restartGame,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF2563EB),
                    foregroundColor: const Color(0xFFFFFFFF),
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: const Text(
                    GameConstants.gameOverPlayAgain,
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                TextButton(
                  onPressed: game.returnToMainMenu,
                  style: TextButton.styleFrom(
                    foregroundColor: const Color(0xFF94A3B8),
                  ),
                  child: const Text(
                    GameConstants.menuMainMenuButton,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ResultRow extends StatelessWidget {
  const _ResultRow({
    required this.label,
    required this.value,
  });

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: const TextStyle(
            color: Color(0xFFCBD5E1),
            fontSize: 14,
            fontWeight: FontWeight.w500,
          ),
        ),
        const SizedBox(width: 12),
        Flexible(
          child: Text(
            value,
            textAlign: TextAlign.end,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: Color(0xFFFFFFFF),
              fontSize: 15,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
      ],
    );
  }
}

class _GameOverMissionRow extends StatelessWidget {
  const _GameOverMissionRow({required this.mission});

  final MissionProgress mission;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: const Color(0xFF0F172A),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              mission.def.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: Color(0xFFE2E8F0),
                fontSize: 11,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Text(
            '${mission.progress}/${mission.def.target}',
            style: TextStyle(
              color: mission.isCompleted
                  ? const Color(0xFF4ADE80)
                  : const Color(0xFF94A3B8),
              fontSize: 11,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }
}
