import 'package:flutter/material.dart';

/// Centralized game constants for Davutpasa Run.
/// No magic numbers should be scattered across game logic.
abstract final class GameConstants {
  // Asset manifest & design reference canvas dimensions
  static const String assetManifestPath = 'assets/manifest.json';
  static const double spriteRefCanvasSmall = 256.0;
  static const double spriteRefCanvasLarge = 512.0;
  static const double playerSpriteBaseSize = 152.0;
  static const double vehicleSpriteBaseSize = 168.0;
  static const double envStandardSpriteBaseSize = 116.0;
  static const double envLowSpriteBaseSize = 92.0;
  static const double envTallSpriteBaseWidth = 110.0;
  static const double envTallSpriteBaseHeight = 220.0;
  static const double collectibleSpriteBaseSize = 68.0;
  static const double collectibleVisualScaleBoost = 1.3;
  static const double manifestWorldScaleFactor = 0.45;
  static const double highBlockMinVisualHeightRatio = 1.5;

  // Telegraph & particle visual constants (Stage 1)
  static const double telegraphLengthZ = 7.5;
  static const double telegraphFadeStartZ = 115.0;
  static const double telegraphFullVisibleZ = 30.0;
  static const int maxPooledParticles = 64;
  static const double playerLaneTiltMaxRadians = 0.16;
  static const double playerJumpApexHeight =
      (jumpVelocity * jumpVelocity) / (2.0 * gravity);

  // Player animation keys from assets/manifest.json
  static const String playerAnimRunKey = 'char_01_run';
  static const String playerAnimJumpKey = 'char_01_jump';
  static const String playerAnimSlideKey = 'char_01_slide';
  static const String playerAnimHitKey = 'char_01_hit';
  static const String playerAnimBinbinKey = 'char_01_binbin';

  // Collectible & UI sprite keys from assets/manifest.json
  static const String collectibleLogoKey = 'col_club_logo';
  static const String collectibleBinbinKey = 'col_binbin';
  static const String collectibleCoffeeKey = 'col_21co';
  static const String uiBtnPauseKey = 'ui_btn_pause';
  static const String uiBtnPlayKey = 'ui_btn_play';
  static const String uiIconLogoKey = 'ui_icon_logo';
  static const String uiIconBinbinKey = 'ui_icon_binbin';
  static const String uiIconCoffeeKey = 'ui_icon_21co';
  static const String uiIconMissionKey = 'ui_icon_mission';
  static const String uiShopIconKey = 'ui_shop_icon';

  // Perspective projection constants
  static const double focal = 18.0;
  static const double horizonYRatio = 0.28;
  static const double groundYRatio = 0.84;
  static const double defaultHorizonY = 220.0;
  static const double defaultGroundY = 680.0;
  static const double laneSpacing = 112.0;
  static const double maxLaneWidthFraction = 0.27;
  static const double minProjectionDenominator = 0.001;

  // World depth bounds (in world Z units; 1 unit = 1 meter)
  static const double playerZ = 0.0;
  static const double spawnZ = 140.0;
  static const double despawnZ = -12.0;
  static const double roadHorizonZ = 155.0;

  // Lane configuration (-1: left, 0: center, 1: right)
  static const int minLane = -1;
  static const int centerLane = 0;
  static const int maxLane = 1;
  static const int laneCount = 3;
  static const double laneSwitchDuration = 0.14;

  // Player logical physics & collision dimensions (independent of sprite size)
  static const double playerWidth = 64.0;
  static const double playerStandHeight = 112.0;
  static const double playerSlideHeight = 48.0;
  static const double playerDepth = 2.4;
  static const double jumpVelocity = 760.0;
  static const double gravity = 2300.0;
  static const double fastFallVelocity = -1350.0;
  static const double slideDuration = 0.65;
  static const double estimatedJumpDuration = (2.0 * jumpVelocity) / gravity;

  // Speed & difficulty progression (units/sec)
  static const double baseSpeed = 28.0;
  static const double maxSpeed = 64.0;
  static const double speedIncreasePerMeter = 0.014;
  static const double scorePerMeter = 10.0;

  // Zone progression & loop scaling (Phase 2)
  static const double zoneLengthMeters = 400.0;
  static const double zoneLoopSpeedMultiplierStep = 0.12;
  static const double zonePaletteTransitionDuration = 1.6;
  static const double zoneBannerDuration = 1.2;
  static const double debugZoneSkipMeters = 400.0;

