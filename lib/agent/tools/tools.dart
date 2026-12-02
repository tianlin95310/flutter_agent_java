import 'package:flutter_agent_java/main.dart';
import 'package:flutter_lib_common/main.dart';
import 'package:langchain/langchain.dart';

import '../model/vo.dart';

bool canNavigate(String location) {
  final context = rootNavigatorKey.currentContext;
  if (context == null) {
    return false;
  }
  if (!location.startsWith('/')) {
    return false;
  }
  final router = GoRouter.of(context);
  RouteConfiguration routeConfiguration = router.routeInformationParser.configuration;
  Uri pathUrl = Uri.parse(location);
  RouteMatchList routeMatchList = routeConfiguration.findMatch(pathUrl);
  return routeMatchList.matches.isNotEmpty;
}

class ToolWrapper {
  final Function? _onProgress;

  ToolWrapper(this._onProgress);

  StringTool goRouterTool() {
    final routeTool = StringTool.fromFunction(
      name: 'go_router',
      description: '根据用户输入的路径或者描述推测路由路径，跳转到指定的页面',
      inputDescription: '要跳转的目标路径，例如 /setting，跳转至设置界面，路径必须要/开头',
      func: (String path) async {
        String msg = 'func called with path: $path\n';
        print(msg);
        _onProgress?.call(ChatItem()..reasoningContent = msg);
        final context = rootNavigatorKey.currentContext;
        if (context == null) {
          return '无法获取 Navigator context，不支持跳转';
        }
        final canGo = canNavigate(path);
        if (canGo) {
          context.push<String>(path);
          return '已跳转到 $path';
        } else {
          return '$path 路由界面不存在，请给出合适的路由名称';
        }
      },
      handleToolError: (ToolException te) {
        print('handleToolError');
        print(te);
        return '工具调用异常';
      },
    );

    return routeTool;
  }

  Tool currentTimeTool() {
    return Tool.fromFunction<Map<String, dynamic>, String>(
      name: 'get_current_time',
      description: '获取当前的日期和时间。当用户询问现在几点、今天的日期、星期几（周几）时使用此工具。',
      inputJsonSchema: const {
        'type': 'object',
        'properties': {
          'timezone': {
            'type': 'string',
            'description': '时区，如 Asia/Shanghai，默认为 UTC',
          },
        },
        'required': [],
      },
      func: (args) async {
        _onProgress?.call(ChatItem()..reasoningContent = '正在执行currentTimeTool工具\n');
        final timezone = (args['timezone'] as String?) ?? 'UTC';
        // 使用 Dart 的 DateTime 或 timezone 包获取指定时区的时间
        final now = DateTime.now();
        return now.toIso8601String(); // 可根据 timezone 参数做进一步处理
      },
      getInputFromJson: (json) => json,
    );
  }
}
