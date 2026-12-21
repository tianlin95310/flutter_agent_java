import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_lib_common/main.dart';

class PageSplash extends ConsumerStatefulWidget {
  const PageSplash({super.key});

  @override
  ConsumerState<ConsumerStatefulWidget> createState() {
    return PageSplashState();
  }
}

class PageSplashState extends BaseStateRP<PageSplash> {
  late final Timer _timer;

  int _durationTime = 3;

  @override
  void initState() {
    super.initState();
    addListener(
      _timer = Timer.periodic(Duration(seconds: 1), (timer) {
        _durationTime--;
        if (_durationTime <= 0) {
          _timer.cancel();
          context.replace('/home');
          // Navigator.
        }
      }),
    );
  }

  @override
  Widget getBody(BuildContext context) {
    return Material(child: Center(child: Text('Welcome')));
  }
}
