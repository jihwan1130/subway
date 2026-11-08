import 'package:flutter/material.dart';

import '../app/app_shell.dart';
import '../data/demo_trip.dart';
import '../data/seoul_subway.dart';
import '../design/components.dart';
import '../design/tokens.dart';

/// 노선 / 역 선택 시트.
/// 별도 화면이 아니라 기존 화면 위에 올라오는 선택 도구다.
Future<void> showLinePicker(BuildContext context) {
  return _showSheet(
    context,
    builder: (BuildContext sheetContext) => const _LinePickerBody(),
  );
}

Future<void> showStationPicker(BuildContext context) {
  return _showSheet(
    context,
    builder: (BuildContext sheetContext) => const _StationPickerBody(),
  );
}

Future<void> _showSheet(
  BuildContext context, {
  required WidgetBuilder builder,
}) {
  final AppTokens t = AppTokens.of(context);
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: t.surface,
    showDragHandle: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(
        top: Radius.circular(AppTokens.rCard),
      ),
    ),
    builder: (BuildContext sheetContext) => SafeArea(
      top: false,
      child: SizedBox(
        height: MediaQuery.of(sheetContext).size.height * 0.78,
        child: builder(sheetContext),
      ),
    ),
  );
}

class _SheetTitle extends StatelessWidget {
  const _SheetTitle({required this.text, this.subtitle});

  final String text;
  final String? subtitle;

  @override
  Widget build(BuildContext context) {
    final AppTokens t = AppTokens.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppTokens.gutter,
        0,
        AppTokens.gutter,
        AppTokens.s16,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(text, style: AppType.title.copyWith(color: t.ink)),
          if (subtitle != null) ...<Widget>[
            const SizedBox(height: 4),
            Text(subtitle!, style: AppType.caption.copyWith(color: t.inkSub)),
          ],
        ],
      ),
    );
  }
}

/// 서울 지하철 1~9호선 목록.
class _LinePickerBody extends StatelessWidget {
  const _LinePickerBody();

  @override
  Widget build(BuildContext context) {
    final AppTokens t = AppTokens.of(context);
    final TripState trip = TripScope.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        const _SheetTitle(
          text: '이용 노선',
          subtitle: '호선을 고르면 화면 색이 그 호선 색으로 바뀝니다.',
        ),
        Expanded(
          child: ListView.separated(
            padding: const EdgeInsets.fromLTRB(
              AppTokens.gutter,
              0,
              AppTokens.gutter,
              AppTokens.s24,
            ),
            itemCount: SeoulSubway.all.length,
            separatorBuilder: (_, _) => const SizedBox(height: AppTokens.s8),
            itemBuilder: (BuildContext context, int i) {
              final SubwayLine line = SeoulSubway.all[i];
              final bool selected = line.id == trip.line.id;
              return AppCard(
                selected: selected,
                padding: const EdgeInsets.symmetric(
                  horizontal: AppTokens.s16,
                  vertical: AppTokens.s12,
                ),
                onTap: () {
                  trip.selectLine(line);
                  Navigator.of(context).pop();
                },
                child: Row(
                  children: <Widget>[
                    LineBadge(
                      number: line.badge,
                      size: 34,
                      color: line.color,
                    ),
                    const SizedBox(width: AppTokens.s12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            line.name,
                            style:
                                AppType.stationMd.copyWith(color: t.ink),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            line.isLoop
                                ? '순환선 · ${line.stations.length}개 역'
                                : '${line.stations.first} ~ ${line.stations.last} · ${line.stations.length}개 역',
                            style:
                                AppType.caption.copyWith(color: t.inkSub),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: AppTokens.s8),
                    RadioMark(selected: selected),
                  ],
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

/// 선택한 호선의 역 목록 (탑승역 고르기).
class _StationPickerBody extends StatefulWidget {
  const _StationPickerBody();

  @override
  State<_StationPickerBody> createState() => _StationPickerBodyState();
}

class _StationPickerBodyState extends State<_StationPickerBody> {
  final TextEditingController _controller = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final AppTokens t = AppTokens.of(context);
    final TripState trip = TripScope.of(context);
    final List<String> stations = trip.line.stations
        .where((String s) => _query.isEmpty || s.contains(_query))
        .toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        _SheetTitle(
          text: '탑승한 역',
          subtitle: '${trip.line.name} · ${trip.line.stations.length}개 역',
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppTokens.gutter),
          child: SearchField(
            controller: _controller,
            hint: '역 이름을 입력해 주세요',
            onChanged: (String v) => setState(() => _query = v.trim()),
          ),
        ),
        const SizedBox(height: AppTokens.s12),
        Expanded(
          child: stations.isEmpty
              ? Center(
                  child: Text(
                    '"$_query" 와 맞는 역이 없어요',
                    style: AppType.body.copyWith(color: t.inkMuted),
                  ),
                )
              : ListView.separated(
                  padding: const EdgeInsets.fromLTRB(
                    AppTokens.gutter,
                    0,
                    AppTokens.gutter,
                    AppTokens.s24,
                  ),
                  itemCount: stations.length,
                  separatorBuilder: (_, _) =>
                      Divider(height: 1, color: t.border, thickness: t.borderWidth),
                  itemBuilder: (BuildContext context, int i) {
                    final String name = stations[i];
                    final bool selected = name == trip.boardingName;
                    return InkWell(
                      onTap: () {
                        trip.selectBoardingStation(name);
                        Navigator.of(context).pop();
                      },
                      child: Container(
                        constraints: const BoxConstraints(minHeight: 60),
                        alignment: Alignment.centerLeft,
                        child: Row(
                          children: <Widget>[
                            Expanded(
                              child: Text(
                                name,
                                style: AppType.stationMd.copyWith(
                                  color: t.ink,
                                  fontSize: 18,
                                ),
                              ),
                            ),
                            if (selected)
                              const StatusChip(
                                label: '탑승역',
                                icon: Icons.check,
                              ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }
}
