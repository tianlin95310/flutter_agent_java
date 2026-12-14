import 'dart:ui';

import 'package:flutter_agent_java/main.dart';
import 'package:flutter_lib_common/main.dart';
import 'package:flutter_lib_common/themes/main-riverpod-m3.dart';
import 'package:langchain/langchain.dart';

import '../model/vo.dart';

class ToolWrapper {
  final Function? _onProgress;

  ToolWrapper(this._onProgress, {this._ref});

  final Ref? _ref;

  StringTool goRouterTool() {
    final routeTool = StringTool.fromFunction(
      name: 'go_router',
      description: '根据用户输入的路径或者描述推测路由路径，跳转到指定的页面',
      inputDescription: '要跳转的目标路径，例如 /setting，跳转至设置界面，路径必须要/开头',
      func: (String path) async {
        return ToolBody.goRouterBody(_onProgress, path);
      },
      handleToolError: (ToolException te) {
        return '工具调用异常-$te';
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
        _onProgress?.call(ChatItemVo()..reasoningContent = '正在执行currentTimeTool工具\n');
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
        print('hex = $hex');
        var h = hex.replaceFirst('#', '');
        if (h.length == 6) h = 'FF$h'; // 6 位补全不透明 alpha
        if (h.length != 8) throw ToolException(message: 'hex 必须是 6 或 8 位: $hex');
        _onProgress?.call(ChatItemVo()..reasoningContent = '正在修改应用的主题颜色 $hex \n');
        int colorValue = int.parse(h, radix: 16);
        _ref?.read(themeNotifierProvider.notifier).seedColor = Color(colorValue);
        return '主题设置成功';
      },
      getInputFromJson: (json) {
        print('json = $json');
        if (json.isEmpty) {
          throw ToolException(message: '大模型未生成颜色参数，请检查工具描述或重试');
        }
        final value = json['color_value'] ?? json['input']; // 或 'color_value'
        return value;
      },
    );
  }
}

class ToolBody {
  /// 判断路由能否跳转
  static bool _canNavigate(String location) {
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
  static String goRouterBody(Function? onProgress, String path) {
    String msg = 'func called with path: $path\n';
    print(msg);
    onProgress?.call(ChatItemVo()..reasoningContent = msg);
    final context = rootNavigatorKey.currentContext;
    if (context == null) {
      return '无法获取 Navigator context，不支持跳转';
    }
    final canGo = _canNavigate(path);
    if (canGo) {
      // context.go(path);
      context.push(path);
      return '已跳转到 $path';
    } else {
      return '$path 路由界面不存在，请给出合适的路由名称';
    }
  }
}
