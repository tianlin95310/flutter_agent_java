import 'package:flutter/material.dart';
import 'package:flutter_lib_common/main.dart';

import '../model/hive.dart';
import '../model/vo.dart';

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
  late List<ChatTaskVo> _chartItems;

  DrawerLayoutState();

  @override
  void initState() {
    super.initState();
  }

  @override
  Widget build(BuildContext context) {
    // 这里需要watch以获取更新
    _chartItems = ref.watch(allChatTaskProvider).map((item) => ChatTaskVo.fromPo(item)).toList();
    return Drawer(
      child: ListView(
        children: [
          DrawerHeader(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.start,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ElevatedButton(
                  onPressed: () {
                    final allChat = ref.read(allChatTaskProvider);
                    if (allChat.any((item) => item.chatList.isEmpty)) {
                      final firstEmpty = allChat.firstWhere((item) => item.chatList.isEmpty);
                      widget.onSelect.call(ChatTaskVo.fromPo(firstEmpty));
                      Navigator.pop(context);
                      return;
                    }
                    final hideModel = ref.read(allChatTaskProvider.notifier);
                    ChatTaskVo taskVo = ChatTaskVo.random();
                    hideModel.put(taskVo.toPo());
                    widget.onSelect.call(taskVo);
                    Navigator.pop(context);
                  },
                  child: Text('新开任务'),
                ),
              ],
            ),
          ),
          ..._chartItems.map((item) => getItem(item)),
        ],
      ),
    );
  }

  Widget getItem(ChatTaskVo item) {
    return ListTile(
      title: Text(item.brief),
      subtitle: Text(item.updateTime.toString().substring(0, 19)),
      onTap: (){
        widget.onSelect.call(item);
        Navigator.pop(context);
      },
      trailing: PopupMenuButton(
        onSelected: (value){
          if(value == 'delete') {
            ref.read(allChatTaskProvider.notifier).remove(item.tid);
            widget.onDelete.call(item);
          }
        },
        itemBuilder: (context) => [
          PopupMenuItem(value: 'edit', child: Text('标记')),
          PopupMenuItem(value: 'delete', child: Text('删除')),
        ],
      ),
    );
  }
}
