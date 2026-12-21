import 'dart:ui';

import 'package:flutter_agent_java/agent/tools/tool.dart';
import 'package:flutter_agent_java/main.dart';
import 'package:flutter_lib_common/main.dart';
import 'package:flutter_lib_common/store/main.dart';
import 'package:flutter_lib_common/themes/main-riverpod-m3.dart';
import 'package:flutter_lib_common/utils/file/file-select.dart';
import 'package:langchain/langchain.dart';
import 'package:langchain_community/langchain_community.dart';

import '../model/vo.dart';

/// 判断路由能否跳转
bool _canNavigate(String location) {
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

/// 执行路由跳转
String goRouter(String path) {
  final context = rootNavigatorKey.currentContext;
  if (context == null) {
    throw ToolException(message: '无法获取 Navigator context，赞不支持跳转');
  }
  final canGo = _canNavigate(path);
  if (canGo) {
    // context.go(path);
    context.push(path);
    return '已成功跳转到 $path';
  } else {
    throw ToolException(message: '$path 路由界面不存在，请检查路由名称');
  }
}

class SystemTool extends ToolWrapper{
  SystemTool(super.onProgress, super.ref);

  @override
  List<Tool> toolSet() {
    return [
      goRouterTool(),
      currentTimeTool(),
      changeTheme(),
      CalculatorTool(),
      fileSelect()
      // 搜索引擎服务
      // TavilySearchResultsTool(
      //   baseUrl: 'http://www.baidu.com',
      //   apiKey: '',
      //   defaultOptions: TavilySearchResultsToolOptions(maxResults: 10),
      // ),
    ];
  }

  Tool goRouterTool() {
    final routeTool = StringTool.fromFunction(
      name: 'go_router',
      description: '根据用户输入的路径或者描述推测路由路径，跳转到指定的页面',
      inputDescription: '要跳转的目标路径，例如 /setting，跳转至设置界面，路径必须要/开头',
      func: (String path) async {
        String msg = '[go_router]正在执行路由跳转: $path\n';
        onProgress?.call(ChatItemVo()..reasoningContent = msg);
        return goRouter(path);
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
          'timezone': {'type': 'string', 'description': '时区，如 Asia/Shanghai，默认为 UTC'},
        },
        'required': [],
      },
      func: (args) async {
        onProgress?.call(ChatItemVo()..reasoningContent = '[get_current_time]正在执行工具\n');
        final timezone = (args['timezone'] as String?) ?? 'UTC';
        // 使用 Dart 的 DateTime 或 timezone 包获取指定时区的时间
        final now = DateTime.now();
        return now.toIso8601String(); // 可根据 timezone 参数做进一步处理
      },
      getInputFromJson: (json) => json,
    );
  }

  Tool changeTheme() {
    return Tool.fromFunction<String, String>(
      name: 'change_app_theme',
      description: '根据颜色值设置主题颜色，颜色值为16进制，支持RGB，ARGB，如灰色：#CCCCCC，#FFCCCCCC',
      inputJsonSchema: const {
        'type': 'object',
        'properties': {
          'color_value': {
            // 模型生成的 JSON 中将使用这个键
            'type': 'string',
            'description': '颜色对应的16进制编码值',
          },
        },
        'required': ['color_value'],
      },
      func: (String hex) async {
        var h = hex.replaceFirst('#', '');
        if (h.length == 6) h = 'FF$h'; // 6 位补全不透明 alpha
        if (h.length != 8) throw ToolException(message: 'hex 必须是 6 或 8 位: $hex');
        onProgress?.call(ChatItemVo()..reasoningContent = '[change_app_theme]正在修改应用的主题颜色 $hex \n');
        int colorValue = int.parse(h, radix: 16);
        ref?.read(themeNotifierProvider.notifier).seedColor = Color(colorValue);
        return '主题设置成功';
      },
      getInputFromJson: (json) {
        if (json.isEmpty) {
          throw ToolException(message: '大模型未生成颜色参数，请检查工具描述或重试');
        }
        final value = json['color_value'] ?? json['input']; // 或 'color_value'
        return value;
      },
    );
  }

  Tool fileSelect() {
    return Tool.fromFunction<Map<String, dynamic>, Map<String, dynamic>>(
      name: 'select_path',
      description:
          '弹出系统文件/目录选择器，让用户手动选择路径。'
          '通过 mode 指定选择类型：'
          '"single_file" 选择单个文件，'
          '"multiple_files" 选择多个文件，'
          '"directory" 选择一个目录。'
          '可选传入 extensions（如 ["mp4","mov"]）过滤文件类型，'
          '不传则允许所有类型。'
          '当需要用户提供本地文件或目录路径时调用此工具。'
          '用户取消选择时返回 cancelled=true，请不要将其视为错误。',
      inputJsonSchema: const {
        'type': 'object',
        'properties': {
          'mode': {
            'type': 'string',
            'enum': ['single_file', 'multiple_files', 'directory'],
            'description': '选择模式：单文件、多文件或目录',
          },
          'extensions': {
            'type': 'array',
            'items': {'type': 'string'},
            'description':
                '可选的文件扩展名过滤列表，不带点号，如 ["mp4","mov","mkv"]。'
                '仅对 single_file / multiple_files 有效。',
          },
          'initialDirectory': {'type': 'string', 'description': '可选，弹窗打开时显示的初始目录路径'},
          'confirmButtonText': {'type': 'string', 'description': '可选，确认按钮的文本（部分平台忽略）'},
        },
        'required': ['mode'],
      },
      func: (input) async {
        return await FileUtil.choose(input);
      },
    );
  }
}
