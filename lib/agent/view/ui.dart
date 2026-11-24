import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_agent_java/agent/viewmodel/main.dart';
import 'package:flutter_lib_common/main.dart';
import 'package:flutter_lib_common/mixin/ui-interaction.dart';

import '../model/vo.dart';

class HomePage extends ConsumerStatefulWidget {
  const HomePage({super.key});

  @override
  ConsumerState<ConsumerStatefulWidget> createState() {
    return HomeState();
  }
}

/// 导入import 'package:flutter_lib_common/main.dart';后，因为export语句，BaseStateRP 也被自动导入
class HomeState extends BaseStateRP {
  String _currentInput = '';

  final chatList = <ChatItem>[];

  int _inputMaxLines = 1;

  ScrollController? _controller;

  FocusNode? _focusNode;

  TextEditingController? _textEditingController;

  @override
  void initState() {
    super.initState();

    addListener(_focusNode = FocusNode());
    addListener(_controller = ScrollController());
    addListener(_textEditingController = TextEditingController());

    _focusNode?.addListener(() {
      if (_focusNode != null && _focusNode!.hasFocus) {
        print('_focusNode on');
        _inputMaxLines = 5;
      } else {
        print('_focusNode off');
        _inputMaxLines = 1;
      }
      setState(() {});
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    print('didChangeDependencies');
  }

  @override
  void didUpdateWidget(covariant ConsumerStatefulWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    print('didUpdateWidget');
  }

  @override
  Widget getBody(BuildContext context) {
    const duration = Duration(milliseconds: 200);
    return Padding(
      padding: const EdgeInsets.all(8.0),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          Expanded(
            child: ListView.builder(
              physics: BouncingScrollPhysics(),
              controller: _controller,
              padding: const EdgeInsetsGeometry.all(8),
              itemBuilder: (BuildContext context, int index) => getListItem(context, index),
              itemCount: chatList.length,
            ),
          ),
          Row(
            children: [
              Expanded(
                child: AnimatedSize(
                  duration: duration,
                  alignment: AlignmentGeometry.bottomStart,
                  child: Autocomplete<String>(
                    textEditingController: _textEditingController,
                    optionsViewOpenDirection: OptionsViewOpenDirection.up,
                    focusNode: _focusNode,
                    optionsBuilder: (TextEditingValue value) {
                      if (value.text.isEmpty) return const Iterable<String>.empty();
                      return ['/设置1', '/设置2'].where((item) => item.contains(value.text));
                    },
                    onSelected: (value) {
                      print('Autocomplete onSelected = ' + value);
                      _currentInput = value;
                    },
                    fieldViewBuilder:
                        (
                          BuildContext context,
                          TextEditingController textEditingController,
                          FocusNode focusNode,
                          VoidCallback onFieldSubmitted,
                        ) {
                          return getFieldView(context, textEditingController, focusNode, onFieldSubmitted);
                        },
                    optionsViewBuilder: (BuildContext context, AutocompleteOnSelected<String> onSelected, Iterable<String> options) {
                      return getOptionsView(context, onSelected, options);
                    },
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget getListItem(BuildContext context, int index) {
    final currentItem = chatList[index];

    return Padding(
      padding: const EdgeInsets.all(8.0),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: currentItem.type == 1 ? CrossAxisAlignment.end : CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.all(8.0),
                child: Icon(currentItem.type == 1 ? Icons.account_circle_rounded : Icons.android, color: Colors.blue),
              ),
              Flexible(
                child: Text(
                  currentItem.actor,
                  softWrap: true,
                  maxLines: 1,
                  overflow: TextOverflow.fade,
                  style: TextStyle(color: Colors.blue),
                ),
              ),
            ],
          ),
          GestureDetector(
            onTap: () {
              setState(() {
                currentItem.reasonEnd = !currentItem.reasonEnd;
              });
            },
            child: Text(
              currentItem.reasoningContent,
              style: TextStyle(color: Colors.grey, fontSize: 12),
              maxLines: currentItem.reasonEnd ? 2 : 999,
              overflow: TextOverflow.fade,
            ),
          ),
          Text(currentItem.content, style: TextStyle(color: Colors.grey.shade900, fontSize: 13)),
        ],
      ),
    );
  }

  Widget getFieldView(BuildContext context, TextEditingController control, FocusNode focusNode, VoidCallback onFieldSubmitted) {
    return Shortcuts(
      shortcuts: {LogicalKeySet(LogicalKeyboardKey.control): const SubmitIntent()},
      child: Actions(
        actions: {
          SubmitIntent: CallbackAction<SubmitIntent>(
            onInvoke: (intent) {
              // 在这里执行提交逻辑
              print('SubmitIntent onInvoke');
              return null;
            },
          ),
        },
        child: TextField(
          focusNode: focusNode,
          maxLines: _inputMaxLines,
          controller: control,
          showCursor: true,
          onChanged: (value) {
            // print('TextField onChanged = ' + value);
            _currentInput = value;
          },
          onSubmitted: (value) {
            print('TextField onSubmitted = ' + value);
            onSendPressed();
            // onFieldSubmitted(); // onFieldSubmitted会控制自动选择option
          },
          decoration: InputDecoration(
            hintText: '请输入内容',
            contentPadding: EdgeInsetsDirectional.all(8),
            border: OutlineInputBorder(),
            // prefixIcon: Text('prefixIcon'),
            suffixIcon: TextFieldTapRegion(
              child: _inputMaxLines == 1
                  ? Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      mainAxisAlignment: MainAxisAlignment.end,
                      mainAxisSize: MainAxisSize.min,
                      children: getInnerButton(onFieldSubmitted),
                    )
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      mainAxisAlignment: MainAxisAlignment.end,
                      mainAxisSize: MainAxisSize.min,
                      children: getInnerButton(onFieldSubmitted),
                    ),
            ),
          ),
        ),
      ),
    );
  }

  Widget getOptionsView(BuildContext context, AutocompleteOnSelected<String> onSelected, Iterable<String> options) {
    return Align(
      alignment: Alignment.bottomLeft, // 贴底，向上生长
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 300, maxHeight: 120),
        child: Material(
          elevation: 6,
          borderRadius: BorderRadius.circular(8),
          child: ListView.builder(
            itemCount: options.length,
            itemBuilder: (_, i) {
              final item = options.elementAt(i);
              return ListTile(
                dense: true,
                minTileHeight: 40,
                visualDensity: const VisualDensity(vertical: -4),
                // contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 0),
                minVerticalPadding: 4,
                title: Text(item),
                onTap: () => onSelected(item),
                // minTileHeight: 24,
                trailing: Text('${i + 1}'),
              );
            },
          ),
        ),
      ),
    );
  }