  // Moving vehicle approach speed balance (Phase 2)
  static const double vehicleRelativeSpeedFactor = 0.40;
  static const double maxVehicleEffectiveSpeed = 86.0;
  static const double vehicleExtraRowSpacingZ = 10.0;

  // Side environment decoration props (3-layer roadside depth, non-collidable)
  static const double sidePropLeftLane = -2.45;
  static const double sidePropRightLane = 2.45;
  static const double sidePropInnerLaneMin = 2.25;
  static const double sidePropInnerLaneMax = 2.60;
  static const double sidePropSpacingZ = 7.5;

  static const double sidePropMidLaneMin = 3.50;
  static const double sidePropMidLaneMax = 4.30;
  static const double sidePropMidSpacingZ = 10.0;

  static const double sidePropOuterLaneMin = 5.20;
  static const double sidePropOuterLaneMax = 6.20;
  static const double sidePropOuterSpacingZ = 15.5;
  static const double sidePropTasBinaOuterSpacingZ = 6.5;
  static const double sidePropLibraryOuterSpacingZ = 8.0;
  static const double sidePropFenceLane = 3.05;
  static const double sidePropFenceSpacingZ = 5.2;

  // Wide-viewport automatic extra outer prop bands (desktop/web landscape)
  static const double wideViewportExtraLayer1ThresholdLanes = 6.0;
  static const double wideViewportExtraLayer2ThresholdLanes = 9.0;
  static const double sidePropWideBand1Lane = 5.5;
  static const double sidePropWideBand2Lane = 7.2;

  static const double sidePropSpawnZ = 150.0;
  static const double sidePropDespawnZ = -10.0;

  // Outer ground depth bands & grass border constants (Faz A)
  static const double outerGrassBorderWidthLanes = 0.24;
  static const double outerGroundExtentLanes = 16.0;

  // Game feel & UI polish constants (Faz A)
  static const double hitShakeDuration = 0.34;
  static const double hitShakeIntensity = 12.0;
  static const double shieldBreakShakeDuration = 0.24;
  static const double shieldBreakShakeIntensity = 8.5;
  static const double missionToastDuration = 2.2;
  static const double resumeCountdownDuration = 1.5;
  static const double resumeCountdownStepDuration = 0.5;
  static const String missionCompletedToastTitle = 'Görev Tamamlandı! ✓';

  // Campus Shop, upgrades & character unlock constants (Faz B)
  static const int shopBinbinStockPrice = 60;
  static const int shopMaxUpgradeLevel = 5;
  static const int shopUpgradeBasePrice = 80;
  static const int shopUpgradePriceStep = 60;
  static const double binbinUpgradeSecondsPerLevel = 1.5;
  static const double coffeeUpgradeSecondsPerLevel = 1.25;
  static const int char02UnlockPrice = 200;
  static const int char03UnlockPrice = 400;
  static const int char04UnlockPrice = 600;
  static const int char05UnlockPrice = 800;

  // Stumble (side-graze forgiveness) constants (Faz B)
  static const double stumbleRecoverySeconds = 6.0;
  static const double stumbleWarningFlashSeconds = 1.4;
  static const double stumbleShakeDuration = 0.22;
  static const double stumbleShakeIntensity = 7.5;

  // Campus dog chaser: purely visual pursuer shown at run start and during
  // the stumble recovery window. Negative z is behind the player (toward the
  // camera); the screen bottom sits near z = -4.
  static const double chaserIntroSeconds = 4.0;
  static const double chaserNearZ = -1.0;
  static const double chaserExitZ = -6.0;
  static const double chaserCatchZ = -0.3;
  static const double chaserCatchJumpHeight = 40.0;
  static const double chaserLaneFollowRate = 6.0;
  static const double chaserSpriteBaseSize = 190.0;
  static const double chaserRunFps = 10.0;
  static const String chaserCaughtText = 'Kampüs köpeği yakaladı!';

