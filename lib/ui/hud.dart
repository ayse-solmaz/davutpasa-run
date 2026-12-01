import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../core/constants.dart';
import '../core/game.dart';

/// Phase 3 HUD displaying score, active multiplier, logo count, active zone,
/// pause button, concurrent power-up timer bars, BinBin inventory, and
/// initial mission preview at run start.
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
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Top HUD row: Score, Multiplier, Logos, Zone, Pause
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    IgnorePointer(
                      child: _StatBadge(
                        label: GameConstants.hudScoreLabel,
                        value: '${state.score}',
                      ),
                    ),
                    const SizedBox(width: 6),
                    IgnorePointer(
                      child: _StatBadge(
                        label: GameConstants.hudMultiplierLabel,
                        value: '${state.activeMultiplier}x',
                        accentColor: state.isCoffeeActive
                            ? const Color(0xFFF59E0B)
                            : const Color(0xFF38BDF8),
                      ),
                    ),
                    const SizedBox(width: 6),
                    IgnorePointer(
                      child: _IconStatBadge(
                        assetPath:
                            game.assetRegistry
                                .getMeta(GameConstants.uiIconLogoKey)
                                ?.path,
                        fallbackIcon: Icons.stars_rounded,
                        label: GameConstants.hudLogoLabel,
                        value: '${state.runLogos}',
                        iconColor: const Color(0xFFFBBF24),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: IgnorePointer(
                        child: _StatBadge(
                          label: GameConstants.hudZoneLabel,
                          value: state.currentZoneName,
                          accentColor: state.currentZoneAccent,
                          compactValue: true,
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    if (state.isPlaying)
                      _PauseButton(
                        assetPath: game.assetRegistry
                            .getMeta(GameConstants.uiBtnPauseKey)
                            ?.path,
                        onPressed: game.pauseGame,
                      ),
                  ],
                ),

                // Separate concurrent power-up timer bars
                if (state.isPlaying &&
                    (state.isBinbinActive || state.isCoffeeActive)) ...[
                  const SizedBox(height: 8),
                  IgnorePointer(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (state.isBinbinActive)
                          _PowerUpTimerBar(
                            label: GameConstants.powerupBinbinLabel,
                            remainingSeconds: state.binbinRemaining,
                            progress: state.binbinProgress,
                            barColor: const Color(0xFF10B981),
                            assetPath: game.assetRegistry
                                .getMeta(GameConstants.uiIconBinbinKey)
                                ?.path,
                            fallbackIcon: Icons.electric_scooter_rounded,
                          ),
                        if (state.isBinbinActive && state.isCoffeeActive)
                          const SizedBox(height: 6),
                        if (state.isCoffeeActive)
                          _PowerUpTimerBar(
                            label: GameConstants.powerupCoffeeLabel,
                            remainingSeconds: state.coffeeRemaining,
                            progress: state.coffeeProgress,
                            barColor: const Color(0xFFF59E0B),
                            assetPath: game.assetRegistry
                                .getMeta(GameConstants.uiIconCoffeeKey)
                                ?.path,
                            fallbackIcon: Icons.coffee_rounded,
                          ),
                      ],
                    ),
                  ),
                ],

                const Spacer(),

                // Compact active missions preview at run start (placed above bottom bar to avoid banner overlap)
                if (state.showStartMissions &&
                    state.activeMissions.isNotEmpty) ...[
                  IgnorePointer(
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: Container(
                        constraints: const BoxConstraints(maxWidth: 260),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 8,
                        ),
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
                  ),
                  const SizedBox(height: 8),
                ],

                // Bottom row: BinBin inventory trigger + debug shortcuts
                if (state.isPlaying)
                  Row(
                    children: [
                      _BinbinInventoryButton(
                        count: state.binbinInventory,
                        isActive: state.isBinbinActive,
                        assetPath: game.assetRegistry
                            .getMeta(GameConstants.uiIconBinbinKey)
                            ?.path,
                        onPressed: game.activateBinbin,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: IgnorePointer(
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 6,
                            ),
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
                        _DebugChip(
                          label: GameConstants.debugSkipZoneLabel,
                          onPressed: game.debugSkipToNextZone,
                        ),
                        const SizedBox(width: 4),
                        _DebugChip(
                          label: GameConstants.debugPowerupsLabel,
                          onPressed: game.debugActivateAllPowerUps,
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
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      decoration: BoxDecoration(
        color: const Color(0x990F172A),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: accentColor?.withValues(alpha: 0.75) ?? const Color(0x44FFFFFF),
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            style: const TextStyle(
              color: Color(0xFF94A3B8),
              fontSize: 9,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.6,
            ),
          ),
          const SizedBox(height: 1),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: const Color(0xFFFFFFFF),
              fontSize: compactValue ? 12 : 14,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }
}

class _IconStatBadge extends StatelessWidget {
  const _IconStatBadge({
    required this.assetPath,
    required this.fallbackIcon,
    required this.label,
    required this.value,
    required this.iconColor,
  });

  final String? assetPath;
  final IconData fallbackIcon;
  final String label;
  final String value;
  final Color iconColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      decoration: BoxDecoration(
        color: const Color(0x990F172A),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: iconColor.withValues(alpha: 0.65)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _AssetIcon(
            assetPath: assetPath,
            fallbackIcon: fallbackIcon,
            color: iconColor,
            size: 18,
          ),
          const SizedBox(width: 4),
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                label,
                style: const TextStyle(
                  color: Color(0xFF94A3B8),
                  fontSize: 9,
                  fontWeight: FontWeight.w700,
                ),
              ),
              Text(
                value,
                style: const TextStyle(
                  color: Color(0xFFFFFFFF),
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _PauseButton extends StatelessWidget {
  const _PauseButton({
    required this.assetPath,
    required this.onPressed,
  });

  final String? assetPath;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: const Color(0xB30F172A),
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        onTap: onPressed,
        borderRadius: BorderRadius.circular(10),
        child: Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: const Color(0x66FFFFFF)),
          ),
          child: _AssetIcon(
            assetPath: assetPath,
            fallbackIcon: Icons.pause_rounded,
            color: const Color(0xFFFFFFFF),
            size: 22,
          ),
        ),
      ),
    );
  }
}

