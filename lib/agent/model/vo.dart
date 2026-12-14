import 'package:flutter/widgets.dart';
import 'package:flutter_agent_java/agent/model/hive/entity.dart';

import '../../utils/util.dart';

class ChatItemVo extends ChatItemPo {
  ChatItemVo();

  ChatItemPo toPo() {
    return ChatItemPo.from(type, actor, reasoningContent, content, reasonEnd, createdAt, updateTime);
  }

  factory ChatItemVo.fromPo(ChatItemPo po) {
    return ChatItemVo()
      ..type = po.type
      ..actor = po.actor
      ..reasoningContent = po.reasoningContent
      ..content = po.content
      ..reasonEnd = po.reasonEnd
      ..createdAt = po.createdAt
      ..updateTime = po.updateTime;
  }

  @override
  String toString() {
    return 'ChatItemVo{actor: $actor, reasoningContent: $reasoningContent, content: $content}';
  }
}

class ChatTaskVo extends ChatTaskPo {
  List<ChatItemVo> chartItems = [];

  ChatTaskVo();

  factory ChatTaskVo.fromPo(ChatTaskPo po) {
    return ChatTaskVo()
      ..tid = po.tid
      ..brief = po.brief
      ..createdAt = po.createdAt
      ..updateTime = po.updateTime
      ..chartItems = po.chatList.map((item) => ChatItemVo.fromPo(item)).toList();
  }

  ChatTaskPo toPo() {
    return ChatTaskPo.from(tid, brief, chartItems.map((item) => item.toPo()).toList(), createdAt, updateTime);
  }

  factory ChatTaskVo.random() {
    return ChatTaskVo()
      ..tid = Utils.generate32Uuid()
      ..brief = '新任务'
      ..chartItems = []
      ..createdAt = DateTime.now()
      ..updateTime = DateTime.now();
  }

  @override
  String toString() {
    return 'ChatTaskVo{cId: $tid, brief: $brief, chartItems = ${chartItems.length}';
  }
}

// 1. 定义一个自定义 Intent
class SubmitIntent extends Intent {
  const SubmitIntent();
}

class ErrorMsg {}
