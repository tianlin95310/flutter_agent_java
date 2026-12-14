import 'package:flutter_agent_java/agent/model/vo.dart';
import 'package:flutter_lib_common/main.dart';
import 'package:hive_ce_flutter/hive_flutter.dart';

import './hive/hive_registrar.g.dart';
import 'hive/entity.dart';

class HiveModel extends Notifier<List<ChatTaskPo>> {
  static const boxName = 'chat_history';

  static Future init() async {
    await Hive.initFlutter();
    // 一行注册所有适配器
    Hive.registerAdapters(); // 来自 HiveRegistrar 扩展
    await Hive.openBox<ChatTaskPo>(boxName);
  }

  List<ChatTaskPo> getAll() {
    final box = ref.read(hiveBoxProvider);
    final allList = box.values.toList();
    // [int compare(E a, E b)?] 成为位置可选参数
    allList.sort((a, b) => b.updateTime.compareTo(a.updateTime));
    return allList;
  }

  Future<void> put(ChatTaskPo t) async {
    final box = ref.read(hiveBoxProvider);
    await box.put(t.tid, t);
    state = getAll();
  }

  Future<void> remove(String tid) async {
    final box = ref.read(hiveBoxProvider);
    await box.delete(tid);
    state = getAll();
  }

  @override
  List<ChatTaskPo> build() {
    return getAll();
  }
}

final hiveBoxProvider = Provider<Box<ChatTaskPo>>((ref) {
  return Hive.box<ChatTaskPo>(HiveModel.boxName);
});

final allChatTaskProvider = NotifierProvider<HiveModel, List<ChatTaskPo>>(HiveModel.new);