  // Shop & Stumble Turkish UI strings
  static const String menuShopButton = 'Kampüs Mağazası';
  static const String shopTitle = 'Kampüs Mağazası';
  static const String shopBinbinPackTitle = '+1 BinBin Stoğu';
  static const String shopBinbinUpgradeTitle = 'BinBin Kalkan Süresi';
  static const String shopCoffeeUpgradeTitle = '21co Kahve Süresi';
  static const String shopCharactersSectionTitle = 'Karakterler';
  static const String shopUpgradesSectionTitle = 'Güçlendirmeler & Stok';
  static const String shopBuyLabel = 'Satın Al';
  static const String shopUpgradeLabel = 'Yükselt';
  static const String shopUnlockLabel = 'Kilidi Aç';
  static const String shopUnlockedBadge = 'Açık';
  static const String shopMaxLevelBadge = 'MAKS';
  static const String characterLockedBadge = 'Kilitli';

  // Depth fog, spawn fade-in, sidewalk & parallax constants (Stage 2)
  static const double fogStartZ = 42.0;
  static const double fogEndZ = 148.0;
  static const double maxEntityFogFactor = 0.72;

  // Pre-rendered contact shadow stamped under roadside decor and the
  // sidewalk crowd (cheaper than a gradient shader per prop per frame).
  static const int decorShadowTextureSize = 64;
  // Decor shadows narrower than this (in screen px) are skipped: far props
  // are fogged and a 2 px faint dot is not visible.
  static const double decorShadowMinDiameter = 3.0;
  static const double spawnFadeStartZ = 148.0;
  static const double spawnFadeFullZ = 112.0;
  static const double sidewalkWidthLanes = 1.15;
  static const double curbWidthLanes = 0.10;
  static const double skylineHeightRatio = 0.14;

  // Ambient sidewalk student crowd constants (Stage 3, pooled & non-collidable)
  static const double ambientCrowdDensity = 1.0;
  static const int maxAmbientCrowdCount = 42;
  static const double ambientCrowdAnimFps = 4.0;
  static const double ambientCrowdBaseSpacingZ = 14.0;
  static const double ambientCrowdSpriteWidth = 64.0;
  static const double ambientCrowdSpriteHeight = 112.0;

  // Collectibles & Power-ups balance constants (Phase 3)
  static const int clubLogoBaseScore = 25;
  static const int clubLogoLineMinCount = 3;
  static const int clubLogoLineMaxCount = 5;
  static const double clubLogoSpacingZ = 3.8;
  static const int clubLogoArcCount = 5;
  static const double clubLogoArcPeakHeight = 102.0;
  static const double clubLogoSpawnChance = 0.70;
  static const double clubLogoJumpArcChance = 0.40;
  static const double binbinMapSpawnChance = 0.08;
  static const double coffeeMapSpawnChance = 0.10;
  static const double collectiblePickupDepth = 3.2;
  static const double collectiblePickupLaneThreshold = 0.52;
  static const double collectiblePickupHeightTolerance = 62.0;

  static const int binbinStartingInventory = 1;
  static const double binbinDurationSeconds = 10.0;
  static const double binbinActivationInvulnerabilitySeconds = 0.8;
  static const double binbinPostBreakInvulnerabilitySeconds = 1.0;

  static const double coffeeDurationSeconds = 7.0;
  static const double coffeeSpeedMultiplier = 1.28;
  static const int coffeeScoreMultiplier = 2;

  // Missions & progression constants (Phase 3)
  static const int activeMissionCount = 3;
  static const int initialPermanentMultiplier = 1;
  static const double startMissionPanelDuration = 3.5;

  // Spawner & fairness constants
  static const double initialSpawnDelayZ = 42.0;
  static const double minRowSpacingZ = 22.0;
  static const double maxRowSpacingZ = 34.0;
  static const double reactionBufferSeconds = 0.28;
  static const double actionComboBufferSeconds = 0.34;
  static const double twoObstacleRowChance = 0.55;
  static const double threeObstacleRowChance = 0.20;
  static const double zoneSpecificObstacleChance = 0.72;

  // Parked bus chains with walkable roofs and ramps (Subway Surfers trains).
  // Roofs are taller than the jump apex, so the only way up is a ramp or a
  // hop from another roof.
  static const double parkedBusDepth = 8.4;
  static const double parkedBusCouplingGapZ = 1.2;
  static const double parkedBusRampDepth = 7.0;
  static const int parkedBusChainMinCount = 2;
  static const int parkedBusChainMaxCount = 4;
  static const double parkedBusChainChance = 0.24;
  static const double parkedBusRampChance = 0.7;
  static const int maxParkedBusLanes = 2;
  static const double parkedBusMinClearanceZ = 12.0;
  static const double parkedBusRoofLogoChance = 0.75;
  static const double parkedBusHalfWidthLanes = 0.40;

