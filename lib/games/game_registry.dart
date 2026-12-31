import '../hub_sdk/hub_sdk.dart';
import 'barrel_pop/barrel_pop_module.dart';
import 'carry_on_packer/carry_on_packer_module.dart';
import 'croc_dentist/croc_dentist_module.dart';
import 'inflight_tycoon/inflight_tycoon_module.dart';
import 'metro_link/metro_link_module.dart';
import 'mole_blitz/mole_blitz_module.dart';
import 'neon_rhythm/neon_rhythm_module.dart';
import 'pocket_picross/pocket_picross_module.dart';
import 'sky_glider/sky_glider_module.dart';
import 'sky_sudoku/sky_sudoku_module.dart';
import 'stamp_rush/stamp_rush_module.dart';
import 'tap_hoops/tap_hoops_module.dart';
import 'top_racer/top_racer_module.dart';
import 'yacht_dice/yacht_dice_module.dart';

/// Central mini-game library registry for Passport Arcade.
///
/// To expand the library with a new travel mini-game:
/// 1. Implement [MiniGameModule] inside `lib/games/<game_id>/`.
/// 2. Add one `const YourGameModule()` entry to [modules] below.
///
/// The Hub library shelf, genre filters, offline high-score tracker,
/// mid-game save slots, and Travel Passport stamps wire up automatically.
class GameRegistry {
  static const List<MiniGameModule> modules = <MiniGameModule>[
    SkyGliderModule(),
    CarryOnPackerModule(),
    StampRushModule(),
    MetroLinkModule(),
    InFlightTycoonModule(),
    YachtDiceModule(),
    NeonRhythmModule(),
    SkySudokuModule(),
    PocketPicrossModule(),
    TapHoopsModule(),
    TopRacerModule(),
    MoleBlitzModule(),
    CrocDentistModule(),
    BarrelPopModule(),
  ];
}
