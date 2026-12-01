import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../core/game.dart';
import '../../core/game_state.dart';
import '../../shared/constants.dart';
import 'hud_widgets.dart';

/// In-run HUD: score, active multiplier, logo count, active zone, pause
/// button, concurrent power-up timer bars, BinBin inventory, and the mission
/// preview shown at run start.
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
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        child: AnimatedBuilder(
          animation: game.gameState,
          builder: (context, _) {
            final state = game.gameState;
            return Stack(
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _TopBar(game: game, state: state),
                    if (state.isMissionToastVisible) ...[
                      const SizedBox(height: 8),
                      _MissionCompletedToast(
                        subtitle: state.missionToastSubtitle,
                      ),
                    ],
                    if (state.isPlaying &&
                        (state.isBinbinActive || state.isCoffeeActive)) ...[
                      const SizedBox(height: 8),
                      _PowerUpBars(game: game, state: state),
                    ],
                    const Spacer(),
                    // Placed above the bottom bar to avoid overlapping the zone banner.
                    if (state.showStartMissions &&
                        state.activeMissions.isNotEmpty) ...[
                      _StartMissionsPreview(state: state),
                      const SizedBox(height: 8),
                    ],
                    if (state.isPlaying) _BottomBar(game: game, state: state),
                  ],
                ),
                if (state.isStumbleWarningVisible || state.isStumbleActive)
                  Positioned.fill(
                    child: _StumbleWarningBorder(
                      intensity: state.isStumbleWarningVisible
                          ? state.stumbleWarningOpacity
                          : 0.35,
                    ),
                  ),
                if (state.isResumingCountdown)
                  _ResumeCountdownOverlay(step: state.resumeCountdownStep),
              ],
            );
          },
        ),
      ),
    );
  }
}

String? _assetPath(DavutpasaRunGame game, String key) =>
    game.assetRegistry.getMeta(key)?.path;

/// Score, multiplier, logos, zone and pause button.
class _TopBar extends StatelessWidget {
  const _TopBar({required this.game, required this.state});

  final DavutpasaRunGame game;
  final GameState state;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        IgnorePointer(
          child: StatBadge(
            label: GameConstants.hudScoreLabel,
            value: '${state.score}',
          ),
        ),
        const SizedBox(width: 6),
        IgnorePointer(
          child: StatBadge(
            label: GameConstants.hudMultiplierLabel,
            value: '${state.activeMultiplier}x',
            accentColor: state.isCoffeeActive
                ? const Color(0xFFF59E0B)
                : const Color(0xFF38BDF8),
          ),
        ),
        const SizedBox(width: 6),
        IgnorePointer(
          child: IconStatBadge(
            assetPath: _assetPath(game, GameConstants.uiIconLogoKey),
            fallbackIcon: Icons.stars_rounded,
            label: GameConstants.hudLogoLabel,
            value: '${state.runLogos}',
            iconColor: const Color(0xFFFBBF24),
          ),
        ),
        const SizedBox(width: 6),
        Expanded(
          child: IgnorePointer(
            child: StatBadge(
              label: GameConstants.hudZoneLabel,
              value: state.currentZoneName,
              accentColor: state.currentZoneAccent,
              compactValue: true,
            ),
          ),
        ),
        const SizedBox(width: 6),
        if (state.isPlaying)
          HudPauseButton(
            assetPath: _assetPath(game, GameConstants.uiBtnPauseKey),
            onPressed: game.pauseGame,
          ),
      ],
    );
  }
}

/// Separate timer bars for BinBin and 21co when either is active.
class _PowerUpBars extends StatelessWidget {
  const _PowerUpBars({required this.game, required this.state});

  final DavutpasaRunGame game;
  final GameState state;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (state.isBinbinActive)
            PowerUpTimerBar(
              label: GameConstants.powerupBinbinLabel,
              remainingSeconds: state.binbinRemaining,
              progress: state.binbinProgress,
              barColor: const Color(0xFF10B981),
              assetPath: _assetPath(game, GameConstants.uiIconBinbinKey),
              fallbackIcon: Icons.electric_scooter_rounded,
            ),
          if (state.isBinbinActive && state.isCoffeeActive)
            const SizedBox(height: 6),
          if (state.isCoffeeActive)
            PowerUpTimerBar(
              label: GameConstants.powerupCoffeeLabel,
              remainingSeconds: state.coffeeRemaining,
              progress: state.coffeeProgress,
              barColor: const Color(0xFFF59E0B),
              assetPath: _assetPath(game, GameConstants.uiIconCoffeeKey),
              fallbackIcon: Icons.coffee_rounded,
            ),
        ],
      ),
    );
  }
}

