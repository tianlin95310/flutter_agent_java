import 'package:flutter/material.dart';
import 'package:flutter_lib_common/main.dart';

class ModelSetting extends ConsumerStatefulWidget {
  const ModelSetting({super.key});

  @override
  ConsumerState<ConsumerStatefulWidget> createState() {
    return ModelSettingState();
  }
}

class ModelSettingState extends BaseStateRP {
  @override
  Widget getBody(BuildContext context) {
    return Material(child: Center(child: Text('ModelSetting')),);
  }

}