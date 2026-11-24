import 'package:flutter_agent_java/main.dart';
import 'package:flutter_lib_common/main.dart';
import 'package:langchain/langchain.dart';

bool canNavigate(String location) {
  final context = rootNavigatorKey.currentContext;
  if (context == null) {
    return false;
  }
  final router = GoRouter.of(context);
  return router.routeInformationParser.configuration
      .findMatch(Uri.parse(location))
      .matches
      .isNotEmpty;
}

final routeTool = StringTool.fromFunction(
  name: 'go_router',
  description: '根据用户输入跳转到指定的页面',
  inputDescription: '要跳转的目标路径，例如 /setting',
  func: (String path) async {
    print('func called with path: $path');
    final context = rootNavigatorKey.currentContext;
    if (context == null) {
      return '无法获取 Navigator context';
    }
    if (canNavigate(path)) {
      context.push<String>(path);
      return '已跳转到 $path';
    } else {
      return '路由界面不存在';
    }
  },
  handleToolError: (ToolException te) {
    print('handleToolError');
    return '工具调用异常';
  },
);
