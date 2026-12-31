import 'package:flutter/foundation.dart';

import '../../hub_sdk/mini_game_module.dart';

/// Supported offline display languages for Passport Arcade & Monster Picross.
enum AppLanguage {
  ko(code: 'ko', nativeName: '한국어', shortLabel: 'KR'),
  en(code: 'en', nativeName: 'English', shortLabel: 'EN'),
  tl(code: 'tl', nativeName: 'Tagalog', shortLabel: 'TL');

  const AppLanguage({
    required this.code,
    required this.nativeName,
    required this.shortLabel,
  });

  final String code;
  final String nativeName;
  final String shortLabel;

  static AppLanguage fromCode(String? code) {
    for (final lang in values) {
      if (lang.code == code) return lang;
    }
    return AppLanguage.ko;
  }

  AppLanguage get next {
    return switch (this) {
      AppLanguage.ko => AppLanguage.en,
      AppLanguage.en => AppLanguage.tl,
      AppLanguage.tl => AppLanguage.ko,
    };
  }
}

/// Reactive offline 3-language localization service (Korean / English / Tagalog).
class AppL10n extends ValueNotifier<AppLanguage> {
  AppL10n._() : super(AppLanguage.ko);

  static final AppL10n instance = AppL10n._();

  AppLanguage get language => value;

  void setLanguage(AppLanguage lang) {
    if (value != lang) {
      value = lang;
    }
  }

  /// Picks the matching string for the currently selected language.
  static String t(String ko, String en, String tl) {
    return switch (instance.value) {
      AppLanguage.ko => ko,
      AppLanguage.en => en,
      AppLanguage.tl => tl,
    };
  }

  static String genreLabel(GameGenre genre) {
    return switch (genre) {
      GameGenre.action => t('액션', 'Action', 'Aksyon'),
      GameGenre.puzzle => t('퍼즐', 'Puzzle', 'Palaisipan'),
      GameGenre.reflex => t('순발력', 'Reflex', 'Bilis'),
      GameGenre.strategy => t('전략', 'Strategy', 'Estratehiya'),
    };
  }

  static String scoreUnit(MiniGameMetadata meta) {
    if (meta.scoreUnit == 'm') return 'm';
    return t('점', ' pts', ' pts');
  }

  static String durationLabel(MiniGameMetadata meta) {
    if (instance.value == AppLanguage.ko) return meta.durationLabel;
    final raw = meta.durationLabel;
    if (instance.value == AppLanguage.en) {
      return raw.replaceAll('분', ' min').replaceAll('초', ' sec');
    }
    return raw.replaceAll('분', ' min').replaceAll('초', ' seg');
  }

  static String gameTitle(MiniGameMetadata meta) {
    if (instance.value == AppLanguage.ko) return meta.title;
    final map = _gameTitles[meta.id];
    if (map == null) return meta.title;
    return instance.value == AppLanguage.en ? map.$1 : map.$2;
  }

  static String gameTagline(MiniGameMetadata meta) {
    if (instance.value == AppLanguage.ko) return meta.tagline;
    final map = _gameTaglines[meta.id];
    if (map == null) return meta.tagline;
    return instance.value == AppLanguage.en ? map.$1 : map.$2;
  }

  static List<String> gameHowToPlay(MiniGameMetadata meta) {
    if (instance.value == AppLanguage.ko) return meta.howToPlay;
    final map = _gameHowToPlay[meta.id];
    if (map == null) return meta.howToPlay;
    return instance.value == AppLanguage.en ? map.$1 : map.$2;
  }

  static String stampTitle(StampDefinition stamp) {
    if (instance.value == AppLanguage.ko) return stamp.title;
    final map = _stampTexts[stamp.id];
    if (map == null) return stamp.title;
    return instance.value == AppLanguage.en ? map.$1 : map.$3;
  }

  static String stampDesc(StampDefinition stamp) {
    if (instance.value == AppLanguage.ko) return stamp.description;
    final map = _stampTexts[stamp.id];
    if (map == null) return stamp.description;
    return instance.value == AppLanguage.en ? map.$2 : map.$4;
  }

