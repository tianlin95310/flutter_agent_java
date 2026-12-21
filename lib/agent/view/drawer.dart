import 'package:flutter/material.dart';
import 'package:flutter_lib_common/main.dart';

import '../model/hive.dart';
import '../model/vo.dart';
import '../tools/system_tool.dart';

class DrawerLayout extends ConsumerStatefulWidget {
  final void Function(ChatTaskVo vo) onSelect;

  const DrawerLayout(this.onSelect, this.onDelete, {super.key});

  @override
  ConsumerState<ConsumerStatefulWidget> createState() {
    return DrawerLayoutState();
  }

  final void Function(ChatTaskVo item) onDelete;
}

class DrawerLayoutState extends ConsumerState<DrawerLayout> {
  late List<ChatTaskVo> _historyList;

  DrawerLayoutState();

  @override
  void initState() {
    super.initState();
  }

  @override
  Widget build(BuildContext context) {
    // 这里需要watch以获取更新
    _historyList = ref.watch(allChatTaskProvider).map((item) => ChatTaskVo.fromPo(item)).toList();
    debugPrint('_historyList = ${_historyList.length}');
    return Drawer(
      child: ListView(
        children: [
          DrawerHeader(
            decoration: BoxDecoration(
              gradient: LinearGradient(colors: [Theme.of(context).colorScheme.primary, Theme.of(context).colorScheme.onPrimary]),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Row(mainAxisAlignment: MainAxisAlignment.end, children: []),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    Tooltip(
                      message: '工具设置',
                      child: IconButton(
                        onPressed: () {
                          goRouter('/tools');
                        },
                        icon: Icon(Icons.calculate),
                      ),
                    ),
                    Tooltip(
                      message: '系统设置',
                      child: IconButton(
                        onPressed: () {
                          goRouter('/setting');
                        },
                        icon: Icon(Icons.settings),
                      ),
                    ),
                    Tooltip(
                      message: '搜索',
                      child: SearchAnchor(
                        isFullScreen: true,
                        viewHintText: '历史搜索',
                        dividerColor: Theme.of(context).colorScheme.outline.withAlpha(0x4F),
                        builder: (BuildContext context, SearchController controller) {
                          return IconButton(onPressed: controller.openView, icon: Icon(Icons.manage_search));
                        },
                        suggestionsBuilder: (BuildContext context, SearchController controller) {
                          return <Widget>[
                            ..._historyList
                                .where((vo) {
                                  final charts = vo.voItems;
                                  String title = '';
                                  if (charts.isNotEmpty) {
                                    title = charts.first.content;
                                  }
                                  return [vo.brief, title].any((item) => item.contains(controller.text));
                                })
                                .map((item) => getItem(item, showAction: false)),
                          ];
                        },
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          ..._historyList.map((item) => getItem(item, showAction: true)),
        ],
      ),
    );
  }

  Widget getItem(ChatTaskVo item, {bool showAction = false}) {
    final charts = item.voItems;
    String title = item.brief;
    if (charts.isNotEmpty) {
      title = charts.first.content;
    }
    return ListTile(
      title: Text(title),
      minTileHeight: 32,
      visualDensity: const VisualDensity(vertical: -4),
      minVerticalPadding: 4,
      subtitle: Text(item.updateTime.toString().substring(0, 19)),
      onTap: () {
        Throttler(interval: Duration(seconds: 2)).call(() {
          widget.onSelect.call(item);
          Navigator.pop(context);
        });
      },
      trailing: showAction
          ? PopupMenuButton(
              onSelected: (value) {
                if (value == 'delete') {
                  ref.read(allChatTaskProvider.notifier).remove(item.tid);
                  widget.onDelete.call(item);
                }
              },
              itemBuilder: (context) => [
                PopupMenuItem(value: 'edit', height: 30, child: Text('标记')),
                PopupMenuItem(value: 'delete', height: 30, child: Text('删除')),
              ],
            )
          : null,
    );
  }
}