  List<Widget> getInnerButton(VoidCallback onFieldSubmitted) {
    return [
      Tooltip(
        message: '附件',
        child: IconButton(icon: Icon(Icons.attach_file), onPressed: () {}),
      ),
      Tooltip(
        message: '说话',
        child: IconButton(icon: Icon(Icons.keyboard_voice), onPressed: () {}),
      ),
      Tooltip(
        message: '发送',
        child: IconButton(
          icon: Icon(Icons.send),
          onPressed: () {
            onSendPressed();
            // onFieldSubmitted();
          },
        ),
      ),
    ];
  }

  void _flushEvent(ChatItem currentItem, ChatItem info) {
    // 在 setState 中更新 UI
    setState(() {
      currentItem.actor = info.actor;
      currentItem.reasoningContent = currentItem.reasoningContent + info.reasoningContent;
      currentItem.content = currentItem.content + info.content;
      if (currentItem.content.isNotEmpty) {
        currentItem.reasonEnd = true;
      }
    });

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_controller != null && _controller!.hasClients) {
        _controller!.animateTo(_controller!.position.maxScrollExtent, duration: const Duration(milliseconds: 50), curve: Curves.easeOut);
      }
    });
  }

  void _errorEvent(ChatItem currentItem, ChatItem info, e) {
    setState(() {
      currentItem.actor = info.actor;
      currentItem.reasoningContent = info.reasoningContent;
      currentItem.content = e.toString();
      currentItem.reasonEnd = true;
    });
    // 下一帧执行滚动动画
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_controller != null && _controller!.hasClients) {
        _controller!.animateTo(_controller!.position.maxScrollExtent, duration: const Duration(milliseconds: 50), curve: Curves.easeOut);
      }
    });
  }

  void onSendPressed() async {
    print('发送');
    if (_currentInput.isEmpty) {
      m_showSnackBar('请输入提问内容?', type: MsgType.error);
      return;
    }
    final request = {
      "messages": [
        {"role": "user", "content": _currentInput},
      ],
      "stream": true,
      "return_progress": true,
      "reasoning_format": "auto",
      "backend_sampling": false,
      "timings_per_token": true,
    };

    chatList.add(
      ChatItem()
        ..type = 1
        ..actor = '我：'
        ..content = _currentInput,
    );

    final currentItem = ChatItem()..type = 2;
    chatList.add(currentItem);

    setState(() {});

    // custom(request, currentItem);
    // langchain(_currentInput, currentItem);
    langchainTool(_currentInput, currentItem);
    // langchainRag(_currentInput, currentItem);

    _currentInput = '';
    _textEditingController?.clear();
  }

  void langchainRag(dynamic request, ChatItem currentItem) async {
    final openaiVm = ref.read(openaiVmProvider.notifier);
    addListener(
      await openaiVm.langchainChatRag(
        request,
        onFlush: (newObj) {
          _flushEvent(currentItem, newObj);
        },
        onDone: () {},
        onError: (newObj, e) {
          _errorEvent(currentItem, newObj, e);
        },
      ),
    );
  }

  void langchainTool(dynamic request, ChatItem currentItem) async {
    final openaiVm = ref.read(openaiVmProvider.notifier);
    addListener(
      openaiVm.langchainChatTool(
        request,
        onFlush: (newObj) {
          _flushEvent(currentItem, newObj);
        },
        onDone: () {},
        onError: (newObj, e) {
          _errorEvent(currentItem, newObj, e);
        },
      ),
    );
  }

  void langchain(dynamic request, ChatItem currentItem) async {
    final openaiVm = ref.read(openaiVmProvider.notifier);
    addListener(
      openaiVm.langchainChat(
        request,
        onFlush: (newObj) {
          _flushEvent(currentItem, newObj);
        },
        onDone: () {},
        onError: (newObj, e) {
          _errorEvent(currentItem, newObj, e);
        },
      ),
    );
  }

  void custom(dynamic request, ChatItem currentItem) {
    final openaiVm = ref.read(openaiVmProvider.notifier);
    addListener(
      openaiVm.customChat(
        request,
        onFlush: (newObj) {
          _flushEvent(currentItem, newObj);
        },
        onError: (newObj, e) {
          _errorEvent(currentItem, newObj, e);
        },
        onDone: () {
          print('current is Done');
        },
      ),
    );
  }
}
