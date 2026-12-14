import 'package:hive_ce/hive_ce.dart';

import 'entity.dart';

//默认写法，build之前会报错
part 'adapter.g.dart';

@GenerateAdapters([AdapterSpec<ChatItemPo>(), AdapterSpec<ChatTaskPo>()])
class HiveAdapters {}

// dart run build_runner build --delete-conflicting-outputs