/// Compact list of active missions shown briefly at run start.
class _StartMissionsPreview extends StatelessWidget {
  const _StartMissionsPreview({required this.state});

  final GameState state;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: Align(
        alignment: Alignment.centerLeft,
        child: Container(
          constraints: const BoxConstraints(maxWidth: 260),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          decoration: BoxDecoration(
            color: const Color(0xBB0F172A),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: const Color(0x6638BDF8)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                GameConstants.missionsTitle,
                style: TextStyle(
                  color: Color(0xFF38BDF8),
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 4),
              for (final mission in state.activeMissions)
                Padding(
                  padding: const EdgeInsets.only(bottom: 2),
                  child: Text(
                    '• ${mission.def.title} (${mission.progress}/${mission.def.target})',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Color(0xFFE2E8F0),
                      fontSize: 11,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// BinBin inventory trigger, distance + controls hint, and debug shortcuts.
class _BottomBar extends StatelessWidget {
  const _BottomBar({required this.game, required this.state});

  final DavutpasaRunGame game;
  final GameState state;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        BinbinInventoryButton(
          count: state.binbinInventory,
          isActive: state.isBinbinActive,
          assetPath: _assetPath(game, GameConstants.uiIconBinbinKey),
          onPressed: game.activateBinbin,
        ),
        const SizedBox(width: 8),
        Expanded(
          child: IgnorePointer(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: const Color(0x88000000),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Text(
                '${state.distanceMeters} m • ${GameConstants.hudControlsHint}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: Color(0xFFE2E8F0),
                  fontSize: 10,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          ),
        ),
        if (kDebugMode) ...[
          const SizedBox(width: 6),
          DebugChip(
            label: GameConstants.debugSkipZoneLabel,
            onPressed: game.debugSkipToNextZone,
          ),
          const SizedBox(width: 4),
          DebugChip(
            label: GameConstants.debugPowerupsLabel,
            onPressed: game.debugActivateAllPowerUps,
          ),
        ],
      ],
    );
  }
}

/// Short top-center toast displayed when a mission finishes mid-run.
class _MissionCompletedToast extends StatelessWidget {
  const _MissionCompletedToast({required this.subtitle});

  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: Center(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
          decoration: BoxDecoration(
            color: const Color(0xDD064E3B),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: const Color(0xFF34D399), width: 1.4),
            boxShadow: const [
              BoxShadow(
                color: Color(0x55000000),
                blurRadius: 10,
                offset: Offset(0, 3),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                GameConstants.missionCompletedToastTitle,
                style: TextStyle(
                  color: Color(0xFF6EE7B7),
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                ),
              ),
              if (subtitle.isNotEmpty)
                Text(
                  subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Red pulsing warning border shown after a non-fatal stumble graze.
class _StumbleWarningBorder extends StatelessWidget {
  const _StumbleWarningBorder({required this.intensity});

  final double intensity;

  @override
  Widget build(BuildContext context) {
    final clamped = intensity.clamp(0.0, 1.0);
    return IgnorePointer(
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: const Color(0xFFEF4444).withValues(alpha: 0.78 * clamped),
            width: 5.0 + 3.0 * clamped,
          ),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFFDC2626).withValues(alpha: 0.22 * clamped),
              blurRadius: 24,
              spreadRadius: -4,
            ),
          ],
        ),
      ),
    );
  }
}

/// Centered 3-2-1 countdown badge shown briefly after resuming from pause.
class _ResumeCountdownOverlay extends StatelessWidget {
  const _ResumeCountdownOverlay({required this.step});

  final int step;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: Center(
        child: Container(
          width: 96,
          height: 96,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: const Color(0xCC0F172A),
            shape: BoxShape.circle,
            border: Border.all(color: const Color(0xFF38BDF8), width: 3.0),
            boxShadow: const [
              BoxShadow(
                color: Color(0x77000000),
                blurRadius: 18,
                spreadRadius: 2,
              ),
            ],
          ),
          child: Text(
            '$step',
            style: const TextStyle(
              color: Colors.white,
              fontSize: 48,
              fontWeight: FontWeight.w900,
            ),
          ),
        ),
      ),
    );
  }
}
