import 'package:material_ui/material_ui.dart';

/// Difficulty / grid-size tier for Pocket Picross monsters.
enum PicrossTier {
  starter(
    label: '입문 (5×5)',
    shortLabel: '5×5',
    color: Color(0xFF34D399),
    baseScore: 300,
  ),
  classic(
    label: '클래식 (10×10)',
    shortLabel: '10×10',
    color: Color(0xFF38BDF8),
    baseScore: 700,
  ),
  advanced(
    label: '베테랑 (12×12)',
    shortLabel: '12×12',
    color: Color(0xFFF2B84B),
    baseScore: 1100,
  ),
  master(
    label: '마스터 (15×15)',
    shortLabel: '15×15',
    color: Color(0xFFF06449),
    baseScore: 1800,
  );

  const PicrossTier({
    required this.label,
    required this.shortLabel,
    required this.color,
    required this.baseScore,
  });

  final String label;
  final String shortLabel;
  final Color color;
  final int baseScore;
}

/// Color palette for full-color pixel-art monster reveals.
const Map<String, Color> picrossPalette = <String, Color>{
  'K': Color(0xFF1A2233), // Deep outline / eyes
  'W': Color(0xFFF8FAFC), // Pure white
  'R': Color(0xFFEF4444), // Red
  'r': Color(0xFFB91C1C), // Dark crimson
  'Y': Color(0xFFFACC15), // Electric yellow
  'y': Color(0xFFEAB308), // Gold amber
  'O': Color(0xFFF97316), // Flame orange
  'o': Color(0xFFFDE68A), // Cream / peach
  'G': Color(0xFF22C55E), // Leaf green
  'g': Color(0xFF15803D), // Forest green
  'C': Color(0xFF38BDF8), // Water cyan
  'c': Color(0xFF0284C7), // Ocean blue
  'B': Color(0xFF3B82F6), // Cobalt blue
  'b': Color(0xFF1D4ED8), // Deep navy
  'P': Color(0xFFA855F7), // Ghost / psychic purple
  'p': Color(0xFF6B21A8), // Deep violet
  'M': Color(0xFFF472B6), // Fairy pink
  'm': Color(0xFFFBCFE8), // Blush pink
  'N': Color(0xFFB45309), // Warm brown
  'n': Color(0xFFD97706), // Light tan
  'S': Color(0xFF94A3B8), // Steel silver
  'T': Color(0xFF0F766E), // Deep teal
};

/// A single handcrafted pocket-monster nonogram puzzle.
class PicrossMonster {
  const PicrossMonster({
    required this.id,
    required this.dexNumber,
    required this.koreanName,
    required this.typeLabel,
    required this.typeColor,
    required this.flavorText,
    required this.tier,
    required this.colorRows,
  });

  final String id;
  final int dexNumber;
  final String koreanName;
  final String typeLabel;
  final Color typeColor;
  final String flavorText;
  final PicrossTier tier;

  /// Square grid of single-character color codes where `'.'` is empty.
  final List<String> colorRows;

  int get size => colorRows.length;

  String get dexCode => '#${dexNumber.toString().padLeft(2, '0')}';

  bool isFilled(int row, int col) => colorRows[row][col] != '.';

  Color? colorAt(int row, int col) {
    final ch = colorRows[row][col];
    if (ch == '.') return null;
    return picrossPalette[ch] ?? const Color(0xFFF2B84B);
  }

  int get totalFilledCells {
    int count = 0;
    for (final row in colorRows) {
      for (int c = 0; c < row.length; c++) {
        if (row[c] != '.') count++;
      }
    }
    return count;
  }
}

