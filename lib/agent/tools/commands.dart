enum CommandType { router, command, skill }

class CommandItem {
  CommandType type;
  late String typeString;
  String commandPath;
  String desc;

  CommandItem(this.type, this.commandPath, this.desc) : super() {
    if (type == CommandType.router) {
      typeString = '界面跳转';
    } else if (type == CommandType.command) {
      typeString = '指令';
    } else {
      typeString = '技能';
    }
  }

  @override
  String toString() {
    return desc.replaceFirst('指定', commandPath);
  }
}

final innerCommands = <CommandItem>[
  CommandItem(CommandType.router, '/setting', '跳转至系统设置界面'),
  CommandItem(.command, '/audio', '选择文件提取音频内容'),
];
