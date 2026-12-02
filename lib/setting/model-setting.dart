import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_lib_common/main.dart';
import 'package:flutter_lib_common/widget/image-cut-view.dart';
import 'package:flutter_lib_common/store/main.dart';
class ModelSetting extends ConsumerStatefulWidget {
  const ModelSetting({super.key});

  @override
  ConsumerState<ConsumerStatefulWidget> createState() {
    return ModelSettingState();
  }
}

class ModelSettingState extends BaseStateRP {
  Uint8List? _uintList;

  @override
  void initState() {
    initAvatar();
    super.initState();
  }

  void initAvatar() async {
    String base64 = await StoreUtil.get('user-head');
    if (base64.isNotEmpty) {
      _uintList = base64Decode(base64);
    }
    setState(() {

    });
  }

  @override
  Widget getBody(BuildContext context) {
    return Material(
      child: Center(
        child: Column(
          children: [
            ListTile(
              title: Text('用户头像'),
              onTap: () async {
                final result = await ImageCutView.imagePicker(context);

                if (result != null) {
                  _uintList = result;

                  String base64 = base64Encode(result);
                  StoreUtil.set('user-head', base64);
                }
                setState(() {});
              },
              trailing: _uintList != null ? Image.memory(_uintList!) : null,
            ),
          ],
        ),
      ),
    );
  }
}
