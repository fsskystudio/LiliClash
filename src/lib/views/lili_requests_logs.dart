import 'package:fl_clash/ui/icons/icons.dart';
import 'package:fl_clash/views/connection/requests.dart';
import 'package:fl_clash/views/lili_tools_extra.dart';
import 'package:fl_clash/views/logs.dart';
import 'package:fl_clash/widgets/widgets.dart';
import 'package:flutter/widgets.dart';

/// 请求/日志收口：一个入口，默认报错抽屉，Tab 切完整日志和连接。
class LiliRequestsLogsView extends StatefulWidget {
  const LiliRequestsLogsView({super.key});

  @override
  State<LiliRequestsLogsView> createState() => _LiliRequestsLogsViewState();
}

class _LiliRequestsLogsViewState extends State<LiliRequestsLogsView> {
  static const _labels = ['报错抽屉', '完整日志', '连接'];
  static const _glyphs = [
    AppGlyphs.warning,
    AppGlyphs.logs,
    AppGlyphs.connections,
  ];

  var _index = 0;
  final _visited = <int>{0};

  Widget _tabBody(int index) => switch (index) {
    0 => const LiliErrorDrawerView(embedded: true),
    1 => const LogsView(embedded: true),
    _ => const RequestsView(embedded: true),
  };

  Widget _tabBar(BuildContext context) {
    final colorScheme = context.colorScheme;
    final muted = colorScheme.onSurface.withValues(alpha: 0.55);
    return Padding(
      padding: EdgeInsets.fromLTRB(
        context.listInsets.margin,
        4,
        context.listInsets.margin,
        12,
      ),
      child: DecoratedBox(
        decoration: ShapeDecoration(
          shape: AppShape.full.copyWith(
            side: BorderSide(color: colorScheme.onSurface, width: 1.5),
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.all(3),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final segmentWidth = constraints.maxWidth / _labels.length;
              return Stack(
                children: [
                  AnimatedPositioned(
                    duration: const Duration(milliseconds: 250),
                    curve: Curves.easeOutCubic,
                    left: _index * segmentWidth,
                    top: 0,
                    width: segmentWidth,
                    height: 38,
                    child: DecoratedBox(
                      decoration: ShapeDecoration(
                        shape: AppShape.full.copyWith(
                          side: BorderSide(
                            color: colorScheme.onSurface,
                            width: 2,
                          ),
                        ),
                      ),
                    ),
                  ),
                  Row(
                    children: [
                      for (var i = 0; i < _labels.length; i++)
                        Expanded(
                          child: Semantics(
                            button: true,
                            selected: i == _index,
                            label: _labels[i],
                            child: GestureDetector(
                              behavior: HitTestBehavior.opaque,
                              onTap: () => setState(() {
                                _index = i;
                                _visited.add(i);
                              }),
                              child: SizedBox(
                                height: 38,
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  spacing: 6,
                                  children: [
                                    GlyphIcon(
                                      _glyphs[i],
                                      size: 16,
                                      color: i == _index
                                          ? colorScheme.onSurface
                                          : muted,
                                    ),
                                    AnimatedDefaultTextStyle(
                                      duration: const Duration(
                                        milliseconds: 250,
                                      ),
                                      style: AppTextStyle.footnote
                                          .of(context)
                                          .copyWith(
                                            fontWeight: i == _index
                                                ? FontWeight.w800
                                                : FontWeight.w500,
                                            color: i == _index
                                                ? colorScheme.onSurface
                                                : muted,
                                          ),
                                      child: Text(_labels[i]),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      title: '请求/日志',
      header: _tabBar(context),
      body: Stack(
        fit: StackFit.expand,
        children: [
          for (final i in _visited)
            Offstage(
              offstage: i != _index,
              child: ExcludeFocus(
                excluding: i != _index,
                child: TickerMode(
                  enabled: i == _index,
                  child: AnimatedOpacity(
                    duration: const Duration(milliseconds: 220),
                    opacity: i == _index ? 1 : 0,
                    child: _tabBody(i),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
