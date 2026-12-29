import 'package:material_ui/material_ui.dart';

import 'game_host_bridge.dart';

/// Broad genre buckets used by the Hub library filter bar.
enum GameGenre {
  action('액션', Icons.flight_takeoff_rounded),
  puzzle('퍼즐', Icons.luggage_rounded),
  reflex('순발력', Icons.approval_rounded),
  strategy('전략', Icons.explore_rounded);

  const GameGenre(this.koreanLabel, this.icon);
  final String koreanLabel;
  final IconData icon;
}

/// Achievement ("Passport Stamp") declared by a mini-game module.
///
/// When a new game is registered in [GameRegistry], its stamps automatically
/// appear inside the player's Travel Passport tab.
class StampDefinition {
  const StampDefinition({
    required this.id,
    required this.title,
    required this.description,
    required this.cityCode,
    required this.icon,
    required this.inkColor,
  });

  /// Globally unique stamp ID, e.g. `sky_first_flight`.
  final String id;

  /// Korean display title shown on the stamp card.
  final String title;

  /// Requirement hint shown before and after unlocking.
  final String description;

  /// 3-letter airport/city code printed inside the passport ink stamp (e.g. ICN, NRT, CDG).
  final String cityCode;

  final IconData icon;
  final Color inkColor;
}

/// Declarative metadata for a plug-in mini-game cartridge in the Hub library.
class MiniGameMetadata {
  const MiniGameMetadata({
    required this.id,
    required this.title,
    required this.englishSubtitle,
    required this.tagline,
    required this.genre,
    required this.durationLabel,
    required this.oneHandFriendly,
    required this.accentColor,
    required this.secondaryColor,
    required this.coverAssetPath,
    required this.gateCode,
    required this.scoreUnit,
    required this.howToPlay,
    required this.stamps,
    this.version = '1.0.0',
  });

  final String id;
  final String title;
  final String englishSubtitle;
  final String tagline;
  final GameGenre genre;
  final String durationLabel;
  final bool oneHandFriendly;
  final Color accentColor;
  final Color secondaryColor;
  final String coverAssetPath;

  /// Aviation boarding-pass flair (e.g. "GATE A1").
  final String gateCode;

  /// Label appended to scores in the Hub (e.g. "m", "점").
  final String scoreUnit;

  /// Concise Korean bullet instructions shown in the How-to-Play sheet.
  final List<String> howToPlay;

  /// Passport stamps unlockable inside this game.
  final List<StampDefinition> stamps;

  final String version;
}

/// Core plug-in contract that every mini-game in the library implements.
///
/// Adding a new mini-game to Passport Arcade requires only:
/// 1. Implementing [MiniGameModule] inside `lib/games/<your_game>/`.
/// 2. Adding an instance to `GameRegistry.modules`.
abstract class MiniGameModule {
  const MiniGameModule();

  MiniGameMetadata get metadata;

  /// Builds the live interactive root widget for this mini-game.
  Widget buildGame(BuildContext context, GameHostBridge host);
}
