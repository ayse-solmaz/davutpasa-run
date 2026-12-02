import '../shared/constants.dart';

/// Static definition for a selectable YTU student character.
class CharacterDef {
  const CharacterDef({
    required this.id,
    required this.name,
    required this.roleTitle,
    this.unlockCost = 0,
  });

  /// Character key prefix in `assets/manifest.json` (`char_01`, `char_02`, `char_03`).
  final String id;

  /// Short Turkish display name shown on the character select screen.
  final String name;

  /// Short Turkish student role subtitle.
  final String roleTitle;

  /// Club Logo cost to unlock this character in the Campus Shop (0 = unlocked by default).
  final int unlockCost;

  bool get isFree => unlockCost <= 0;

  String get portraitKey => '${id}_portrait';
  String get defaultSpriteKey => '${id}_run_00';
  String get runAnimKey => '${id}_run';
  String get jumpAnimKey => '${id}_jump';
  String get slideAnimKey => '${id}_slide';
  String get hitAnimKey => '${id}_hit';
  String get binbinAnimKey => '${id}_binbin';

  /// All 5 required animation keys for this character in `assets/manifest.json`.
  List<String> get allAnimationKeys => [
        runAnimKey,
        jumpAnimKey,
        slideAnimKey,
        hitAnimKey,
        binbinAnimKey,
      ];
}

/// Catalog of the 3 selectable Davutpasa student characters.
abstract final class CharacterDefs {
  static const CharacterDef engineer = CharacterDef(
    id: 'char_01',
    name: 'Yazılımcı',
    roleTitle: 'SKY LAB Geliştiricisi',
  );

  static const CharacterDef explorer = CharacterDef(
    id: 'char_02',
    name: 'Kampüs Gezgini',
    roleTitle: 'Orta Bahçe Müdavimi',
    unlockCost: GameConstants.char02UnlockPrice,
  );

  static const CharacterDef scholar = CharacterDef(
    id: 'char_03',
    name: 'Kütüphane Kurdu',
    roleTitle: 'Vize Haftası Şampiyonu',
    unlockCost: GameConstants.char03UnlockPrice,
  );

  static const CharacterDef designer = CharacterDef(
    id: 'char_04',
    name: 'Tasarımcı',
    roleTitle: 'Taş Bina Atölyesi',
    unlockCost: GameConstants.char04UnlockPrice,
  );

  static const CharacterDef nightOwl = CharacterDef(
    id: 'char_05',
    name: 'Gece Kuşu',
    roleTitle: '21co Kahve Müdavimi',
    unlockCost: GameConstants.char05UnlockPrice,
  );

  static const List<CharacterDef> all = [
    engineer,
    explorer,
    scholar,
    designer,
    nightOwl,
  ];

  static const String defaultId = 'char_01';

  /// Looks up a [CharacterDef] by [id], falling back to [engineer].
  static CharacterDef byId(String id) {
    for (final def in all) {
      if (def.id == id) {
        return def;
      }
    }
    return engineer;
  }
}
