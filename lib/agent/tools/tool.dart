import 'package:flutter_lib_common/main.dart';
import 'package:langchain/langchain.dart';

abstract class ToolWrapper {
  final Function? onProgress;
  final Ref? ref;

  ToolWrapper(this.onProgress, this.ref);

  List<Tool> toolSet();
}