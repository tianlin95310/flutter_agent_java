
import 'package:flutter/widgets.dart';

class ChatItem {
  int type = 1;
  String actor = '';
  String reasoningContent = '';
  String content = '';
  bool reasonEnd = false;
}

// 1. 定义一个自定义 Intent
class SubmitIntent extends Intent {
  const SubmitIntent();
}

class ErrorMsg {

}