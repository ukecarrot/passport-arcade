import 'package:material_ui/material_ui.dart';
import 'package:flutter/scheduler.dart';

import '../../hub/theme/hub_theme.dart';
import '../../hub/widgets/game_shell.dart';
import '../../hub_sdk/hub_sdk.dart';
import 'inflight_tycoon_engine.dart';

class InFlightTycoonScreen extends StatefulWidget {
  const InFlightTycoonScreen({super.key, required this.host});

  final GameHostBridge host;

  @override
  State<InFlightTycoonScreen> createState() => _InFlightTycoonScreenState();
}

class _InFlightTycoonScreenState extends State<InFlightTycoonScreen>
    with SingleTickerProviderStateMixin {
  final InFlightTycoonEngine _engine = InFlightTycoonEngine();
  late final Ticker _ticker;
  Duration _lastElapsed = Duration.zero;
  bool _isPaused = false;

  @override
  void initState() {
    super.initState();
    final saved = widget.host.loadGameState();
    if (saved != null) {
      _engine.loadFromJson(saved);
    }
    _ticker = createTicker(_onTick)..start();
  }

  void _onTick(Duration elapsed) {
    final dt = _lastElapsed == Duration.zero
        ? 0.016
        : (elapsed - _lastElapsed).inMicroseconds / 1e6;
    _lastElapsed = elapsed;
    if (_isPaused || !_engine.isFlightActive) return;

    final events = _engine.step(dt);
    for (final ev in events) {
      switch (ev) {
        case TycoonEvent.ovenReady:
          widget.host.playSfx(GameSfx.pickup);
          widget.host.triggerHaptic(GameHaptic.light);
        case TycoonEvent.passengerLeft:
          widget.host.playSfx(GameSfx.error);
          widget.host.triggerHaptic(GameHaptic.medium);
        case TycoonEvent.flightFinished:
          widget.host.playSfx(GameSfx.achievement);
          widget.host.triggerHaptic(GameHaptic.heavy);
          _onFlightFinished();
        default:
          break;
      }
    }
    if (mounted) setState(() {});
  }

  Future<void> _onFlightFinished() async {
    await widget.host.submitScore(_engine.flightRevenue);
    await widget.host.saveGameState(_engine.toJson());

    if (!widget.host.isStampUnlocked('tycoon_first_service')) {
      widget.host.unlockStamp('tycoon_first_service');
    }
    if (_engine.flightRevenue >= 500 &&
        !widget.host.isStampUnlocked('tycoon_vip_chef')) {
      widget.host.unlockStamp('tycoon_vip_chef');
    }
  }

  void _startLeg({bool nextLeg = false}) {
    widget.host.playSfx(GameSfx.tap);
    widget.host.triggerHaptic(GameHaptic.medium);
    widget.host.recordSessionStarted();
    setState(() {
      _isPaused = false;
      if (nextLeg) {
        _engine.advanceToNextLeg();
      } else {
        _engine.startFlightLeg();
      }
    });
  }

  void _handleEventFeedback(TycoonEvent ev) {
    switch (ev) {
      case TycoonEvent.cookStart:
        widget.host.playSfx(GameSfx.tap);
        widget.host.triggerHaptic(GameHaptic.selection);
      case TycoonEvent.itemServed:
        widget.host.playSfx(GameSfx.pickup);
        widget.host.triggerHaptic(GameHaptic.light);
      case TycoonEvent.passengerCompleted:
        widget.host.playSfx(GameSfx.combo);
        widget.host.triggerHaptic(GameHaptic.medium);
        if (_engine.flightRevenue >= 500 &&
            !widget.host.isStampUnlocked('tycoon_vip_chef')) {
          widget.host.unlockStamp('tycoon_vip_chef');
        }
      case TycoonEvent.invalidAction:
        widget.host.playSfx(GameSfx.error);
        widget.host.triggerHaptic(GameHaptic.light);
      default:
        break;
    }
    setState(() {});
  }

  void _buyUpgrade(GalleyUpgradeKind kind) {
    if (_engine.buyUpgrade(kind)) {
      widget.host.playSfx(GameSfx.clear);
      widget.host.triggerHaptic(GameHaptic.medium);
      widget.host.saveGameState(_engine.toJson());
      if (_engine.totalUpgradesBought >= 4 &&
          !widget.host.isStampUnlocked('tycoon_michelin_sky')) {
        widget.host.unlockStamp('tycoon_michelin_sky');
      }
      setState(() {});
    } else {
      widget.host.playSfx(GameSfx.error);
    }
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }

  IconData _iconForItem(CabinMenuItem item) => switch (item) {
        CabinMenuItem.bibimbap => Icons.rice_bowl_rounded,
        CabinMenuItem.steak => Icons.dining_rounded,
        CabinMenuItem.pasta => Icons.ramen_dining_rounded,
        CabinMenuItem.coffee => Icons.coffee_rounded,
        CabinMenuItem.juice => Icons.local_bar_rounded,
        CabinMenuItem.croissant => Icons.bakery_dining_rounded,
      };

  @override
  Widget build(BuildContext context) {
    final timeRatio =
        (_engine.timeLeft / InFlightTycoonEngine.flightDurationSeconds)
            .clamp(0.0, 1.0);

    return Stack(
      children: [
        Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0xFF10182B), Color(0xFF1E2235), Color(0xFF121622)],
            ),
          ),
        ),
        SafeArea(
          child: Column(
            children: [
              // HUD
              GameHudBar(
                onPause: () {
                  if (_engine.isFlightActive) {
                    widget.host.playSfx(GameSfx.tap);
                    setState(() => _isPaused = !_isPaused);
                  } else {
                    widget.host.exitToHub();
                  }
                },
                leadingTitle: '기내식 타이쿤',
                centerWidget: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: HubTheme.cabinCard,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: HubTheme.cabinBorder),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'LEG ${_engine.legNumber} · 매출',
                            style: const TextStyle(
                              fontSize: 9,
                              fontWeight: FontWeight.w800,
                              color: HubTheme.gold,
                              letterSpacing: 0.8,
                            ),
                          ),
                          Text(
                            '\$${_engine.flightRevenue}',
                            style: const TextStyle(
                              fontSize: 19,
                              fontWeight: FontWeight.w900,
                              color: HubTheme.cream,
                              height: 1.05,
                            ),
                          ),
                        ],
                      ),
                      Row(
                        children: [
                          Icon(
                            Icons.timer_rounded,
                            size: 17,
                            color: _engine.timeLeft <= 10
                                ? HubTheme.danger
                                : HubTheme.gold,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            '${_engine.timeLeft.ceil()}s',
                            style: TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w900,
                              color: _engine.timeLeft <= 10
                                  ? HubTheme.danger
                                  : HubTheme.cream,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                trailingWidget: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: HubTheme.cabinCard,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: HubTheme.cabinBorder),
                  ),
                  child: Column(
                    children: [
                      const Text(
                        '보유금',
                        style: TextStyle(
                          fontSize: 9,
                          fontWeight: FontWeight.w800,
                          color: HubTheme.mist,
                        ),
                      ),
                      Text(
                        '\$${_engine.walletCash}',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w900,
                          color: HubTheme.emerald,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(999),
                  child: LinearProgressIndicator(
                    value: timeRatio,
                    minHeight: 5,
                    backgroundColor: HubTheme.cabinSurface,
                    color: _engine.timeLeft <= 10
                        ? HubTheme.danger
                        : HubTheme.gold,
                  ),
                ),
              ),
              const SizedBox(height: 6),
              // Live Toast Line
              SizedBox(
                height: 22,
                child: Center(
                  child: Text(
                    _engine.lastToast.isEmpty
                        ? _engine.currentRouteName
                        : _engine.lastToast,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: HubTheme.gold,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 6),
              // Cabin Passenger Seats (3 Rows)
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  child: Column(
                    children: [
                      for (var i = 0; i < _engine.seats.length; i++)
                        Expanded(
                          child: Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: _buildSeatCard(i),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              // Galley Ovens Section
              Container(
                margin: const EdgeInsets.fromLTRB(14, 2, 14, 12),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: HubTheme.cabinCard,
                  borderRadius: BorderRadius.circular(22),
                  border: Border.all(color: HubTheme.cabinBorder),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Oven Slots
                    Row(
                      children: [
                        for (var i = 0; i < _engine.ovens.length; i++)
                          Expanded(
                            child: Padding(
                              padding: EdgeInsets.only(
                                right: i < _engine.ovens.length - 1 ? 8 : 0,
                              ),
                              child: _buildOvenSlot(i),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    // Hot Mains (Oven Cook Buttons)
                    const Text(
                      '오븐 조리 (메인 요리)',
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                        color: HubTheme.mist,
                        letterSpacing: 0.6,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        for (final item in [
                          CabinMenuItem.bibimbap,
                          CabinMenuItem.steak,
                          CabinMenuItem.pasta,
                        ])
                          Expanded(
                            child: Padding(
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 3),
                              child: _buildActionButton(
                                key: ValueKey('tycoon_cook_${item.name}'),
                                item: item,
                                subtitle: '조리',
                                onTap: () => _handleEventFeedback(
                                  _engine.startCooking(item),
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    // Instant Drinks & Sides
                    const Text(
                      '즉시 서빙 (음료 · 베이커리)',
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                        color: HubTheme.mist,
                        letterSpacing: 0.6,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        for (final item in [
                          CabinMenuItem.coffee,
                          CabinMenuItem.juice,
                          CabinMenuItem.croissant,
                        ])
                          Expanded(
                            child: Padding(
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 3),
                              child: _buildActionButton(
                                key: ValueKey('tycoon_serve_${item.name}'),
                                item: item,
                                subtitle: '즉시',
                                onTap: () => _handleEventFeedback(
                                  _engine.serveInstantItem(item),
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        // Start / Galley Upgrade Lobby Overlay
        if (!_engine.isFlightActive) _buildLobbyOrSummaryOverlay(),
        // Pause Overlay
        if (_isPaused && _engine.isFlightActive)
          Positioned.fill(
            child: GamePauseOverlay(
              gameTitle: '기내식 타이쿤',
              onResume: () {
                widget.host.playSfx(GameSfx.tap);
                setState(() => _isPaused = false);
              },
              onRestart: () => _startLeg(nextLeg: false),
              onExit: widget.host.exitToHub,
            ),
          ),
      ],
    );
  }

  Widget _buildSeatCard(int seatIdx) {
    final p = _engine.seats[seatIdx];
    if (p == null) {
      return Container(
        decoration: BoxDecoration(
          color: HubTheme.cabinSurface.withValues(alpha: 0.5),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: HubTheme.cabinBorder),
        ),
        child: const Center(
          child: Text(
            '다음 승객 탑승 중...',
            style: TextStyle(fontSize: 12, color: HubTheme.mist),
          ),
        ),
      );
    }

    final ratio = p.patienceRatio;
    final barColor = ratio > 0.5
        ? HubTheme.emerald
        : (ratio > 0.25 ? HubTheme.gold : HubTheme.danger);

    return GestureDetector(
      key: ValueKey('tycoon_seat_$seatIdx'),
      onTap: () => _handleEventFeedback(_engine.servePassengerDirectly(seatIdx)),
      child: Container(
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
        decoration: BoxDecoration(
          color: HubTheme.cabinCard,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: p.isVip
                ? HubTheme.gold.withValues(alpha: 0.85)
                : HubTheme.cabinBorder,
            width: p.isVip ? 1.6 : 1.0,
          ),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Row(
              children: [
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: p.isVip ? HubTheme.gold : HubTheme.cabinSurface,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    p.isVip ? 'VIP ${p.seatCode}' : '좌석 ${p.seatCode}',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w900,
                      color: p.isVip ? HubTheme.cabinBg : HubTheme.cream,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(999),
                    child: LinearProgressIndicator(
                      value: ratio,
                      minHeight: 7,
                      backgroundColor: HubTheme.cabinBg,
                      color: barColor,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                for (final entry in p.items)
                  Expanded(
                    child: Container(
                      margin: const EdgeInsets.only(right: 6),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: entry.served
                            ? HubTheme.emerald.withValues(alpha: 0.16)
                            : Color(entry.item.colorValue)
                                .withValues(alpha: 0.16),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: entry.served
                              ? HubTheme.emerald
                              : Color(entry.item.colorValue)
                                  .withValues(alpha: 0.65),
                        ),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            entry.served
                                ? Icons.check_circle_rounded
                                : _iconForItem(entry.item),
                            size: 16,
                            color: entry.served
                                ? HubTheme.emerald
                                : Color(entry.item.colorValue),
                          ),
                          const SizedBox(width: 4),
                          Flexible(
                            child: Text(
                              entry.item.koreanName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w800,
                                decoration: entry.served
                                    ? TextDecoration.lineThrough
                                    : null,
                                color: entry.served
                                    ? HubTheme.emerald
                                    : HubTheme.cream,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildOvenSlot(int index) {
    final oven = _engine.ovens[index];
    final isReady = oven.isReady;
    final item = oven.item;

    return GestureDetector(
      key: ValueKey('tycoon_oven_$index'),
      onTap: () {
        if (isReady) {
          _handleEventFeedback(_engine.serveFromOven(index));
        }
      },
      onLongPress: () {
        if (!oven.isEmpty) {
          widget.host.playSfx(GameSfx.tap);
          setState(() => _engine.discardOven(index));
        }
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 140),
        height: 60,
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        decoration: BoxDecoration(
          color: isReady
              ? HubTheme.emerald.withValues(alpha: 0.22)
              : HubTheme.cabinSurface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: isReady
                ? HubTheme.emerald
                : (item != null
                    ? Color(item.colorValue)
                    : HubTheme.cabinBorder),
            width: isReady ? 1.8 : 1.0,
          ),
        ),
        child: item == null
            ? Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(
                    Icons.microwave_rounded,
                    size: 18,
                    color: HubTheme.mist,
                  ),
                  Text(
                    '오븐 ${index + 1} 대기',
                    style: const TextStyle(fontSize: 10, color: HubTheme.mist),
                  ),
                ],
              )
            : Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        _iconForItem(item),
                        size: 15,
                        color: isReady
                            ? HubTheme.emerald
                            : Color(item.colorValue),
                      ),
                      const SizedBox(width: 4),
                      Flexible(
                        child: Text(
                          isReady ? '${item.koreanName} 서빙!' : item.koreanName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w900,
                            color: isReady ? HubTheme.emerald : HubTheme.cream,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 5),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(999),
                    child: LinearProgressIndicator(
                      value: oven.progress,
                      minHeight: 5,
                      backgroundColor: HubTheme.cabinBg,
                      color: isReady
                          ? HubTheme.emerald
                          : Color(item.colorValue),
                    ),
                  ),
                ],
              ),
      ),
    );
  }

  Widget _buildActionButton({
    required Key key,
    required CabinMenuItem item,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    final c = Color(item.colorValue);
    return Material(
      color: c.withValues(alpha: 0.16),
      borderRadius: BorderRadius.circular(13),
      child: InkWell(
        key: key,
        onTap: onTap,
        borderRadius: BorderRadius.circular(13),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 4),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(13),
            border: Border.all(color: c.withValues(alpha: 0.55)),
          ),
          child: Column(
            children: [
              Icon(_iconForItem(item), color: c, size: 20),
              const SizedBox(height: 2),
              Text(
                item.koreanName,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  color: HubTheme.cream,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildLobbyOrSummaryOverlay() {
    final isSummary = _engine.isFlightSummary;
    return Positioned.fill(
      child: ColoredBox(
        color: HubTheme.cabinBg.withValues(alpha: 0.88),
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Container(
                width: 340,
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: HubTheme.cabinCard,
                  borderRadius: BorderRadius.circular(26),
                  border: Border.all(
                    color: HubTheme.gold.withValues(alpha: 0.65),
                    width: 1.4,
                  ),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      isSummary
                          ? Icons.flight_land_rounded
                          : Icons.restaurant_rounded,
                      color: HubTheme.gold,
                      size: 40,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      isSummary
                          ? 'LEG ${_engine.legNumber} 서빙 완료!'
                          : '기내식 타이쿤 · LEG ${_engine.legNumber}',
                      style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w900,
                        color: HubTheme.cream,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      _engine.currentRouteName,
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: HubTheme.gold,
                      ),
                    ),
                    if (isSummary) ...[
                      const SizedBox(height: 12),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          color: HubTheme.cabinSurface,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: HubTheme.cabinBorder),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceAround,
                          children: [
                            _miniStat('이번 매출', '\$${_engine.flightRevenue}'),
                            _miniStat('서빙 완료', '${_engine.passengersServed}명'),
                            _miniStat('누적 보유금', '\$${_engine.walletCash}'),
                          ],
                        ),
                      ),
                    ],
                    const SizedBox(height: 14),
                    // Galley Upgrade Shop
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          '기내 주방 업그레이드',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w800,
                            color: HubTheme.cream,
                          ),
                        ),
                        Text(
                          '보유 \$${_engine.walletCash}',
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w900,
                            color: HubTheme.emerald,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    for (final kind in GalleyUpgradeKind.values)
                      _buildUpgradeRow(kind),
                    const SizedBox(height: 14),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton.icon(
                        key: const ValueKey('tycoon_start_btn'),
                        onPressed: () => _startLeg(nextLeg: isSummary),
                        style: FilledButton.styleFrom(
                          backgroundColor: HubTheme.gold,
                          foregroundColor: HubTheme.cabinBg,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        icon: const Icon(Icons.play_arrow_rounded),
                        label: Text(
                          isSummary
                              ? '다음 노선 출발 (LEG ${_engine.legNumber + 1})'
                              : '기내식 서빙 시작!',
                          style: const TextStyle(
                            fontWeight: FontWeight.w900,
                            fontSize: 15,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 6),
                    TextButton(
                      onPressed: widget.host.exitToHub,
                      child: const Text(
                        '허브로 돌아가기',
                        style: TextStyle(color: HubTheme.mist),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _miniStat(String label, String val) => Column(
        children: [
          Text(
            val,
            style: const TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w900,
              color: HubTheme.gold,
            ),
          ),
          Text(
            label,
            style: const TextStyle(fontSize: 10, color: HubTheme.mist),
          ),
        ],
      );

  Widget _buildUpgradeRow(GalleyUpgradeKind kind) {
    final lv = _engine.upgradeLevel(kind);
    final isMax = lv >= kind.maxLevel;
    final cost = _engine.upgradeCost(kind);
    final affordable = _engine.canBuyUpgrade(kind);

    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: HubTheme.cabinSurface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: HubTheme.cabinBorder),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${kind.title} Lv.$lv/${kind.maxLevel}',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    color: HubTheme.cream,
                  ),
                ),
                Text(
                  kind.description,
                  style: const TextStyle(fontSize: 10, color: HubTheme.mist),
                ),
              ],
            ),
          ),
          FilledButton(
            onPressed: affordable ? () => _buyUpgrade(kind) : null,
            style: FilledButton.styleFrom(
              backgroundColor: HubTheme.emerald,
              foregroundColor: HubTheme.cabinBg,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              minimumSize: const Size(64, 32),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            child: Text(
              isMax ? 'MAX' : '\$$cost',
              style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w900),
            ),
          ),
        ],
      ),
    );
  }
}
