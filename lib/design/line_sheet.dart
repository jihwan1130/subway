import 'package:flutter/material.dart';

import '../data/seoul_subway.dart';
import 'consumer_ui.dart';
import 'tokens.dart';

/// 호선·역 고르기 창이 올라오는 높이 (화면 높이에 대한 비율). 두 창이 같이 쓴다.
const double pickerSheetHeight = 0.68;

/// 호선·역·방향 고르기 창의 제목 크기. 메인 화면 제목(34)보다 5 작다.
const double pickerSheetTitleSize = 29;

/// 호선 고르기 창 (노선도에서 쓴다).
///
/// [selected] 는 지금 골라져 있는 호선, [riding] 은 '이용 중'을 붙일 호선 (apiLineName).
Future<SubwayLine?> showLineSheet(
  BuildContext context, {
  required String title,
  String? selected,
  String? riding,
}) {
  // 지선은 본선과 이름이 같으므로 이름마다 하나만 보여준다.
  final unique = <String, SubwayLine>{};
  for (final line in SeoulSubway.all) {
    unique.putIfAbsent(line.apiLineName, () => line);
  }
  return showModalBottomSheet<SubwayLine>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (context) => SafeArea(
      child: SizedBox(
        height: MediaQuery.sizeOf(context).height * pickerSheetHeight,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppTokens.gutter,
                0,
                AppTokens.gutter,
                AppTokens.s16,
              ),
              child: ConsumerTitle(
                title,
                singleLine: true,
                fontSize: pickerSheetTitleSize,
              ),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(
                  AppTokens.gutter,
                  0,
                  AppTokens.gutter,
                  AppTokens.s16,
                ),
                children: <Widget>[
                  for (final line in unique.values)
                    Padding(
                      padding: const EdgeInsets.only(bottom: AppTokens.s8),
                      child: SoftPanel(
                        padding: 0,
                        selected: line.apiLineName == selected,
                        child: AppRow(
                          key: ValueKey('line-${line.apiLineName}'),
                          leading: LineDot(line.badge, line.color, size: 30),
                          title: line.apiLineName,
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: <Widget>[
                              if (line.apiLineName == riding) ...<Widget>[
                                Text(
                                  '이용 중',
                                  style: AppType.caption.copyWith(
                                    color: AppTokens.of(context).inkSub,
                                  ),
                                ),
                                const SizedBox(width: AppTokens.s8),
                              ],
                              SelectDot(selected: line.apiLineName == selected),
                            ],
                          ),
                          onTap: () => Navigator.pop(context, line),
                        ),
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