/// 20 curated retro pixel-art pocket monsters (5×5 -> 10×10 -> 12×12 -> 15×15).
class PicrossCatalog {
  static const List<PicrossMonster> monsters = <PicrossMonster>[
    PicrossMonster(
      id: 'mon_01_ball',
      dexNumber: 1,
      koreanName: '몬스터볼',
      typeLabel: '도구',
      typeColor: Color(0xFFEF4444),
      flavorText: '여행 가방에 꼭 챙겨두는 빨강·하양 포획 캡슐!',
      tier: PicrossTier.starter,
      colorRows: <String>[
        '.RRR.',
        'RRRRR',
        'KK.KK',
        'WWWWW',
        '.WWW.',
      ],
    ),
    PicrossMonster(
      id: 'mon_02_spark_mouse',
      dexNumber: 2,
      koreanName: '번개쥐',
      typeLabel: '전기',
      typeColor: Color(0xFFFACC15),
      flavorText: '빨간 양 볼에 정전기를 모아 번개를 뿜어내는 인기 파트너.',
      tier: PicrossTier.classic,
      colorRows: <String>[
        'K......K..',
        'KY....YK..',
        '.YY..YY...',
        '.YYYYYY...',
        'YYYYYYYY..',
        'YKYYYYKY.Y',
        'YRYYYYRY.Y',
        '.YYYYYYYY.',
        '..YYYYYY..',
        '..YY..YY..',
      ],
    ),
    PicrossMonster(
      id: 'mon_03_ember_lizard',
      dexNumber: 3,
      koreanName: '불꽃도마뱀',
      typeLabel: '불꽃',
      typeColor: Color(0xFFF97316),
      flavorText: '꼬리 끝 불꽃의 크기로 기분과 건강 상태를 알 수 있다.',
      tier: PicrossTier.classic,
      colorRows: <String>[
        '..OOOO....',
        '.OOOOOO...',
        '.OOKOKO.R.',
        '.OOOOOO.OY',
        '..OOOO.OO.',
        '.OOooOOO..',
        '.OOooOO...',
        '..OOOOO...',
        '..OO.OO...',
        '..WW.WW...',
      ],
    ),
    PicrossMonster(
      id: 'mon_04_splash_turtle',
      dexNumber: 4,
      koreanName: '꼬마거북',
      typeLabel: '물',
      typeColor: Color(0xFF38BDF8),
      flavorText: '단단한 갈색 등껍질 속에 숨어 강력한 물대포를 준비한다.',
      tier: PicrossTier.classic,
      colorRows: <String>[
        '..CCCC....',
        '.CCCCCC...',
        '.CKCCKC...',
        '.CCCCCC...',
        '..CCCCNN..',
        '.CCooNNNN.',
        '.CCooNNNC.',
        '..CCoNNCC.',
        '..CC..CC..',
        '..CC..CC..',
      ],
    ),
    PicrossMonster(
      id: 'mon_05_seed_frog',
      dexNumber: 5,
      koreanName: '씨앗개구리',
      typeLabel: '풀',
      typeColor: Color(0xFF22C55E),
      flavorText: '등에 돋아난 초록 씨앗이 햇살을 머금으며 쑥쑥 자란다.',
      tier: PicrossTier.classic,
      colorRows: <String>[
        '....gg....',
        '...gGGg...',
        '..gGGGGg..',
        '.CCgGGgCC.',
        'CCCGGGGCC.',
        'CKCGGGGCCC',
        'CCCCCCCCCC',
        '.CCCCCCCC.',
        '.CC....CC.',
        '.CC....CC.',
      ],
    ),
    PicrossMonster(
      id: 'mon_06_fluffy_fox',
      dexNumber: 6,
      koreanName: '복슬여우',
      typeLabel: '노말',
      typeColor: Color(0xFFD97706),
      flavorText: '풍성한 크림색 목털을 가진 신비한 진화 가능성의 여우.',
      tier: PicrossTier.classic,
      colorRows: <String>[
        'N......N..',
        'Nn....nN..',
        'NN....NN..',
        '.NNNNNN...',
        '.NKNNKN...',
        '.NNNNNN.oo',
        '.ooooooNoo',
        '..ooooNNN.',
        '..NNNNNN..',
        '..NN..NN..',
      ],
    ),
    PicrossMonster(
      id: 'mon_07_puff_singer',
      dexNumber: 7,
      koreanName: '동글가수',
      typeLabel: '페어리',
      typeColor: Color(0xFFF472B6),
      flavorText: '장거리 비행 중 자장가를 불러주면 모두 꿀잠에 빠져든다.',
      tier: PicrossTier.classic,
      colorRows: <String>[
        '.MM....MM.',
        '.MMmMMmMM.',
        '.MMMMMMMM.',
        'MMMMMMMMMM',
        'MMCKMMCKMM',
        'MMCCMMCCMM',
        'MMMMMMMMMM',
        '.MMMMMMMM.',
        '..MMMMMM..',
        '..MM..MM..',
      ],
    ),
    PicrossMonster(
      id: 'mon_08_shadow_ghost',
      dexNumber: 8,
      koreanName: '그림자유령',
      typeLabel: '고스트',
      typeColor: Color(0xFFA855F7),
      flavorText: '어두운 밤 그림자 속에서 장난스레 씩 웃는 장난꾸러기.',
      tier: PicrossTier.classic,
      colorRows: <String>[
        'P..P..P..P',
        'PP.PPPP.PP',
        '.PPPPPPPP.',
        'PPPPPPPPPP',
        'PPRKPPKRPP',
        'PPPPPPPPPP',
        'PPWWWWWWPP',
        '.PPPPPPPP.',
        '..PP..PP..',
        '..PP..PP..',
      ],
    ),
    PicrossMonster(
      id: 'mon_09_sleepy_bear',
      dexNumber: 9,
      koreanName: '졸린곰',
      typeLabel: '노말',
      typeColor: Color(0xFF0F766E),
      flavorText: '기내식을 배부르게 먹고 나면 하루 종일 쿨쿨 잠만 잔다.',
      tier: PicrossTier.classic,
      colorRows: <String>[
        '..TT..TT..',
        '..TTTTTT..',
        '.TTKTTKTT.',
        '.TTTTTTTT.',
        'TTTooooTTT',
        'TTooooooTT',
        'TTooooooTT',
        '.TTooooTT.',
        '.ooTTTToo.',
        '.oo....oo.',
      ],
    ),
    PicrossMonster(
      id: 'mon_10_morph_slime',
      dexNumber: 10,
      koreanName: '변신슬라임',
      typeLabel: '노말',
      typeColor: Color(0xFFC084FC),
      flavorText: '눈앞에 보이는 어떤 몬스터로든 말랑하게 변신하는 재주꾼.',
      tier: PicrossTier.classic,
      colorRows: <String>[
        '..PP..PP..',
        '.PPPPPPPP.',
        'PPPPPPPPPP',
        'PPKPPPPKPP',
        '.PPKKKKPP.',
        'PPPPPPPPPP',
        'PPPPPPPPPP',
        '.PPPPPPPP.',
        '.PPP..PPP.',
        '..P....P..',
      ],
    ),
    PicrossMonster(
      id: 'mon_11_crown_carp',
      dexNumber: 11,
      koreanName: '황금잉어',
      typeLabel: '물',
      typeColor: Color(0xFFEF4444),
      flavorText: '지금은 튀어오르기만 하지만 언젠가 거대한 용으로 깨어난다.',
      tier: PicrossTier.classic,
      colorRows: <String>[
        '...Y.Y....',
        '...YYY....',
        '..RRRRR...',
        '.RRRRRRR.W',
        'RWRRRoRRWW',
        'RKRRRoRRWW',
        '.RRRRRRR.W',
        '..RRYYR...',
        '...Y..Y...',
        '..Y....Y..',
      ],
    ),
    PicrossMonster(
      id: 'mon_12_puzzled_duck',
      dexNumber: 12,
      koreanName: '오리도사',
      typeLabel: '물',
      typeColor: Color(0xFFEAB308),
      flavorText: '머리가 지끈거릴 때마다 놀라운 염력을 발휘하는 엉뚱한 오리.',
      tier: PicrossTier.classic,
      colorRows: <String>[
        '...K.K.K..',
        '...YYYY...',
        '..YYYYYY..',
        '..YKYKYK..',
        '..YooooY..',
        '..oooooo..',
        '.YYYYYYYY.',
        '..YYYYYY..',
        '...YYYY...',
        '..oo..oo..',
      ],
    ),
    PicrossMonster(
      id: 'mon_13_wish_star',
      dexNumber: 13,
      koreanName: '별빛요정',
      typeLabel: '에스퍼',
      typeColor: Color(0xFFF2B84B),
      flavorText: '천 년에 한 번 깨어나 여행자의 소원을 들어준다는 별빛 몬스터.',
      tier: PicrossTier.classic,
      colorRows: <String>[
        '....YY....',
        '....YY....',
        '...YYYY...',
        'YYYYYYYYYY',
        '.YYKYYKYY.',
        '..YYYYYY..',
        '..YYYYYY..',
        '.YYY..YYY.',
        'YYY....YYY',
        'Y........Y',
      ],
    ),
    PicrossMonster(
      id: 'mon_14_sea_ferry',
      dexNumber: 14,
      koreanName: '바다용',
      typeLabel: '물·얼음',
      typeColor: Color(0xFF0284C7),
      flavorText: '온화한 마음씨로 여행자를 등에 태우고 푸른 바다를 건넌다.',
      tier: PicrossTier.classic,
      colorRows: <String>[
        '..CC......',
        '.CCC......',
        '.CKC......',
        '..CC..SS..',
        '..CC.SSSS.',
        '..CCSSSSSS',
        '..CCCCCCCC',
        '.CCCCCCCC.',
        'CC..CC..CC',
        'C........C',
      ],
    ),
    PicrossMonster(
      id: 'mon_15_psy_kitten',
      dexNumber: 15,
      koreanName: '초능력고양이',
      typeLabel: '에스퍼',
      typeColor: Color(0xFFF472B6),
      flavorText: '맑은 마음을 가진 트레이너 앞에만 살짝 모습을 드러낸다는 환상종.',
      tier: PicrossTier.classic,
      colorRows: <String>[
        '.M...M....',
        '.MM.MM...M',
        '.MMMMM..MM',
        '.MKMKM...M',
        '..MMM....M',
        '..MMMM..MM',
        '.MMMMM.MM.',
        '..MMMMMM..',
        '..MM..MM..',
        '.MM....MM.',
      ],
    ),
    PicrossMonster(
      id: 'mon_16_snow_fox',
      dexNumber: 16,
      koreanName: '눈꽃여우',
      typeLabel: '얼음',
      typeColor: Color(0xFF7DD3FC),
      flavorText: '설산의 맑은 공기를 품고 반짝이는 눈결정을 흩날리는 백여우.',
      tier: PicrossTier.advanced,
      colorRows: <String>[
        '.C........C.',
        '.CC......CC.',
        '..CC....CC..',
        '..WWWWWWWW..',
        '.WWKWWWWKWW.',
        '.WWWWWWWWWW.',
        '..WWWWWWWW.C',
        '...WWWWWW.CC',
        '..WWWWWWWWC.',
        '..WWWWWWWW..',
        '..WW....WW..',
        '..CC....CC..',
      ],
    ),
    PicrossMonster(
      id: 'mon_17_flame_dragon',
      dexNumber: 17,
      koreanName: '불꽃드래곤',
      typeLabel: '불꽃·비행',
      typeColor: Color(0xFFF97316),
      flavorText: '청록빛 큰 날개를 펼치고 뜨거운 화염으로 창공을 지배한다.',
      tier: PicrossTier.advanced,
      colorRows: <String>[
        '..O..O......',
        '..OOOO......',
        '..OKOO..TT..',
        '..OOOO.TTTT.',
        '...OO.OTTTTO',
        '..OOOOOTTTTO',
        '.OOooOOOOTO.',
        '.OOooOOOO.R.',
        '..OOooOO.OY.',
        '..OOOOOO.O..',
        '..OO..OOOO..',
        '..WW..WW....',
      ],
    ),
    PicrossMonster(
      id: 'mon_18_thunder_bird',
      dexNumber: 18,
      koreanName: '번개불새',
      typeLabel: '전기·비행',
      typeColor: Color(0xFFFACC15),
      flavorText: '날갯짓 한 번으로 번개 구름을 부르는 전설의 황금 천둥새.',
      tier: PicrossTier.advanced,
      colorRows: <String>[
        '.....YY.....',
        '....YYYY....',
        'Y..YYKKYY..Y',
        'YY.YYYYYY.YY',
        'YYYYYYYYYYYY',
        '.KYYYYYYYYK.',
        '..KYYYYYYK..',
        '...YYYYYY...',
        '....YYYY....',
        '...YY..YY...',
        '..YY....YY..',
        '..O......O..',
      ],
    ),
    PicrossMonster(
      id: 'mon_19_leaf_owl',
      dexNumber: 19,
      koreanName: '숲의올빼미',
      typeLabel: '풀·비행',
      typeColor: Color(0xFF34D399),
      flavorText: '초록 잎사귀 나비넥타이를 매고 소리 없이 밤하늘을 활공한다.',
      tier: PicrossTier.advanced,
      colorRows: <String>[
        '...NNNNNN...',
        '..NNNNNNNN..',
        '.NNWWWWWWNN.',
        '.NWWKWWKWWN.',
        '.NWWWOOOWWN.',
        '.NNWWWWWWNN.',
        '.NNWWGGWWNN.',
        '.NNWGGGGWNN.',
        '..NNWWWWNN..',
        '...NNNNNN...',
        '...OO..OO...',
        '...O....O...',
      ],
    ),
    PicrossMonster(
      id: 'mon_20_sky_dragon',
      dexNumber: 20,
      koreanName: '은하드래곤',
      typeLabel: '드래곤·비행',
      typeColor: Color(0xFF10B981),
      flavorText: '오존층 너머 성층권을 유영하며 하늘의 질서를 지키는 전설의 용.',
      tier: PicrossTier.master,
      colorRows: <String>[
        '.....GG.GG.....',
        '....GGGGGGG....',
        '...GGYGGGYGG...',
        '..GGKGGGGGKGG..',
        '..GGGGGGGGGGG..',
        '...GGRRRRRGG...',
        '....GGGGGGG....',
        '..GG..GGG..GG..',
        '.GGY..GYG..YGG.',
        'GG....GGG....GG',
        'G.....GYG.....G',
        '.....GGGGG.....',
        '....GGYGYGG....',
        '...GG.....GG...',
        '..YY.......YY..',
      ],
    ),
  ];
}
