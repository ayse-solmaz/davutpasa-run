import 'package:flutter/material.dart';

/// Small building blocks used by the in-run HUD overlay.

/// Dark rounded badge showing a small caption over a bold value.
class StatBadge extends StatelessWidget {
  const StatBadge({
    super.key,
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

/// [StatBadge] variant with a leading asset icon.
class IconStatBadge extends StatelessWidget {
  const IconStatBadge({
    super.key,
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
          AssetIcon(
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

class HudPauseButton extends StatelessWidget {
  const HudPauseButton({
    super.key,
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
          child: AssetIcon(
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

/// Labeled countdown bar for an active power-up.
class PowerUpTimerBar extends StatelessWidget {
  const PowerUpTimerBar({
    super.key,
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
          AssetIcon(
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

/// Tappable BinBin scooter counter; disabled when the inventory is empty.
class BinbinInventoryButton extends StatelessWidget {
  const BinbinInventoryButton({
    super.key,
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
              AssetIcon(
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

/// Small outlined button for debug-only HUD shortcuts.
class DebugChip extends StatelessWidget {
  const DebugChip({
    super.key,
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

/// Square image asset that falls back to a Material icon when the path is
/// missing or the file cannot be loaded.
class AssetIcon extends StatelessWidget {
  const AssetIcon({
    super.key,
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