  static String travelerRank(int unlockedStampCount) {
    if (unlockedStampCount >= 8) {
      return t('월드 노마드 캡틴', 'World Nomad Captain', 'Kapitan ng Mundo');
    }
    if (unlockedStampCount >= 5) {
      return t('퍼스트 클래스 여행자', 'First Class Traveler', 'First Class na Manlalakbay');
    }
    if (unlockedStampCount >= 2) {
      return t('단골 비즈니스 승객', 'Frequent Business Flyer', 'Regular na Pasahero');
    }
    if (unlockedStampCount >= 1) {
      return t('첫 여권 개시 여행자', 'First-Stamp Explorer', 'Bagong Manlalakbay');
    }
    return t('신규 탑승객', 'New Passenger', 'Bagong Pasahero');
  }

  static const Map<String, (String en, String tl)> _gameTitles = {
    'sky_glider': ('Sky Glider', 'Sky Glider'),
    'carry_on_packer': ('Carry-On Packer', 'Carry-On Packer'),
    'stamp_rush': ('Stamp Rush', 'Stamp Rush'),
    'metro_link': ('Metro Link', 'Metro Link'),
    'inflight_tycoon': ('In-Flight Diner', 'In-Flight Diner'),
    'yacht_dice': ('Sky Yacht Dice', 'Sky Yacht Dice'),
    'neon_rhythm': ('Neon Runway Beat', 'Neon Runway Beat'),
    'sky_sudoku': ('Sky Sudoku 60', 'Sky Sudoku 60'),
    'pocket_picross': ('Monster Picross', 'Monster Picross'),
    'tap_hoops': ('Sky Dunk Tap', 'Sky Dunk Tap'),
    'top_racer': ('Grand Prix Top Racer', 'Grand Prix Top Racer'),
    'mole_blitz': ('Mole Blitz 50', 'Mole Blitz 50'),
    'croc_dentist': ('Croc Dentist Roulette', 'Croc Dentist Roulette'),
    'barrel_pop': ('Pirate Barrel Pop', 'Pirate Barrel Pop'),
  };

  static const Map<String, (String en, String tl)> _gameTaglines = {
    'sky_glider': (
      'One-hand drag flight dodging storm clouds & balloons with slipstream combos',
      'Isang kamay na lipad iwas sa ulap at lobo na may slipstream combo',
    ),
    'carry_on_packer': (
      'Pack travel gear into an 8×8 carry-on suitcase & clear lines (auto-save)',
      'Ayusin ang gamit sa 8×8 maleta at linisin ang mga linya (auto-save)',
    ),
    'stamp_rush': (
      '60-second customs blitz: approve or hold boarding passes by live rules',
      '60-segundong customs blitz: aprubahan o i-hold ang boarding pass ayon sa tuntunin',
    ),
    'metro_link': (
      'Connect subway stations across 12 world cities without crossing lines',
      'Ikonekta ang mga istasyon ng tren sa 12 lungsod nang hindi nagtatagpo ang linya',
    ),
    'inflight_tycoon': (
      'Cook hot meals & serve drinks on a 60s flight; upgrade your sky galley',
      'Magluto at mag-serve ng pagkain sa 60s na biyahe; i-upgrade ang kusina',
    ),
    'yacht_dice': (
      'Classic 12-category Yacht Dice: Solo High Score or 1v1 Captain AI',
      'Klasikong 12-kategoryang Yacht Dice: Solo o 1v1 laban sa Captain AI',
    ),
    'neon_rhythm': (
      '4-lane offline rhythm game with 5 Google Flow Music tracks + 3 originals',
      '4-lane offline rhythm game na may 5 Google Flow Music + 3 orihinal na tugtog',
    ),
    'sky_sudoku': (
      '60 verified unique-solution Sudoku stages from Economy to First Class',
      '60 siguradong unique-solution na Sudoku mula Economy hanggang First Class',
    ),
    'pocket_picross': (
      'Solve nonogram clues to catch 50 full-color pixel pocket monsters + 8-bit BGM',
      'Lutasin ang nonogram para mahuli ang 50 makukulay na pixel monster + 8-bit BGM',
    ),
    'tap_hoops': (
      'One-hand tap basketball with clean SWISH fire streaks & shot-clock action',
      'Isang kamay na tap basketball na may SWISH fire combo at shot clock',
    ),
    'top_racer': (
      'Top-down 2D Grand Prix racing on Monaco, Suzuka & Monza with drift nitro',
      'Top-down 2D karera sa Monaco, Suzuka at Monza na may drift nitro boost',
    ),
    'mole_blitz': (
      'Whack-a-mole arcade with 50 stages across 5 worlds + 3-heart Endless Challenge',
      'Whack-a-mole arcade na may 50 stage sa 5 mundo + 3-pusong Endless Challenge',
    ),
    'croc_dentist': (
      'Press 14 alligator teeth avoiding the 1 sore tooth — Solo Cash-Out & 2–6P Party',
      'Pindutin ang 14 ngipin ng buwaya iwas sa 1 masakit — Solo Cash-Out at 2–6P Party',
    ),
    'barrel_pop': (
      'Stab swords into 16 barrel slots without launching the Pirate — Solo & 2–6P Party',
      'Itusok ang espada sa 16 butas nang hindi tumatalon ang Pirata — Solo at 2–6P Party',
    ),
  };