  // Walking on roofs and ramps.
  static const double walkableLaneThreshold = 0.5;
  // Roof support reaches a little past each bus end so the coupling gap
  // between two parked buses does not drop the player.
  static const double walkableEdgeToleranceZ = 0.7;
  static const double surfaceStepUpTolerance = 6.0;
  static const double roofLandingTolerance = 30.0;

  // Collision thresholds (logical coordinates)
  static const double collisionLaneThreshold = 0.42;
  static const double sideGrazeFrontRatio = 0.35;
  static const double jumpClearanceForgiveness = 8.0;

  // Touch / swipe input thresholds
  static const double minSwipeDistance = 28.0;
  static const double swipeAxisBias = 1.15;

  // Ground visual & tile constants
  static const double groundStripeIntervalZ = 8.0;
  static const double groundStripeLengthZ = 3.2;
  static const double groundTileDepthZ = 16.0;
  static const double groundTileTintAlpha = 0.18;
  static const double roadHalfWidthLanes = 1.65;
  static const double shoulderWidthLanes = 0.35;

  // Default fallback placeholder visual colors
  static const Color skyTopColor = Color(0xFF1A2A4A);
  static const Color skyBottomColor = Color(0xFF4A78A8);
  static const Color grassColor = Color(0xFF2D5A3C);
  static const Color roadColor = Color(0xFF3A3F4B);
  static const Color shoulderColor = Color(0xFF565E6E);
  static const Color laneLineColor = Color(0xFFDCE2EC);
  static const Color playerColor = Color(0xFF2563EB);
  static const Color playerSlideColor = Color(0xFF1D4ED8);
  static const Color playerBinbinColor = Color(0xFF10B981);
  static const Color playerBorderColor = Color(0xFFDBEAFE);

  // User-facing Turkish strings
  static const String appTitle = 'Davutpaşa Run';
  static const String appSubtitle = 'YTÜ Kampüs Koşusu';
  static const String menuPlayButton = 'Oyna';
  static const String menuCharacterSelectButton = 'Karakter Seç';
  static const String menuSoundOn = 'Ses: Açık';
  static const String menuSoundOff = 'Ses: Kapalı';
  static const String menuMainMenuButton = 'Ana Menü';
  static const String characterSelectTitle = 'Karakter Seçimi';
  static const String characterSelectedBadge = 'Seçili';
  static const String characterBackButton = 'Geri';
  static const String playerLabel = 'Öğrenci';
  static const String hudScoreLabel = 'SKOR';
  static const String hudDistanceLabel = 'MESAFE';
  static const String hudZoneLabel = 'BÖLGE';
  static const String hudMultiplierLabel = 'ÇARPAN';
  static const String hudLogoLabel = 'LOGO';
  static const String hudBinbinLabel = 'BinBin';
  static const String hudControlsHint =
      'Kaydır / A-D • W/↑ Zıpla • S/↓ Kay • Çift Tık / Space: BinBin';
  static const String debugSkipZoneLabel = '+400m';
  static const String debugPowerupsLabel = 'Güç Test';
  static const String powerupBinbinLabel = 'BinBin Kalkan';
  static const String powerupCoffeeLabel = '21co Kahve (2x)';
  static const String pauseTitle = 'Oyun Duraklatıldı';
  static const String pauseResume = 'Devam Et';
  static const String pauseRestart = 'Yeniden Başla';
  static const String missionsTitle = 'Aktif Görevler';
  static const String gameOverTitle = 'Oyun Bitti';
  static const String gameOverScoreLabel = 'Toplam Skor';
  static const String gameOverHighScoreLabel = 'Rekor';
  static const String gameOverDistanceLabel = 'Kat Edilen Mesafe';
  static const String gameOverZoneLabel = 'Ulaşılan Bölge';
  static const String gameOverLogosLabel = 'Toplanan Logo';
  static const String gameOverWalletLabel = 'Toplam Cüzdan';
  static const String gameOverNewMultiplierPrefix = 'Yeni Kalıcı Çarpan';
  static const String gameOverPlayAgain = 'Tekrar Oyna';
  static const String zoneLoopNoticePrefix = 'Tur';
  static const String zoneLoopSpeedUpSuffix = 'Hız Arttı!';
}
