import 'package:flutter/material.dart';

import '../core/game.dart';
import '../data/character_defs.dart';
import '../shared/constants.dart';

/// Character selection overlay showing all 3 YTU student portraits and names.
class CharacterSelectOverlay extends StatelessWidget {
  const CharacterSelectOverlay({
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
                final selectedId = game.gameState.selectedCharacterId;
                return Container(
                  constraints: const BoxConstraints(maxWidth: 380),
                  margin: const EdgeInsets.symmetric(horizontal: 20),
                  padding: const EdgeInsets.all(22),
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
                      const Text(
                        GameConstants.characterSelectTitle,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: Color(0xFFFFFFFF),
                          fontSize: 24,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 16),
                      for (final character in CharacterDefs.all) ...[
                        _CharacterCard(
                          character: character,
                          portraitPath: game.assetRegistry
                              .getMeta(character.portraitKey)
                              ?.path,
                          isSelected: character.id == selectedId,
                          isUnlocked:
                              game.gameState.isCharacterUnlocked(character.id),
                          canAffordUnlock: game.gameState.walletLogos >=
                              character.unlockCost,
                          onTap: () {
                            if (game.gameState
                                .isCharacterUnlocked(character.id)) {
                              game.selectCharacter(character.id);
                            } else if (game.gameState.walletLogos >=
                                character.unlockCost) {
                              game.unlockCharacter(character.id);
                              game.selectCharacter(character.id);
                            }
                          },
                        ),
                        const SizedBox(height: 10),
                      ],
                      const SizedBox(height: 8),
                      ElevatedButton(
                        onPressed: game.closeCharacterSelect,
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

class _CharacterCard extends StatelessWidget {
  const _CharacterCard({
    required this.character,
    required this.portraitPath,
    required this.isSelected,
    required this.isUnlocked,
    required this.canAffordUnlock,
    required this.onTap,
  });

  final CharacterDef character;
  final String? portraitPath;
  final bool isSelected;
  final bool isUnlocked;
  final bool canAffordUnlock;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: isSelected ? const Color(0xFF172554) : const Color(0xFF0F172A),
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: isSelected
                  ? const Color(0xFF38BDF8)
                  : const Color(0xFF334155),
              width: isSelected ? 2.0 : 1.0,
            ),
          ),
          child: Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: Container(
                  width: 64,
                  height: 64,
                  color: const Color(0xFF1E293B),
                  child: portraitPath != null
                      ? Image.asset(
                          portraitPath!,
                          fit: BoxFit.cover,
                          errorBuilder: (_, _, _) => const Icon(
                            Icons.person_rounded,
                            color: Color(0xFF38BDF8),
                            size: 36,
                          ),
                        )
                      : const Icon(
                          Icons.person_rounded,
                          color: Color(0xFF38BDF8),
                          size: 36,
                        ),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      character.name,
                      style: const TextStyle(
                        color: Color(0xFFFFFFFF),
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      character.roleTitle,
                      style: const TextStyle(
                        color: Color(0xFF94A3B8),
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
              if (isSelected)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFF0284C7),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Text(
                    GameConstants.characterSelectedBadge,
                    style: TextStyle(
                      color: Color(0xFFFFFFFF),
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                )
              else if (!isUnlocked)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: canAffordUnlock
                        ? const Color(0xFFD97706)
                        : const Color(0xFF334155),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.lock_rounded,
                        color: Colors.white,
                        size: 12,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        '${character.unlockCost}',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