  static const Map<String, (List<String> en, List<String> tl)> _gameHowToPlay = {
    'sky_glider': (
      [
        'Drag left or right anywhere on screen with one hand to steer your glider.',
        'Graze close past storm clouds and balloons for Slipstream combos and shields.',
        'Climb higher to earn Jetstream Boost and beat your offline altitude record!',
      ],
      [
        'I-drag pakaliwa o pakanan kahit saan sa screen gamit ang isang kamay.',
        'Dumaan nang malapit sa ulap at lobo para sa Slipstream combo at shield.',
        'Lumipad nang mas mataas para sa Jetstream Boost at bagong rekord!',
      ],
    ),
    'carry_on_packer': (
      [
        'Drag or tap travel items from the bottom tray into the 8×8 carry-on grid.',
        'Fill any complete row or column to clear it and earn multi-line combos.',
        'Your suitcase auto-saves offline so you can resume anytime during travel.',
      ],
      [
        'I-drag o i-tap ang mga gamit sa ibaba papunta sa 8×8 na maleta.',
        'Punuin ang buong hilera o kolum para malinis ito at makakuha ng combo.',
        'Awtomatikong nase-save offline ang laro kaya puwedeng ituloy kahit kailan.',
      ],
    ),
    'stamp_rush': (
      [
        'Check the live customs rule card directly below the boarding pass.',
        'Swipe right / tap PASS to approve, or swipe left / tap HOLD to reject.',
        'Watch for the glowing NEW RULE alert—every 5-streak grants Fever & +2s!',
      ],
      [
        'Tingnan ang live na tuntunin sa customs sa ilalim mismo ng boarding pass.',
        'Mag-swipe pakanan / pindutin ang PASS, o pakaliwa / HOLD para tanggihan.',
        'Abangan ang umiilaw na NEW RULE alert—may Fever at +2s sa bawat 5 sunod!',
      ],
    ),
    'metro_link': (
      [
        'Drag between matching colored station circles to lay subway tracks.',
        'Tracks cannot overlap—fill 100% of the city grid for a Perfect Bonus.',
        'Clear all 12 world cities (Seoul to New York) with unlimited hints.',
      ],
      [
        'I-drag mula sa parehong kulay na istasyon para maglatag ng riles.',
        'Hindi puwedeng magpatong ang linya—punuin ang 100% grid para sa bonus.',
        'Tapusin ang 12 lungsod sa mundo gamit ang libreng hint kung kailangan.',
      ],
    ),
    'inflight_tycoon': (
      [
        'Tap Bibimbap, Steak, or Pasta to cook in the ovens, then tap ready dishes to serve.',
        'Tap Coffee or Juice to serve thirsty passengers immediately.',
        'Spend flight earnings between legs to upgrade ovens, seats, and tips!',
      ],
      [
        'Pindutin ang Bibimbap, Steak, o Pasta para magluto, saka i-tap pag luto na.',
        'I-tap ang Kape o Juice para agad mai-serve sa mga pasahero.',
        'Gamitin ang kita para i-upgrade ang oven, upuan, at tip ng pasahero!',
      ],
    ),
    'yacht_dice': (
      [
        'Roll 5 dice up to 3 times per turn; tap dice to Hold keepers.',
        'Score all 12 classic Yacht categories; 63+ on the upper half gives +35 bonus!',
        'Play Solo High Score or challenge the Captain AI offline anytime.',
      ],
      [
        'Ihagis ang 5 dice hanggang 3 beses bawat turno; i-tap para i-Hold.',
        'Punuin ang 12 kategorya; may +35 bonus kapag 63+ ang upper section!',
        'Maglaro nang Solo o hamunin ang Captain AI kahit offline.',
      ],
    ),
    'neon_rhythm': (
      [
        'Pick from 5 Google Flow Music tracks + 3 original offline tracks.',
        'Tap the 4 lanes when notes reach the golden judgment line (multi-touch ready).',
        'Adjust Hi-Speed (1.0x–1.6x) and aim for S+ Rank & Full Combo!',
      ],
      [
        'Pumili sa 5 Google Flow Music at 3 orihinal na offline na kanta.',
        'I-tap ang 4 na lane pagdating ng nota sa gintong linya (multi-touch ready).',
        'I-adjust ang bilis (1.0x–1.6x) at habulin ang S+ Rank at Full Combo!',
      ],
    ),
    'sky_sudoku': (
      [
        'Tap [STAGE 1/60] at the top to jump across 60 verified unique-solution stages.',
        'Fill 1–9 without repeats in each row, column, and 3×3 box; Notes auto-clean!',
        'Finish before 3 mistakes—your board and clears save automatically offline.',
      ],
      [
        'Pindutin ang [STAGE 1/60] sa itaas para pumili sa 60 siguradong stage.',
        'Ilagay ang 1–9 nang walang ulit sa bawat hilera, kolum, at 3×3 kahon.',
        'Tapusin bago mag-3 mali—awtomatikong nase-save offline ang progreso.',
      ],
    ),
    'pocket_picross': (
      [
        'Row & column numbers show consecutive filled blocks (e.g., 2 3 means 2, gap, 3).',
        'Switch Fill (■) and Cross (×) modes and drag smoothly; completed lines auto-X!',
        'Complete puzzles to reveal 50 full-color pixel monsters + switch 8-bit BGMs!',
      ],
      [
        'Ang numero sa gilid at itaas ay nagsasabi ng sunod-sunod na kulay na kahon.',
        'Magpalit ng Kulay (■) at Ekis (×) at mag-drag; awtomatikong nag-e-X ang tapos na linya!',
        'Tapusin ang puzzle para makita ang 50 makukulay na pixel monster + 8-bit BGM!',
      ],
    ),
    'tap_hoops': (
      [
        'Tap anywhere to bounce the basketball in an arc toward the glowing hoop.',
        'Score before the shot clock expires to reset the clock and flip sides.',
        'Clean SWISH shots (no rim touch) ignite ON FIRE streaks up to 4× points!',
      ],
      [
        'I-tap kahit saan para patalbugin ang bola papunta sa umiilaw na ring.',
        'Mag-shoot bago maubos ang shot clock para ma-reset ang oras at lumipat ang ring.',
        'Ang malinis na SWISH (walang tama sa rim) ay nagbibigay ng ON FIRE hanggang 4× puntos!',
      ],
    ),
    'top_racer': (
      [
        'Your Formula car auto-accelerates—hold Left or Right to carve corners.',
        'Cornering at speed charges the center NITRO gauge with drift skid marks.',
        'Fire NITRO on straights to overtake 3 AI rivals and win the 3-lap Grand Prix!',
      ],
      [
        'Awtomatikong umaandar ang kotse—hawakan ang Kaliwa o Kanan sa mga kurba.',
        'Ang mabilis na pag-drift sa kurba ay nagcha-charge ng NITRO sa gitna.',
        'Gamitin ang NITRO sa tuwid na daan para lampasan ang 3 AI at manalo sa 3 lap!',
      ],
    ),
    'mole_blitz': (
      [
        'Whack moles popping out of burrows! Golden Crown (+35) & Clock (+3s/Heart) give bonuses.',
        'Helmet moles take 2 taps to crack—never tap red Bomb moles!',
        'Conquer 50 stages across 5 worlds (3×3 to 4×4) or chase high scores in Endless Challenge.',
      ],
      [
        'Paluin ang mga mole na lumalabas! May bonus ang Golden Crown (+35) at Clock (+3s/Puso).',
        'Dalawang tap ang kailangan sa Helmet mole—huwag pindutin ang pulang Bomb mole!',
        'Tapusin ang 50 stage sa 5 mundo (3×3 hanggang 4×4) o habulin ang rekord sa Challenge Mode.',
      ],
    ),
    'croc_dentist': (
      [
        'Pick Solo Risk/Cash-Out mode or 2–6P Pass-and-Play Party mode with friends.',
        'Press safe teeth among the alligator’s 14 upper & lower teeth—avoid the 1 sore tooth!',
        'In Solo mode, Cash Out anytime to bank your score or clear all 13 for a +150 bonus!',
      ],
      [
        'Pumili ng Solo Risk/Cash-Out mode o 2–6P Pass-and-Play Party mode kasama ang kaibigan.',
        'Pindutin ang ligtas na ngipin sa 14 ngipin ng buwaya—iwasan ang 1 masakit na ngipin!',
        'Sa Solo mode, mag-Cash Out anumang oras o ubusin ang 13 ligtas para sa +150 bonus!',
      ],
    ),
    'barrel_pop': (
      [
        'Pick Solo Treasure mode or 2–6P Pass-and-Play Party mode with friends.',
        'Tap any of the 16 oak barrel slots to stab a colored sword—avoid the secret trap slot!',
        'In Solo mode, Cash Out anytime or stab all 15 safe slots to win a +200 JACKPOT!',
      ],
      [
        'Pumili ng Solo Treasure mode o 2–6P Pass-and-Play Party mode kasama ang kaibigan.',
        'Pindutin ang isa sa 16 butas ng bariles para magtusok ng espada—iwasan ang bitag!',
        'Sa Solo mode, mag-Cash Out anumang oras o itusok ang 15 ligtas para sa +200 JACKPOT!',
      ],
    ),
  };

