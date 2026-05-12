import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../services/monitoring_service.dart';
import '../../../theme/app_colors.dart';
import 'common.dart';

class WeeklyBars extends StatelessWidget {
  final List<WeeklyDay> data;

  const WeeklyBars({super.key, required this.data});

  @override
  Widget build(BuildContext context) {
    final maxVal = data.fold<int>(0, (acc, d) => math.max(acc, d.screenTime));
    int peakIdx = 0;
    for (int i = 0; i < data.length; i++) {
      if (data[i].screenTime > data[peakIdx].screenTime) peakIdx = i;
    }

    return SectionCard(
      title: 'This week',
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: data.asMap().entries.map((e) {
          final i = e.key;
          final day = e.value;
          final frac = maxVal > 0 ? day.screenTime / maxVal : 0.0;
          final isToday = day.isToday;
          final isPeak = i == peakIdx && day.screenTime > 0;

          final barColor = isToday
              ? AppColors.deepPurple
              : isPeak
                  ? AppColors.softTeal
                  : AppColors.deepPurple.withOpacity(0.18);

          return Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 3),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (isToday && day.screenTime > 0)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 4),
                      child: Text(
                        fmtMs(day.screenTime),
                        textAlign: TextAlign.center,
                        style: numStyle(
                          size: 9.5,
                          weight: FontWeight.w700,
                          color: AppColors.deepPurple,
                          letterSpacing: 0.1,
                        ),
                      ),
                    ),
                  TweenAnimationBuilder<double>(
                    duration: Duration(milliseconds: 420 + i * 60),
                    curve: Curves.easeOutCubic,
                    tween: Tween(begin: 0, end: frac),
                    builder: (_, v, __) => Container(
                      height: math.max(4, 84 * v),
                      decoration: BoxDecoration(
                        gradient: isToday
                            ? const LinearGradient(
                                begin: Alignment.topCenter,
                                end: Alignment.bottomCenter,
                                colors: [
                                  Color(0xFF7A6DB8),
                                  AppColors.deepPurple,
                                ],
                              )
                            : null,
                        color: isToday ? null : barColor,
                        borderRadius: BorderRadius.circular(6),
                        boxShadow: isToday
                            ? [
                                BoxShadow(
                                  color: AppColors.deepPurple.withOpacity(0.25),
                                  blurRadius: 6,
                                  offset: const Offset(0, 2),
                                ),
                              ]
                            : null,
                      ),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    day.dayLabel,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: isToday ? FontWeight.w700 : FontWeight.w400,
                      color: isToday
                          ? AppColors.deepPurple
                          : AppColors.secondaryText,
                    ),
                  ),
                ],
              ),
            ),
          );
        }).toList(),
      ),
    );
  }
}
