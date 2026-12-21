import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_agent_java/agent/model/hive.dart';
import 'package:flutter_agent_java/agent/view/ui.dart';
import 'package:flutter_agent_java/setting/tool-setting.dart';
import 'package:flutter_agent_java/splash.dart';
import 'package:flutter_lib_common/main.dart';
import 'package:flutter_lib_common/store/main.dart';
import 'package:flutter_lib_common/themes/main-riverpod-m3.dart';

import 'setting/model-setting.dart';

final rootNavigatorKey = GlobalKey<NavigatorState>();

// 定义路由实例
final GoRouter router = GoRouter(
  navigatorKey: rootNavigatorKey,
  routes: [
    GoRoute(path: '/', builder: (BuildContext context, GoRouterState state) => const PageSplash()),
    GoRoute(
      path: '/home', // 定义带路径参数的路由
      builder: (BuildContext context, GoRouterState state) {
        // 获取路径参数
        // final id = state.pathParameters['id']!;
        return HomePage();
      },
    ),
    GoRoute(path: '/setting', builder: (BuildContext context, GoRouterState state) => ModelSetting()),
    GoRoute(path: '/tools', builder: (BuildContext context, GoRouterState state) => ToolSetting()),
  ],
  // 配置 404 错误页
  // errorBuilder: (context, state) => const ErrorScreen(),
);

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await HiveModel.init();
  final appConfig = {'seedColor': await StoreUtil.getValue('seedColor') ?? TLThemesRPM3.defaultColor.toARGB32()};
  // 错误处理
  if (kReleaseMode) {
    FlutterError.onError = (details) {
      debugPrint('FlutterError onError details = $details');
      // 上报崩溃
    };
  }
  runApp(MyAppRiverPod(appConfig, router));
}
