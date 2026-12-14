// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'adapter.dart';

// **************************************************************************
// AdaptersGenerator
// **************************************************************************

class ChatItemPoAdapter extends TypeAdapter<ChatItemPo> {
  @override
  final typeId = 0;

  @override
  ChatItemPo read(BinaryReader reader) {
    final numOfFields = reader.readByte();
    dynamic field0, field1, field2, field3, field4, field5, field6;
    for (var i = 0; i < numOfFields; i++) {
      switch (reader.readByte()) {
        case 0:
          field0 = reader.read();
        case 1:
          field1 = reader.read();
        case 2:
          field2 = reader.read();
        case 3:
          field3 = reader.read();
        case 4:
          field4 = reader.read();
        case 5:
          field5 = reader.read();
        case 6:
          field6 = reader.read();
        default:
          reader.read();
      }
    }
    return ChatItemPo()
      ..type = (field0 as num).toInt()
      ..actor = field1 as String
      ..reasoningContent = field2 as String
      ..content = field3 as String
      ..reasonEnd = field4 as bool
      ..createdAt = field5 as DateTime
      ..updateTime = field6 as DateTime;
  }

  @override
  void write(BinaryWriter writer, ChatItemPo obj) {
    writer
      ..writeByte(7)
      ..writeByte(0)
      ..write(obj.type)
      ..writeByte(1)
      ..write(obj.actor)
      ..writeByte(2)
      ..write(obj.reasoningContent)
      ..writeByte(3)
      ..write(obj.content)
      ..writeByte(4)
      ..write(obj.reasonEnd)
      ..writeByte(5)
      ..write(obj.createdAt)
      ..writeByte(6)
      ..write(obj.updateTime);
  }

  @override
  int get hashCode => typeId.hashCode;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ChatItemPoAdapter &&
          runtimeType == other.runtimeType &&
          typeId == other.typeId;
}

class ChatTaskPoAdapter extends TypeAdapter<ChatTaskPo> {
  @override
  final typeId = 1;

  @override
  ChatTaskPo read(BinaryReader reader) {
    final numOfFields = reader.readByte();
    dynamic field0, field1, field2, field3, field4;
    for (var i = 0; i < numOfFields; i++) {
      switch (reader.readByte()) {
        case 0:
          field0 = reader.read();
        case 1:
          field1 = reader.read();
        case 2:
          field2 = reader.read();
        case 3:
          field3 = reader.read();
        case 4:
          field4 = reader.read();
        default:
          reader.read();
      }
    }
    return ChatTaskPo()
      ..tid = field0 as String
      ..brief = field1 as String
      ..chatList = (field2 as List).cast<ChatItemPo>()
      ..createdAt = field3 as DateTime
      ..updateTime = field4 as DateTime;
  }

  @override
  void write(BinaryWriter writer, ChatTaskPo obj) {
    writer
      ..writeByte(5)
      ..writeByte(0)
      ..write(obj.tid)
      ..writeByte(1)
      ..write(obj.brief)
      ..writeByte(2)
      ..write(obj.chatList)
      ..writeByte(3)
      ..write(obj.createdAt)
      ..writeByte(4)
      ..write(obj.updateTime);
  }

  @override
  int get hashCode => typeId.hashCode;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ChatTaskPoAdapter &&
          runtimeType == other.runtimeType &&
          typeId == other.typeId;
}
