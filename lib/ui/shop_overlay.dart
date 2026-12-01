import 'package:flutter/material.dart';

import '../core/game.dart';
import '../core/game_state.dart';
import '../data/character_defs.dart';
import '../shared/constants.dart';

/// Campus Shop overlay where players spend collected Club Logos on BinBin
/// stock, permanent BinBin/21co duration upgrades (Lv 1 -> 5), and characters.
class ShopOverlay extends StatelessWidget {
  const ShopOverlay({
    super.key,
    required this.game,
  });

  final DavutpasaRunGame game;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: const Color(0xCC0B1120),
      child: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(vertical: 20),
            child: AnimatedBuilder(
              animation: game.gameState,
              builder: (context, _) {
                final state = game.gameState;
                final shopIconPath =
                    game.assetRegistry.getMeta(GameConstants.uiShopIconKey)?.path;
                return Container(
                  constraints: const BoxConstraints(maxWidth: 420),
                  margin: const EdgeInsets.symmetric(horizontal: 18),
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: const Color(0xFF1E293B),
                    borderRadius: BorderRadius.circular(22),
                    border: Border.all(
                      color: const Color(0xFF334155),
                      width: 1.5,
                    ),
                    boxShadow: const [
                      BoxShadow(
                        color: Color(0x99000000),
                        blurRadius: 28,
                        offset: Offset(0, 14),
                      ),
                    ],
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _ShopHeader(
                        walletLogos: state.walletLogos,
                        shopIconPath: shopIconPath,
                      ),
                      const SizedBox(height: 16),
                      const _SectionTitle(GameConstants.shopUpgradesSectionTitle),
                      const SizedBox(height: 8),

                      // +1 BinBin Stock
                      _ShopItemCard(
                        icon: Icons.electric_scooter_rounded,
                        iconColor: const Color(0xFF10B981),
                        title: GameConstants.shopBinbinPackTitle,
                        subtitle: 'Mevcut stok: ${state.binbinInventory}',
                        actionLabel:
                            '${GameConstants.shopBinbinStockPrice} Logo',
                        enabled: state.walletLogos >=
                            GameConstants.shopBinbinStockPrice,
                        onPressed: game.buyBinbinStock,
                      ),
                      const SizedBox(height: 10),

                      // BinBin Duration Upgrade (Lv 1 -> 5)
                      _UpgradeItemCard(
                        icon: Icons.shield_rounded,
                        iconColor: const Color(0xFF34D399),
                        title: GameConstants.shopBinbinUpgradeTitle,
                        level: state.binbinUpgradeLevel,
                        currentSeconds: state.binbinEffectiveDuration,
                        nextSeconds: state.binbinEffectiveDuration +
                            GameConstants.binbinUpgradeSecondsPerLevel,
                        price: state
                            .upgradePriceForLevel(state.binbinUpgradeLevel),
                        walletLogos: state.walletLogos,
                        onUpgrade: game.upgradeBinbinDuration,
                      ),
                      const SizedBox(height: 10),

                      // 21co Coffee Duration Upgrade (Lv 1 -> 5)
                      _UpgradeItemCard(
                        icon: Icons.coffee_rounded,
                        iconColor: const Color(0xFFF59E0B),
                        title: GameConstants.shopCoffeeUpgradeTitle,
                        level: state.coffeeUpgradeLevel,
                        currentSeconds: state.coffeeEffectiveDuration,
                        nextSeconds: state.coffeeEffectiveDuration +
                            GameConstants.coffeeUpgradeSecondsPerLevel,
                        price: state
                            .upgradePriceForLevel(state.coffeeUpgradeLevel),
                        walletLogos: state.walletLogos,
                        onUpgrade: game.upgradeCoffeeDuration,
                      ),
                      const SizedBox(height: 16),
                      const _SectionTitle(GameConstants.shopCharactersSectionTitle),
                      const SizedBox(height: 8),

                      for (final character in CharacterDefs.all) ...[
                        _CharacterShopCard(
                          character: character,
                          state: state,
                          portraitPath: game.assetRegistry
                              .getMeta(character.portraitKey)
                              ?.path,
                          onUnlock: () => game.unlockCharacter(character.id),
                        ),
                        const SizedBox(height: 8),
                      ],
                      const SizedBox(height: 10),
                      ElevatedButton(
                        onPressed: game.closeShop,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF2563EB),
                          foregroundColor: const Color(0xFFFFFFFF),
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        child: const Text(
                          GameConstants.characterBackButton,
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

class _ShopHeader extends StatelessWidget {
  const _ShopHeader({
    required this.walletLogos,
    required this.shopIconPath,
  });

  final int walletLogos;
  final String? shopIconPath;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        if (shopIconPath != null)
          Image.asset(
            shopIconPath!,
            width: 30,
            height: 30,
            errorBuilder: (_, _, _) => const Icon(
              Icons.storefront_rounded,
              color: Color(0xFFFBBF24),
              size: 28,
            ),
          )
        else
          const Icon(
            Icons.storefront_rounded,
            color: Color(0xFFFBBF24),
            size: 28,
          ),
        const SizedBox(width: 10),
        const Expanded(
          child: Text(
            GameConstants.shopTitle,
            style: TextStyle(
              color: Colors.white,
              fontSize: 22,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            color: const Color(0xFF0F172A),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: const Color(0x88FBBF24)),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.stars_rounded,
                color: Color(0xFFFBBF24),
                size: 16,
              ),
              const SizedBox(width: 5),
              Text(
                '$walletLogos',
                style: const TextStyle(
                  color: Color(0xFFFBBF24),
                  fontSize: 14,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.title);

  final String title;

  @override
  Widget build(BuildContext context) {
    return Text(
      title,
      style: const TextStyle(
        color: Color(0xFF38BDF8),
        fontSize: 12,
        fontWeight: FontWeight.w800,
        letterSpacing: 0.4,
      ),
    );
  }
}

class _ShopItemCard extends StatelessWidget {
  const _ShopItemCard({
    required this.icon,
    required this.iconColor,
    required this.title,
    required this.subtitle,
    required this.actionLabel,
    required this.enabled,
    required this.onPressed,
  });

  final IconData icon;
  final Color iconColor;
  final String title;
  final String subtitle;
  final String actionLabel;
  final bool enabled;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFF0F172A),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFF334155)),
      ),
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: iconColor.withValues(alpha: 0.16),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, color: iconColor, size: 24),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: const TextStyle(
                    color: Color(0xFF94A3B8),
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
          ElevatedButton(
            onPressed: enabled ? onPressed : null,
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF059669),
              disabledBackgroundColor: const Color(0xFF334155),
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            child: Text(
              actionLabel,
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800),
            ),
          ),
        ],
      ),
    );
  }
}

