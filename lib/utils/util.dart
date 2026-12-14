import 'package:flutter_lib_common/main.dart';

class Utils {
  // 生成 32 位（无横线）UUID
  static String generate32Uuid() {
    return const Uuid().v4().replaceAll('-', '');
  }
}