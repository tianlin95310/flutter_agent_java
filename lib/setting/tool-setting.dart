import 'package:flutter/material.dart';
import 'package:flutter_agent_java/agent/tools/ffmpeg_tools.dart';
import 'package:flutter_agent_java/agent/tools/system_tool.dart';
import 'package:flutter_lib_common/main.dart';

class ToolSetting extends ConsumerStatefulWidget {
  const ToolSetting({super.key});

  @override
  ConsumerState<ConsumerStatefulWidget> createState() {
    return ToolSettingState();
  }
}

class ToolSettingState extends BaseStateRP<ToolSetting> {
  List<Map> tools = [];

  @override
  void initState() {
    readingTools();
    super.initState();
  }

  void readingTools() {
    final systemTool = SystemTool(null, null);
    final ffmpegTool = FfmpegTool(null, null);
    tools = [
      {
        'title': 'systemTool',
        'description': '系统工具',
        'children': systemTool.toolSet().map((item) {
          return {'title': item.name, 'description': item.description};
        }).toList(),
      },
      ...ffmpegTool.buildFfmpegToolsByGroup().entries.map((entry) {
        return {
          'title': entry.key,
          'description': 'FFmpeg',
          'children': entry.value.map((item) {
            return {'title': item.name, 'description': item.description};
          }).toList(),
        };
      }),
    ];
    debugPrint('tools.group = ${tools.length}');
  }

  @override
  PreferredSizeWidget? getAppBar(BuildContext context) {
    return AppBar(title: Text('工具设置'),);
  }

  @override
  Widget getBody(BuildContext context) {
    return buildTree(tools);
  }

  Widget buildTree(List<Map> nodes) {
    return ListView.builder(
      physics: BouncingScrollPhysics(),
      shrinkWrap: true,
      itemCount: nodes.length,
      itemBuilder: (context, index) {
        final node = nodes[index];
        String title = node['title'];
        String description = node['description'];
        final children = (node['children'] ?? []) as List;
        if (children.isNotEmpty) {
          return ExpansionTile(
            leading: Checkbox(value: node['checked'] ?? true, onChanged: (value) {}, tristate: false),
            title: Text(title),
            // 子节点通过 Padding 增加左缩进，体现层级
            children: children.map<Widget>((child) {
              return Padding(padding: const EdgeInsets.only(left: 24), child: buildTree([child]));
            }).toList(),
          );
        } else {
          return ListTile(
            title: Text(title),
            subtitle: Text(description, style: Theme.of(context).textTheme.bodySmall),
            leading: Checkbox(value: node['checked'] ?? true, onChanged: (value) {}, tristate: false),
          );
        }
      },
    );
  }
}
