import 'package:audio_stream_player/audio_stream_player.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_agent_java/agent/viewmodel/main.dart';
import 'package:flutter_lib_common/main.dart';
import 'package:flutter_lib_common/mixin/ui-interaction.dart';
import 'package:record/record.dart';

import '../model/vo.dart';
import '../tools/inner.dart';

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

  final AudioRecorder _record = AudioRecorder();

  final bool _isInfinity = false;

  List<Uint8List>? allChunks;

  Key? _uniqueKey;

  @override
  void initState() {
    super.initState();

    addListener(_focusNode = FocusNode());
    addListener(_controller = ScrollController());
    addListener(_textEditingController = TextEditingController());
    _uniqueKey = UniqueKey();
    _focusNode?.addListener(() {
      setState(() {
        if (_focusNode != null && _focusNode!.hasFocus) {
          print('_focusNode on');
          _inputMaxLines = 5;
        } else {
          print('_focusNode off');
          _inputMaxLines = 1;
        }
      });
    });
  }

  @override
  void dispose() {
    _record.dispose();
    super.dispose();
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
                  duration: Duration(milliseconds: 200),
                  alignment: AlignmentGeometry.topStart,
                  child: Autocomplete<CommandItem>(
                    textEditingController: _textEditingController,
                    optionsViewOpenDirection: OptionsViewOpenDirection.up,
                    focusNode: _focusNode,
                    optionsBuilder: (TextEditingValue value) {
                      if (value.text.isEmpty) return const Iterable<CommandItem>.empty();
                      return innerCommands.where((item) => item.commandPath.contains(value.text));
                    },
                    onSelected: (value) {
                      print('Autocomplete onSelected = ' + value.toString());
                      _currentInput = value.toString();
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
                    optionsViewBuilder:
                        (BuildContext context, AutocompleteOnSelected<CommandItem> onSelected, Iterable<CommandItem> options) {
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
          Offstage(
            offstage: currentItem.type == 1 || currentItem.reasonEnd && currentItem.reasoningContent.isEmpty,
            child: GestureDetector(
              onTap: () {
                setState(() {
                  currentItem.reasonEnd = !currentItem.reasonEnd;
                });
              },
              child: Text(
                currentItem.reasoningContent.isEmpty ? 'thinking...' : currentItem.reasoningContent,
                style: TextStyle(color: Colors.grey, fontSize: 12),
                maxLines: currentItem.reasonEnd ? 2 : 999,
                overflow: TextOverflow.fade,
              ),
            ),
          ),
          Text(currentItem.content, style: TextStyle(color: Colors.grey.shade900, fontSize: 13)),
        ],
      ),
    );
  }

  Widget getFieldView(BuildContext context, TextEditingController controller, FocusNode focusNode, VoidCallback onFieldSubmitted) {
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
          key: _uniqueKey,
          autofocus: false,
          // 加key避免decoration变化是重建失去焦点
          focusNode: focusNode,
          maxLines: _inputMaxLines,
          controller: controller,
          showCursor: true,
          onTap: null,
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
            // prefix: Icon(Icons.eighteen_mp),
            // prefixIconColor: Colors.grey,
            // prefixIcon: GestureDetector(child: Icon(Icons.keyboard_voice_outlined), onTap: () {}),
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

  Widget getOptionsView(BuildContext context, AutocompleteOnSelected<CommandItem> onSelected, Iterable<CommandItem> options) {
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
                title: Text(item.commandPath),
                subtitle: Text(item.desc),
                trailing: Text(item.typeString),
                onTap: () => onSelected(item),
                // minTileHeight: 24,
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
        message: '点击切换为语音模式',
        child: FutureBuilder(
          future: _record.isRecording(),
          builder: (context, asyncSnapshot) {
            final recording = asyncSnapshot.data ?? false;
            return IconButton(
              color: recording ? Colors.blue : null,
              icon: Icon(Icons.record_voice_over_outlined),
              onPressed: () {
                beginRecord();
              },
            );
          },
        ),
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

  void beginRecord() async {
    final allChunks = <Uint8List>[];
    if (await _record.isRecording()) {
      if (_isInfinity) {
        _record.pause();
      } else {
        String? blob = await _record.stop();
        print('blob');
        print(blob);
        this.allChunks = allChunks;
      }
    } else {
      if (_isInfinity) {
        _record.resume();
      } else {
        final stream = await _record.startStream(const RecordConfig(encoder: AudioEncoder.pcm16bits, sampleRate: 16000, numChannels: 2));
        final player = await AudioStreamPlayer.create(
          sampleRate: 16000, // 你的音频采样率
          channels: 2, // 1=单声道, 2=立体声
          format: PcmFormat.s16le, // 16-bit signed little-endian
        );
        await player.play();

        addListener(
          stream.listen(
            (bytes) {
              allChunks.add(bytes);
              print('bytes${bytes.length}');
              // print(bytes);
              // 当你的 Uint8List 数据块可用时
              player.feed(bytes);
            },
            onDone: () {
              print('done');
              player.endOfStream();
            },
          ),
        );
      }
    }
    setState(() {});
  }

  void _flushEvent(ChatItem currentItem, ChatItem info) {
    // 在 setState 中更新 UI
    setState(() {
      currentItem.reasoningContent = currentItem.reasoningContent + info.reasoningContent;
      currentItem.content = currentItem.content + info.content;
      if (currentItem.content.isNotEmpty) {
        currentItem.reasonEnd = true;
      } else {
        currentItem.reasonEnd = false;
      }

      _scrollToEnd();
    });
  }

  void _errorEvent(ChatItem currentItem, ChatItem info, e) {
    setState(() {
      currentItem.reasoningContent = currentItem.reasoningContent + info.reasoningContent;
      currentItem.content = e.toString();
      currentItem.reasonEnd = true;
    });
    // 下一帧执行滚动动画
    _scrollToEnd();
  }

  void _scrollToEnd() {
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

    final currentItem = ChatItem()
      ..type = 2
      ..actor = 'AI:';
    chatList.add(currentItem);
    setState(() {});

    _scrollToEnd();

    // customChat(request, currentItem);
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

  void customChat(dynamic request, ChatItem currentItem) {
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