class _PowerUpTimerBar extends StatelessWidget {
  const _PowerUpTimerBar({
    required this.label,
    required this.remainingSeconds,
    required this.progress,
    required this.barColor,
    required this.assetPath,
    required this.fallbackIcon,
  });

  final String label;
  final double remainingSeconds;
  final double progress;
  final Color barColor;
  final String? assetPath;
  final IconData fallbackIcon;

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(maxWidth: 230),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: const Color(0xCC0F172A),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: barColor.withValues(alpha: 0.85)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _AssetIcon(
            assetPath: assetPath,
            fallbackIcon: fallbackIcon,
            color: barColor,
            size: 20,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      label,
                      style: const TextStyle(
                        color: Color(0xFFFFFFFF),
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      '${remainingSeconds.toStringAsFixed(1)}s',
                      style: TextStyle(
                        color: barColor,
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: LinearProgressIndicator(
                    value: progress,
                    minHeight: 6,
                    backgroundColor: const Color(0xFF1E293B),
                    valueColor: AlwaysStoppedAnimation<Color>(barColor),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _BinbinInventoryButton extends StatelessWidget {
  const _BinbinInventoryButton({
    required this.count,
    required this.isActive,
    required this.assetPath,
    required this.onPressed,
  });

  final int count;
  final bool isActive;
  final String? assetPath;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final canUse = count > 0;
    return Material(
      color: isActive ? const Color(0xCC065F46) : const Color(0xCC0F172A),
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: canUse ? onPressed : null,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: isActive
                  ? const Color(0xFF34D399)
                  : (canUse
                      ? const Color(0xFF10B981)
                      : const Color(0xFF475569)),
              width: 1.4,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              _AssetIcon(
                assetPath: assetPath,
                fallbackIcon: Icons.electric_scooter_rounded,
                color: canUse
                    ? const Color(0xFF34D399)
                    : const Color(0xFF64748B),
                size: 20,
              ),
              const SizedBox(width: 5),
              Text(
                'x$count',
                style: TextStyle(
                  color: canUse
                      ? const Color(0xFFFFFFFF)
                      : const Color(0xFF94A3B8),
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DebugChip extends StatelessWidget {
  const _DebugChip({
    required this.label,
    required this.onPressed,
  });

  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return ElevatedButton(
      onPressed: onPressed,
      style: ElevatedButton.styleFrom(
        backgroundColor: const Color(0xCC0F172A),
        foregroundColor: const Color(0xFF38BDF8),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        minimumSize: Size.zero,
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        side: const BorderSide(color: Color(0xFF38BDF8), width: 1),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
        ),
      ),
      child: Text(
        label,
        style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w700),
      ),
    );
  }
}

class _AssetIcon extends StatelessWidget {
  const _AssetIcon({
    required this.assetPath,
    required this.fallbackIcon,
    required this.color,
    required this.size,
  });

  final String? assetPath;
  final IconData fallbackIcon;
  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) {
    if (assetPath != null) {
      return Image.asset(
        assetPath!,
        width: size,
        height: size,
        fit: BoxFit.contain,
        errorBuilder: (_, _, _) => Icon(fallbackIcon, color: color, size: size),
      );
    }
    return Icon(fallbackIcon, color: color, size: size);
  }
}
