import '../../../utils/util.dart';

class ChatItemPo {
  int type = 1;
  String actor;
  String reasoningContent;
  String content;
  bool reasonEnd = false;

  DateTime createdAt = DateTime.now();

  DateTime updateTime = DateTime.now();

  ChatItemPo() : actor = '', reasoningContent = '', content = '';

  ChatItemPo.from(this.type, this.actor, this.reasoningContent, this.content, this.reasonEnd, this.createdAt, this.updateTime);
}

class ChatTaskPo {
  // 自带id，重复直接覆盖
  String tid;

  String brief;

  List<ChatItemPo> chatList = [];

  DateTime createdAt = DateTime.now();

  DateTime updateTime = DateTime.now();

  ChatTaskPo() : tid = Utils.generate32Uuid(), brief = '新任务';

  ChatTaskPo.from(this.tid, this.brief, this.chatList, this.createdAt, this.updateTime);
}
