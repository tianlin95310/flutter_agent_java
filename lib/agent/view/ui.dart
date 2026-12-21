import 'dart:convert';

import 'package:audio_stream_player/audio_stream_player.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_agent_java/agent/tools/system_tool.dart';
import 'package:flutter_agent_java/agent/view/text.dart';
import 'package:flutter_agent_java/agent/viewmodel/main.dart';
import 'package:flutter_agent_java/utils/regexp.dart';
import 'package:flutter_lib_common/extension/main.dart';
import 'package:flutter_lib_common/main.dart';
import 'package:flutter_lib_common/mixin/ui-interaction.dart';
import 'package:flutter_lib_common/store/main.dart';
import 'package:record/record.dart';

import '../model/hive.dart';
import '../model/vo.dart';
import '../tools/commands.dart';
import 'drawer.dart';
import 'thinking_loading.dart';

class HomePage extends ConsumerStatefulWidget {
  const HomePage({super.key});

  @override
  ConsumerState<ConsumerStatefulWidget> createState() {
    return HomeState();
  }
}

/// 导入import 'package:flutter_lib_common/main.dart';后，因为export语句，BaseStateRP 也被自动导入
class HomeState extends BaseStateRP<HomePage> {
  late ChatTaskVo _chatTaskVo;

  int _inputMaxLines = 1;

  ScrollController? _controller;

  FocusNode? _focusNode;

  TextEditingController? _textEditingController;

  final AudioRecorder _record = AudioRecorder();

  final bool _isInfinity = false;

  List<Uint8List>? allChunks;

  int _uniqueKey = 0;

  Uint8List? _uintListUser;

  Uint8List? _uintListAI;

  bool _toTop = false;

  bool _showFab = false;

  @override
  void initState() {
    initLateField();

    resetScrollable();

    addListener(_focusNode = FocusNode());
    addListener(_textEditingController = TextEditingController());
    _focusNode?.addListener(() {
      setState(() {
        if (_focusNode != null && _focusNode!.hasFocus) {
          debugPrint('_focusNode on');
          _inputMaxLines = 5;
        } else {
          debugPrint('_focusNode off');
          _inputMaxLines = 1;
        }
      });
    });

    initLocalData();

    super.initState();
  }

  void initLateField() {
    final allChatData = ref.read(allChatTaskProvider);
    if (allChatData.isEmpty) {
      _chatTaskVo = ChatTaskVo.random();
    } else {
      _chatTaskVo = ChatTaskVo.fromPo(allChatData.first);
    }
  }

  void resetScrollable() {
    _controller?.dispose();
    addListener(
      _controller = ScrollController()
        ..addListener(() {
          double totalScrollableDistance = _controller?.position.maxScrollExtent ?? 0;
          double offset = _controller?.offset ?? 0;

          var showFab = false;
          var toTop = false;

          if (totalScrollableDistance > 0) {
            showFab = true;
            if (offset > totalScrollableDistance / 2) {
              toTop = true;
            } else {
              toTop = false;
            }
          } else {
            showFab = false;
          }

          if (showFab != _showFab || toTop != _toTop) {
            setState(() {
              _showFab = showFab;
              _toTop = toTop;
            });
          }
        }),
    );
  }

  void initLocalData() async {
    String base64 = await StoreUtil.get('user-head');
    if (base64.isNotEmpty) {
      _uintListUser = base64Decode(base64);
    }
    String base64AI = await StoreUtil.get('ai-head');
    if (base64AI.isNotEmpty) {
      _uintListAI = base64Decode(base64AI);
    }
  }

  @override
  void dispose() {
    _record.dispose();
    super.dispose();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    debugPrint('didChangeDependencies');
  }

  @override
  void didUpdateWidget(covariant HomePage oldWidget) {
    super.didUpdateWidget(oldWidget);
    debugPrint('didUpdateWidget');
  }

  @override
  Widget? getDrawer(BuildContext context) {
    return DrawerLayout(
      (ChatTaskVo vo) {
        debugPrint('vo = ${vo.tid}');
        setState(() {
          _showFab = false;
          _chatTaskVo = vo;
        });
      },
      (ChatTaskVo vo) {
        if (vo.tid == _chatTaskVo.tid) {
          _chatTaskVo = ChatTaskVo.random();
          setState(() {});
        }
      },
    );
  }

  @override
  PreferredSizeWidget? getAppBar(BuildContext context) {
    return AppBar(
      actions: [
        Tooltip(
          message: '新开任务',
          child: IconButton(
            onPressed: () {
              debugPrint('onPressed, _chatTaskVo = ${_chatTaskVo.voItems.length}');
              if (_chatTaskVo.voItems.isEmpty) {
                return;
              }
              final allChat = ref.read(allChatTaskProvider);
              if (allChat.isEmpty) {
                _chatTaskVo = ChatTaskVo.random();
              } else {
                if (allChat.any((item) => item.poItems.isEmpty)) {
                  final firstEmpty = allChat.firstWhere((item) => item.poItems.isEmpty);
                  _chatTaskVo = ChatTaskVo.fromPo(firstEmpty);
                } else {
                  _chatTaskVo = ChatTaskVo.random();
                }
              }
              setState(() {});
            },
            icon: Icon(Icons.add_circle_outline_rounded),
          ),
        ),
      ],
    );
  }

