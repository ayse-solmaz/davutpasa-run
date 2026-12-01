import 'package:flutter/material.dart';

import '../core/game.dart';

/// Slim non-blocking strip displayed right below the top HUD bar for 1.2s
/// on run start and zone transitions so the road ahead stays unobstructed.
class ZoneBannerOverlay extends StatelessWidget {
  const ZoneBannerOverlay({
    super.key,
    required this.game,
  });

  final DavutpasaRunGame game;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: SafeArea(
        child: AnimatedBuilder(
          animation: game.gameState,
          builder: (context, _) {
            final state = game.gameState;
            if (!state.isPlaying || !state.isBannerVisible) {
              return const SizedBox.shrink();
            }

            return Align(
              alignment: Alignment.topCenter,
              child: Padding(
                padding: const EdgeInsets.only(top: 56, left: 20, right: 20),
                child: Opacity(
                  opacity: state.bannerOpacity,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xCC0F172A),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: state.currentZoneAccent,
                        width: 1.2,
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 8,
                          height: 8,
                          decoration: BoxDecoration(
                            color: state.currentZoneAccent,
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Flexible(
                          child: Text(
                            '${state.bannerTitle} • ${state.bannerSubtitle}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Color(0xFFFFFFFF),
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 0.2,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}