class _UpgradeItemCard extends StatelessWidget {
  const _UpgradeItemCard({
    required this.icon,
    required this.iconColor,
    required this.title,
    required this.level,
    required this.currentSeconds,
    required this.nextSeconds,
    required this.price,
    required this.walletLogos,
    required this.onUpgrade,
  });

  final IconData icon;
  final Color iconColor;
  final String title;
  final int level;
  final double currentSeconds;
  final double nextSeconds;
  final int price;
  final int walletLogos;
  final VoidCallback onUpgrade;

  @override
  Widget build(BuildContext context) {
    final isMax = level >= GameConstants.shopMaxUpgradeLevel;
    final canAfford = !isMax && walletLogos >= price;
    final durationText = isMax
        ? '${currentSeconds.toStringAsFixed(1)} sn (Maksimum)'
        : '${currentSeconds.toStringAsFixed(1)} sn → ${nextSeconds.toStringAsFixed(1)} sn';

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFF0F172A),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFF334155)),
      ),
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: iconColor.withValues(alpha: 0.16),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, color: iconColor, size: 24),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '$title (Sv.$level/${GameConstants.shopMaxUpgradeLevel})',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  durationText,
                  style: const TextStyle(
                    color: Color(0xFF94A3B8),
                    fontSize: 11,
                  ),
                ),
                const SizedBox(height: 5),
                Row(
                  children: [
                    for (var i = 1; i <= GameConstants.shopMaxUpgradeLevel; i++)
                      Container(
                        width: 14,
                        height: 5,
                        margin: const EdgeInsets.only(right: 4),
                        decoration: BoxDecoration(
                          color: i <= level
                              ? iconColor
                              : const Color(0xFF334155),
                          borderRadius: BorderRadius.circular(3),
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
          if (isMax)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: const Color(0xFF1E3A8A),
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Text(
                GameConstants.shopMaxLevelBadge,
                style: TextStyle(
                  color: Color(0xFF93C5FD),
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                ),
              ),
            )
          else
            ElevatedButton(
              onPressed: canAfford ? onUpgrade : null,
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFFD97706),
                disabledBackgroundColor: const Color(0xFF334155),
                foregroundColor: Colors.white,
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              child: Text(
                '$price Logo',
                style:
                    const TextStyle(fontSize: 12, fontWeight: FontWeight.w800),
              ),
            ),
        ],
      ),
    );
  }
}

class _CharacterShopCard extends StatelessWidget {
  const _CharacterShopCard({
    required this.character,
    required this.state,
    required this.portraitPath,
    required this.onUnlock,
  });

  final CharacterDef character;
  final GameState state;
  final String? portraitPath;
  final VoidCallback onUnlock;

  @override
  Widget build(BuildContext context) {
    final unlocked = state.isCharacterUnlocked(character.id);
    final canAfford = !unlocked && state.walletLogos >= character.unlockCost;

    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: const Color(0xFF0F172A),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: unlocked ? const Color(0xFF334155) : const Color(0x66FBBF24),
        ),
      ),
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: Container(
              width: 44,
              height: 44,
              color: const Color(0xFF1E293B),
              child: portraitPath != null
                  ? Image.asset(
                      portraitPath!,
                      fit: BoxFit.cover,
                      errorBuilder: (_, _, _) => const Icon(
                        Icons.person_rounded,
                        color: Color(0xFF38BDF8),
                        size: 26,
                      ),
                    )
                  : const Icon(
                      Icons.person_rounded,
                      color: Color(0xFF38BDF8),
                      size: 26,
                    ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  character.name,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                Text(
                  character.roleTitle,
                  style: const TextStyle(
                    color: Color(0xFF94A3B8),
                    fontSize: 11,
                  ),
                ),
              ],
            ),
          ),
          if (unlocked)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: const Color(0xFF064E3B),
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Text(
                GameConstants.shopUnlockedBadge,
                style: TextStyle(
                  color: Color(0xFF6EE7B7),
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                ),
              ),
            )
          else
            ElevatedButton(
              onPressed: canAfford ? onUnlock : null,
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF2563EB),
                disabledBackgroundColor: const Color(0xFF334155),
                foregroundColor: Colors.white,
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              child: Text(
                '${character.unlockCost} Logo',
                style:
                    const TextStyle(fontSize: 12, fontWeight: FontWeight.w800),
              ),
            ),
        ],
      ),
    );
  }
}