  @override
  FloatingActionButtonLocation getFABLocation() {
    if (_toTop) {
      return FloatingActionButtonLocation.miniEndDocked;
    } else {
      return FloatingActionButtonLocation.miniEndTop;
    }
  }

  @override
  Widget? getFloatingActionButton(BuildContext context) {
    return _showFab
        ? Padding(
            padding: _toTop ? EdgeInsets.only(bottom: _inputMaxLines == 1 ? 66 : 146) : const EdgeInsets.only(top: 36),
            child: FloatingActionButton(
              onPressed: () {
                if (_toTop) {
                  _scrollToEnd(toEnd: false);
                } else {
                  _scrollToEnd();
                }
              },
              mini: true,
              child: Icon(_toTop ? Icons.arrow_upward : Icons.arrow_downward),
            ),
          )
        : null;
  }

  @override
  Widget getBody(BuildContext context) {
    debugPrint('getBody _chatTaskVo = ${_chatTaskVo}');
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
              itemCount: _chatTaskVo.voItems.length,
            ),
          ),
          Row(
            children: [
              Expanded(
                child: AnimatedSize(
                  duration: Duration(milliseconds: 200),
                  alignment: AlignmentGeometry.topStart,
                  child: Autocomplete<CommandItem>(
                    key: ValueKey(_uniqueKey),
                    textEditingController: _textEditingController,
                    focusNode: _focusNode,
                    optionsViewOpenDirection: OptionsViewOpenDirection.up,
                    optionsBuilder: (TextEditingValue value) {
                      if (value.text.isEmpty) return const Iterable<CommandItem>.empty();
                      final options = innerCommands.where(
                        (item) => value.text.isNotEmpty && item.commandPath.contains(value.text) && value.text.startsWith('/'),
                      );
                      return options;
                    },
                    onSelected: (value) {
                      debugPrint('_textEditingController.text = ${_textEditingController?.text}, onSelected value = ${value.toString()}');
                      if (value.type == CommandType.router) {
                        _textEditingController?.clear();
                        _focusNode?.unfocus();
                        setState(() {
                          _uniqueKey++;
                        });
                        goRouter(value.commandPath);
                      } else {}
                    },
                    fieldViewBuilder: getFieldView,
                    optionsViewBuilder: getOptionsView,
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
    final currentItem = _chatTaskVo.voItems[index];

    return Padding(
      padding: const EdgeInsets.all(8.0),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: currentItem.type == 1 ? CrossAxisAlignment.end : CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(padding: const EdgeInsets.all(8.0), child: renderHead(currentItem)),
              Flexible(child: Text(currentItem.actor, maxLines: 1, overflow: TextOverflow.fade)),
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
              child: currentItem.reasoningContent.isEmpty
                  ? ThinkingLoader(
                dotSize: 5,
                dotSpacing: 3,
              )
                  : HighlightText(
                      text: currentItem.reasoningContent,
                      style: Theme.of(context).textTheme.bodySmall,
                      maxLines: currentItem.reasonEnd ? 2 : 999,
                      highlightMap: {
                        RegExp(RegExpUtil.toolName): HighlightConfig((value) {
                          print('点击$value');
                        }, Theme.of(context).textTheme.bodySmall?.copyWith(color: Theme.of(context).colorScheme.primary)),
                      },
                    ),
            ),
          ),
          HighlightText(
            text: currentItem.content,
            style: Theme.of(context).textTheme.bodyMedium,
            highlightMap: {
              RegExp(RegExpUtil.filePath): HighlightConfig((value) {
                print('点击$value');
              }, Theme.of(context).textTheme.bodySmall?.copyWith(color: Theme.of(context).colorScheme.secondary)),
            },
          ),
        ],
      ),
    );
  }

  Widget renderHead(ChatItemVo currentItem) {
    if (currentItem.type == 1) {
      return _uintListUser != null
          ? ClipOval(child: SizedBox(width: 40, height: 40, child: Image.memory(_uintListUser!)))
          : Icon(Icons.account_circle_outlined);
    } else {
      return _uintListAI != null
          ? ClipOval(child: SizedBox(width: 40, height: 40, child: Image.memory(_uintListAI!)))
          : Icon(Icons.android_outlined);
    }
  }

  // onFieldSubmitted会控制自动选择option
  Widget getFieldView(BuildContext context, TextEditingController controller, FocusNode focusNode, VoidCallback onFieldSubmitted) {
    return Shortcuts(
      shortcuts: kIsWeb ? {} : {LogicalKeySet(LogicalKeyboardKey.control): const SubmitIntent()},
      child: Actions(
        actions: {
          SubmitIntent: CallbackAction<SubmitIntent>(
            onInvoke: (intent) {
              // 在这里执行提交逻辑
              debugPrint('SubmitIntent onInvoke');
              return null;
            },
          ),
        },
        child: TextField(
          autofocus: false,
          // 加key避免decoration变化是重建失去焦点
          controller: controller,
          focusNode: focusNode,
          maxLines: _inputMaxLines,
          showCursor: true,
          // onChanged: (value) {},
          onSubmitted: kIsWeb
              ? null
              : (value) {
                  debugPrint('TextField onSubmitted = ' + value);
                  onSendPressed();
                  // onFieldSubmitted();
                },
          decoration: InputDecoration(
            hintText: context.t('hintText_ai'),
            contentPadding: EdgeInsetsDirectional.all(8),
            border: OutlineInputBorder(),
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
            physics: BouncingScrollPhysics(),
            itemBuilder: (BuildContext context, int i) {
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
                onTap: () {
                  onSelected(item);
                },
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
              color: recording ? Theme.of(context).colorScheme.primary : null,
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
        debugPrint('blob');
        debugPrint(blob);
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
              debugPrint('bytes = ${bytes.length}');
              // 当你的 Uint8List 数据块可用时
              player.feed(bytes);
            },
            onDone: () {
              debugPrint('done');
              player.endOfStream();
            },
          ),
        );
      }
    }
    setState(() {});
  }

  void _flushEvent(ChatItemVo currentItem, ChatItemVo info) {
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

  void _errorEvent(ChatItemVo currentItem, ChatItemVo info, e) {
    setState(() {
      currentItem.reasoningContent = currentItem.reasoningContent + info.reasoningContent;
      currentItem.content = e.toString();
      currentItem.reasonEnd = true;
    });
    // 下一帧执行滚动动画
    _scrollToEnd();
  }

  void _scrollToEnd({bool toEnd = true, bool anim = false}) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_controller != null && _controller!.hasClients) {
        if (anim) {
          _controller!.animateTo(
            toEnd ? _controller!.position.maxScrollExtent : 0,
            duration: const Duration(milliseconds: 50),
            curve: Curves.easeOut,
          );
        } else {
          _controller!.jumpTo(toEnd ? _controller!.position.maxScrollExtent : 0);
        }
      }
    });
  }

  void onSendPressed() async {
    debugPrint('发送');
    final currentInput = _textEditingController?.text ?? '';
    if (currentInput.isEmpty) {
      m_showSnackBar('请输入提问内容?', type: MsgType.error);
      return;
    }
    final request = {
      "messages": [
        {"role": "user", "content": currentInput},
      ],
      "stream": true,
      "return_progress": true,
      "reasoning_format": "auto",
      "backend_sampling": false,
      "timings_per_token": true,
    };
    final userItem = ChatItemVo()
      ..type = 1
      ..actor = '我：'
      ..content = currentInput;

    _chatTaskVo.voItems.add(userItem);

    final currentItem = ChatItemVo()
      ..type = 2
      ..actor = 'AI:';

    _chatTaskVo.voItems.add(currentItem);
    setState(() {});

    _scrollToEnd();

    // customChat(request, currentItem);
    // langchain(currentInput, currentItem);
    langchainTool(currentInput, currentItem);
    // langchainRag(currentInput, currentItem);

    _textEditingController?.clear();
  }

  // langchain带知识库检索
  void langchainRag(dynamic request, ChatItemVo currentItem) async {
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

  // langchain到工具调用
  void langchainTool(dynamic request, ChatItemVo currentItem) async {
    final openaiVm = ref.read(openaiVmProvider.notifier);
    addListener(
      openaiVm.langchainChatTool(
        request,
        onFlush: (newObj) {
          debugPrint('onFlush');
          _flushEvent(currentItem, newObj);
        },
        onDone: () {
          debugPrint('onDone');

          /// 保存或者刷新当前任务，build没有ref.watch，故put不会触发刷新
          final allTask = ref.read(allChatTaskProvider.notifier);
          allTask.put(_chatTaskVo.toPo());
        },
        onError: (newObj, e) {
          debugPrint('onError');
          _errorEvent(currentItem, newObj, e);
        },
      ),
    );
  }

  // langchain基础对话
  void langchain(dynamic request, ChatItemVo currentItem) async {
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

  /// 自定义基础对话
  void customChat(dynamic request, ChatItemVo currentItem) {
    final openaiVm = ref.read(openaiVmProvider.notifier);
    final (streamSubscription, completer) = openaiVm.customChat(
      request,
      onFlush: (newObj) {
        _flushEvent(currentItem, newObj);
      },
      onError: (newObj, e) {
        _errorEvent(currentItem, newObj, e);
      },
      onDone: () {
        debugPrint('current is Done');
      },
    );
    addListener(streamSubscription);
    addListener(completer);
  }
}
