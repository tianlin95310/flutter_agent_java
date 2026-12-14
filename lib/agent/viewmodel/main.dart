import 'dart:async';
import 'dart:convert';

import 'package:flutter_agent_java/agent/model/main.dart';
import 'package:flutter_lib_common/main.dart';
import 'package:langchain/langchain.dart';
import 'package:langchain_community/langchain_community.dart';

import '../model/vo.dart';
import '../tools/llm.dart';
import '../tools/tools.dart';

class OpenAIVM extends AsyncNotifier<Stream<String>?> {
  StreamSubscription? _streamSubscription;

  final _dataBuffer = StringBuffer();

  @override
  Future<Stream<String>>? build() {
    return null;
  }

  Future<StreamSubscription> langchainChatRag(dynamic request, {Function? onFlush, void Function()? onDone, Function? onError}) async {
    print('langchainChatRag');
    final llm = ref.read(llmProvider);
    final embeddings = ref.read(embeddingsProvider);
    final vectorStore = await MemoryVectorStore.fromText(
      texts: ['木生火', '火生土', '土生金', '金生水', '水生木', '木克土', '土克水', '水克火', '火克金', '金克木'],
      embeddings: embeddings,
    );

    final prompt = ChatPromptTemplate.fromTemplates(const [
      (ChatMessageType.system, 'Answer the question based on only the following context:\n{context}'),
      (ChatMessageType.human, '{request}'),
    ]);

    final retrievalChain = Runnable.fromMap<String>({
      'context': vectorStore.asRetriever().pipe(Runnable.mapInput((docs) => docs.map((doc) => doc.pageContent).join('\n'))),
      'request': Runnable.passthrough(),
    }).pipe(prompt).pipe(llm).pipe(StringOutputParser());

    Stream stream = retrievalChain.stream(request);

    return stream.listen(
      (chunk) {
        ChatItemVo chatItem = ChatItemVo()
          ..reasoningContent = ''
          ..content = chunk;

        onFlush?.call(chatItem);
      },
      onDone: onDone,
      onError: (e) {
        ChatItemVo info = ChatItemVo();
        info.reasoningContent = '';
        info.content = e.toString();
        info.reasonEnd = true;
        onError?.call(info, e);
      },
    );
  }

  StreamSubscription langchainChatTool(dynamic request, {Function? onFlush, void Function()? onDone, Function? onError}) {
    final llm = ref.read(llmProvider);

    final tools = ToolWrapper(onFlush, ref: ref);

    final agent = ToolsAgent.fromLLMAndTools(
      llm: llm,
      tools: [
        // tools.goRouterTool(),
        tools.currentTimeTool(),
        tools.changeTheme(),
        CalculatorTool(),
        // 搜索引擎服务
        // TavilySearchResultsTool(
        //   baseUrl: 'http://www.baidu.com',
        //   apiKey: '',
        //   defaultOptions: TavilySearchResultsToolOptions(maxResults: 10),
        // ),
      ],
    );
    final executor = AgentExecutor(
      agent: agent,
      maxIterations: 5,
      maxExecutionTime: Duration(seconds: 60),
      earlyStoppingMethod: AgentEarlyStoppingMethod.generate,
      // 兜底方案
      // returnIntermediateSteps: true, // add intermediate_steps return map field
      // handleParsingErrors: (OutputParserException e) {
      //   print(e);
      //   return {};
      // },
    );

    final stream = executor.stream({'input': request}, options: ChainOptions());

    return stream.listen(
      (chunk) {
        print('chunk = ${chunk.toString()}');
        ChatItemVo chatItem = ChatItemVo()
          ..reasoningContent = ''
          ..content = chunk['output'];
        onFlush?.call(chatItem);
      },
      onDone: onDone,
      onError: (e) {
        ChatItemVo info = ChatItemVo();
        info.reasoningContent = '';
        info.content = e.toString();
        info.reasonEnd = true;
        onError?.call(info, e);
      },
    );
  }

  StreamSubscription langchainChat(dynamic request, {Function? onFlush, void Function()? onDone, Function? onError}) {
    final llm = ref.read(llmProvider);
    final stream = llm.stream(PromptValue.string(request));

    final StringBuffer reasoningContent = StringBuffer();
    final StringBuffer content = StringBuffer();
    return stream.listen(
      (chunk) {
        final reasoning = chunk.output.content.whereType<AIChatMessageReasoningBlock>().map((block) => block.reasoning).join('');
        reasoningContent.write(reasoning);
        final text = chunk.output.content.whereType<AIChatMessageTextBlock>().map((block) => block.text).join('');
        content.write(text);

        ChatItemVo chatItem = ChatItemVo()
          ..reasoningContent = reasoningContent.toString()
          ..content = content.toString();

        onFlush?.call(chatItem);
        reasoningContent.clear();
        content.clear();
      },
      onError: (e) {
        ChatItemVo info = ChatItemVo();
        info.reasoningContent = '';
        info.content = e.toString();
        info.reasonEnd = true;
        onError?.call(info, e);
      },
      onDone: onDone,
    );
  }

  /// 使用http client实现流式接口
  (StreamSubscription, Completer) customChat(dynamic request, {Function? onFlush, Function? onDone, Function? onError}) {
    final openai = ref.read(openAIHttpProvider);
    Completer abortTrigger = Completer();
    final response = openai.chat(request, abortTrigger: abortTrigger.future);
    print('response = ');
    print(response);

    _streamSubscription?.cancel();
    _streamSubscription = response.listen(
      (line) {
        // print('line = ');
        // print(line);
        // 空行代表一个 SSE 事件结束
        if (line.isEmpty) {
          // 通常在flushEvent处理积累的 dataBuffer
          final data = _dataBuffer.toString();
          _dataBuffer.clear();
          if (data.isEmpty) return;
          // 这里的 data 就是服务端推送的一条完整消息（通常是 JSON 字符串）
          final json = jsonDecode(data);
          final reasoningContent = json['choices'][0]['delta']['reasoning_content'] ?? '';
          final content = json['choices'][0]['delta']['content'] ?? '';
          ChatItemVo chatItem = ChatItemVo()
            ..reasoningContent = reasoningContent
            ..content = content;

          onFlush?.call(chatItem);
          return;
        }
        // 忽略注释行（以 : 开头）
        if (line.startsWith(':')) return;

        // 解析 "data: xxx" 这样的字段
        final colonIndex = line.indexOf(':');
        if (colonIndex == -1) return; // 无冒号的行，根据规范可忽略

        final field = line.substring(0, colonIndex);
        final value = (colonIndex + 1 < line.length && line[colonIndex + 1] == ' ')
            ? line.substring(colonIndex + 2)
            : line.substring(colonIndex + 1);

        if (field == 'data') {
          // 当前事件流结束
          if (value == '[DONE]') {
            _streamSubscription?.cancel();
            return;
          }
          // 将 data 追加到当前事件的缓冲区
          _dataBuffer.write(value);
        }
      },
      onError: (e) {
        print('onError e.runtimeType = ${e.runtimeType}');
        ChatItemVo info = ChatItemVo();

        info.reasoningContent = '';
        info.content = e.toString();
        info.reasonEnd = true;

        onError?.call(info, e);
        /* 错误处理 */
      },
      onDone: () {
        onDone?.call();
        _streamSubscription?.cancel();
        /* 流结束 */
      },
      cancelOnError: true,
    );

    return (_streamSubscription!, abortTrigger);
  }
}

final openaiVmProvider = AsyncNotifierProvider<OpenAIVM, Stream<String>?>(OpenAIVM.new);
