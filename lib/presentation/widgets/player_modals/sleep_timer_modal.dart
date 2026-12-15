import 'dart:ui';
import 'package:material_ui/material_ui.dart';
import '../../../data/services/sleep_timer_service.dart';

void showSleepTimerModal(
  BuildContext context, {
  required Color bgStart,
  required Color bgEnd,
  required Color accent,
  required Color textMain,
  required Color textSub,
  required Color buttonBg,
}) {
  int selectedHours = 0;
  int selectedMinutes = 30;

  showModalBottomSheet(
    context: context,
    backgroundColor: Colors.transparent,
    isScrollControlled: true,
    useSafeArea: true,
    // Geniş (yatay) ekranda modal ekrana yayılmasın, ortada toplu dursun.
    constraints: const BoxConstraints(maxWidth: 640),
    barrierColor: Colors.black.withValues(alpha: 0.3),
    builder: (ctx) {
      return StatefulBuilder(
        builder: (ctx, setModalState) {
          final isTimerActive = sleepTimerService.remainingTime.value != null;
          final mq = MediaQuery.of(ctx);
          final landscape = mq.size.width > mq.size.height;

          // ── PARÇALAR (dikey ve yatay düzen ortak kullanır) ──

          final Widget handle = Center(
            child: Container(
              margin: EdgeInsets.only(top: 12, bottom: landscape ? 10 : 20),
              width: 32,
              height: 3.5,
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.18),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          );

          final Widget header = Row(
            children: [
              Icon(Icons.bedtime_rounded, color: accent, size: 22),
              const SizedBox(width: 10),
              Text(
                "Sleep Timer",
                style: TextStyle(
                  color: textMain,
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  shadows: const [
                    Shadow(
                      color: Colors.black54,
                      blurRadius: 8,
                      offset: Offset(0, 2),
                    ),
                  ],
                ),
              ),
            ],
          );

          final Widget picker = SizedBox(
            height: 160,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                _buildTimePicker(
                  "hr",
                  selectedHours,
                  5,
                  (v) => setModalState(() => selectedHours = v),
                  textMain,
                  textSub,
                ),
                Padding(
                  padding: const EdgeInsets.only(bottom: 18),
                  child: Text(
                    ":",
                    style: TextStyle(
                      color: textMain.withValues(alpha: 0.5),
                      fontSize: 28,
                      fontWeight: FontWeight.w300,
                    ),
                  ),
                ),
                _buildTimePicker(
                  "min",
                  selectedMinutes,
                  59,
                  (v) => setModalState(() => selectedMinutes = v),
                  textMain,
                  textSub,
                ),
              ],
            ),
          );

          final Widget chips = Wrap(
            alignment: WrapAlignment.spaceEvenly,
            spacing: 8,
            runSpacing: 8,
            children: [5, 10, 15, 30, 60].map((min) {
              return GestureDetector(
                onTap: () => setModalState(() {
                  selectedHours = min ~/ 60;
                  selectedMinutes = min % 60;
                }),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 7,
                  ),
                  decoration: BoxDecoration(
                    color: buttonBg.withValues(alpha: 0.6),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
                  ),
                  child: Text(
                    min < 60 ? "${min}m" : "1h",
                    style: TextStyle(color: textSub, fontSize: 12),
                  ),
                ),
              );
            }).toList(),
          );

          final Widget buttons = Row(
            children: [
              if (isTimerActive) ...[
                Expanded(
                  child: GestureDetector(
                    onTap: () {
                      sleepTimerService.cancelTimer();
                      Navigator.pop(ctx);
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.1),
                        ),
                      ),
                      child: Center(
                        child: Text(
                          "Cancel",
                          style: TextStyle(
                            color: textSub,
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
              ],
              Expanded(
                flex: 2,
                child: GestureDetector(
                  onTap: () {
                    final total = selectedHours * 60 + selectedMinutes;
                    if (total > 0) {
                      sleepTimerService.startTimer(Duration(minutes: total));
                      Navigator.pop(ctx);
                    }
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    decoration: BoxDecoration(
                      color: accent.withValues(alpha: 0.85),
                      borderRadius: BorderRadius.circular(16),
                      boxShadow: [
                        BoxShadow(
                          color: accent.withValues(alpha: 0.35),
                          blurRadius: 16,
                          offset: const Offset(0, 6),
                        ),
                      ],
                    ),
                    child: Center(
                      child: Text(
                        isTimerActive ? "Update" : "Start",
                        style: TextStyle(
                          color: textMain,
                          fontSize: 14,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          );

          // ── DÜZEN ──
          final Widget content = landscape
              // Yatay: solda başlık + çark, sağda hazır süreler + butonlar.
              ? Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    handle,
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 28),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          Expanded(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [header, const SizedBox(height: 12), picker],
                            ),
                          ),
                          const SizedBox(width: 24),
                          Expanded(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                chips,
                                const SizedBox(height: 24),
                                buttons,
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                )
              // Dikey: önceki düzen.
              : Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    handle,
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 28),
                      child: header,
                    ),
                    const SizedBox(height: 28),
                    picker,
                    const SizedBox(height: 8),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 28),
                      child: chips,
                    ),
                    const SizedBox(height: 28),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 28),
                      child: buttons,
                    ),
                  ],
                );

          return ClipRRect(
            borderRadius: const BorderRadius.vertical(top: Radius.circular(32)),
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 30, sigmaY: 30),
              child: Container(
                padding: EdgeInsets.only(bottom: mq.padding.bottom + 24),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      bgStart.withValues(alpha: 0.78),
                      bgEnd.withValues(alpha: 0.95),
                    ],
                  ),
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(32),
                  ),
                  border: Border.all(color: Colors.white.withValues(alpha: 0.09)),
                ),
                // Çok kısa ekranlarda taşma yerine kaydırılabilsin.
                child: SingleChildScrollView(child: content),
              ),
            ),
          );
        },
      );
    },
  );
}

Widget _buildTimePicker(
  String label,
  int value,
  int max,
  ValueChanged<int> onChanged,
  Color textMain,
  Color textSub,
) {
  return Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      Text(
        label,
        style: TextStyle(
          color: textSub.withValues(alpha: 0.5),
          fontSize: 11,
          letterSpacing: 1,
        ),
      ),
      const SizedBox(height: 6),
      SizedBox(
        width: 80,
        height: 130,
        child: ListWheelScrollView.useDelegate(
          itemExtent: 44,
          perspective: 0.003,
          diameterRatio: 1.6,
          physics: const FixedExtentScrollPhysics(),
          controller: FixedExtentScrollController(initialItem: value),
          onSelectedItemChanged: onChanged,
          childDelegate: ListWheelChildBuilderDelegate(
            childCount: max + 1,
            builder: (context, index) {
              final isSelected = index == value;
              return Center(
                child: Text(
                  index.toString().padLeft(2, '0'),
                  style: TextStyle(
                    color: isSelected ? textMain : textSub.withValues(alpha: 0.3),
                    fontSize: isSelected ? 32 : 22,
                    fontWeight: isSelected ? FontWeight.bold : FontWeight.w300,
                  ),
                ),
              );
            },
          ),
        ),
      ),
    ],
  );
}