  // (enTitle, enDesc, tlTitle, tlDesc)
  static const Map<String, (String, String, String, String)> _stampTexts = {
    'sky_first_flight': ('First Takeoff', 'Climb past 300m', 'Unang Lipad', 'Umabot ng 300m'),
    'sky_slipstream': ('Slipstream Ace', 'Reach 5× dodge combo', 'Slipstream Ace', '5× iwas combo'),
    'sky_stratosphere': ('Stratosphere Pilot', 'Reach 1,200m altitude', 'Piloto ng Langit', 'Umabot ng 1,200m'),
    'pack_tidy_traveler': ('Tidy Traveler', 'Score 500+ points', 'Maayos na Biyahero', 'Umabot ng 500+ pts'),
    'pack_double_zip': ('Double Zip Clear', 'Clear 2+ lines at once', 'Dobleng Linis', 'Linisin 2+ linya sabay'),
    'pack_master_packer': ('Master Packer', 'Score 2,000+ points', 'Master Packer', 'Umabot ng 2,000+ pts'),
    'stamp_speed_officer': ('Speed Inspector', '15 correct stamps', 'Mabilis na Opisyal', '15 tamang tatak'),
    'stamp_perfect_streak': ('Sharp-Eyed Officer', '10-streak accuracy', 'Matalas na Mata', '10 sunod na tama'),
    'stamp_terminal_chief': ('Terminal Chief', 'Score 1,500+ points', 'Hepe ng Terminal', 'Umabot ng 1,500+ pts'),
    'metro_seoul_open': ('First Line Open', 'Clear 1 city map', 'Unang Linya Bukas', 'Tapusin 1 lungsod'),
    'metro_perfect_grid': ('100% Grid Master', 'Perfect 100% fill clear', '100% Grid Master', 'Perpektong 100% punô'),
    'metro_world_tour': ('World Metro Tour', 'Clear 6 world cities', 'Ikot sa Mundo', 'Tapusin 6 lungsod'),
    'tycoon_first_flight': ('First Galley Run', 'Complete 1 flight leg', 'Unang Serbisyo', 'Tapusin 1 biyahe'),
    'tycoon_five_star': ('5-Star Cabin Chef', 'Earn \$300+ in 1 leg', '5-Star na Chef', 'Kumita ng \$300+ sa 1 biyahe'),
    'tycoon_fleet_upgrade': ('Galley Tycoon', 'Buy 4 kitchen upgrades', 'Hari ng Kusina', 'Bumili ng 4 upgrade'),
    'yacht_full_house': ('Lucky Dice', 'Score a Full House', 'Maswerteng Dice', 'Makakuha ng Full House'),
    'yacht_beat_captain': ('Beat the Captain', 'Win vs Captain AI', 'Tinalo ang Kapitan', 'Manalo laban sa AI'),
    'yacht_legend_200': ('Yacht Master', 'Score 200+ points', 'Yacht Master', 'Umabot ng 200+ pts'),
    'rhythm_first_clear': ('Runway Debut', 'Clear track at Rank B+', 'Unang Tugtog', 'Tapusin sa Rank B+'),
    'rhythm_combo_50': ('Groove Pilot', 'Hit 50+ note combo', 'Groove Pilot', '50+ sunod na nota'),
    'rhythm_perfect_dj': ('Perfect DJ', 'Achieve S Rank or FC', 'Perpektong DJ', 'Makakuha ng S Rank o FC'),
    'sudoku_economy_clear': ('Sudoku Passenger', 'Clear 5 Sudoku stages', 'Pasahero ng Sudoku', 'Tapusin 5 stage'),
    'sudoku_no_mistake': ('Flawless Logician', 'Clear with 0 mistakes', 'Walang Maling Lohika', 'Tapusin nang 0 mali'),
    'sudoku_master_30': ('First-Class Master', 'Clear 30 Sudoku stages', 'First-Class Master', 'Tapusin 30 stage'),
    'picross_first_catch': ('First Monster Catch', 'Register 1 monster', 'Unang Huli', 'Makapag-rehistro ng 1 monster'),
    'picross_dex_5': ('Pixel Trainer', 'Collect 5 monsters', 'Pixel Trainer', 'Mangolekta ng 5 monster'),
    'picross_dex_15': ('Picross Dex Master', 'Collect 15 monsters', 'Dex Master', 'Mangolekta ng 15 monster'),
    'hoops_first_swish': ('First Clean Swish', 'Make a clean Swish', 'Unang Swish', 'Makashoot ng malinis na Swish'),
    'hoops_on_fire': ('On-Fire Shooter', '3× Swish streak', 'Mainit na Shooter', '3× sunod na Swish'),
    'hoops_mvp_30': ('Rooftop MVP', 'Score 30+ points', 'Rooftop MVP', 'Umabot ng 30+ pts'),
    'racer_first_finish': ('Checkered Flag', 'Finish 3-lap GP race', 'Checkered Flag', 'Tapusin ang 3 lap na karera'),
    'racer_podium_win': ('Grand Prix Winner', 'Finish in 1st Place', 'Kampeon ng GP', 'Mag-1st Place sa karera'),
    'racer_circuit_master': ('World Circuit Master', 'Finish all 3 circuits', 'Hari ng Sirkito', 'Tapusin ang 3 sirkito'),
    'mole_stage_10': ('Meadow Hunter', 'Clear 10 Mole stages', 'Hunter ng Parang', 'Tapusin 10 Mole stage'),
    'mole_stage_50': ('50-Stage Conqueror', 'Clear all 50 Mole stages', 'Hari ng 50 Stage', 'Tapusin lahat ng 50 stage'),
    'mole_challenge_500': ('Challenge Master', 'Score 500+ in Challenge', 'Challenge Master', '500+ puntos sa Challenge'),
    'croc_first_clear': ('Brave Dentist', 'Bank or clear a Solo round', 'Matapang na Dentista', 'Tapusin o i-Cash Out ang Solo'),
    'croc_streak_10': ('10-Tooth Iron Nerve', '10 safe teeth in a row', '10 Sunod na Ligtas', '10 ligtas na ngipin sunod'),
    'croc_party_round': ('Travel Party Host', 'Finish a Party round', 'Host ng Party', 'Tapusin 1 Party round'),
    'barrel_safe_8': ('Careful Swordsman', 'Stab 8 safe swords in 1 round', 'Maingat na Espadador', '8 ligtas na espada sa 1 round'),
    'barrel_jackpot': ('Barrel Jackpot', 'Clear all 15 safe slots', 'Barrel Jackpot', 'Tapusin lahat ng 15 ligtas'),
    'barrel_party_king': ('Deck Party Captain', 'Finish a Party round', 'Kapitan ng Party', 'Tapusin 1 Party round'),
  };
}
