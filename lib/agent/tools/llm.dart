import 'package:flutter_lib_common/main.dart';
import 'package:langchain/langchain.dart';
import 'package:langchain_openai/langchain_openai.dart';

class MyLlm extends SimpleLLM {
  new({required super.defaultOptions});

  @override
  Future<String> callInternal(String prompt, {LLMOptions? options}) {
    // TODO: implement callInternal
    throw UnimplementedError();
  }

  @override
  // TODO: implement modelType
  String get modelType => throw UnimplementedError();

  @override
  Future<List<int>> tokenize(PromptValue promptValue, {LLMOptions? options}) {
    // TODO: implement tokenize
    throw UnimplementedError();
  }
}

final _llm = ChatOpenAI(
  apiKey: 'dummy', // 本地服务不校验，随便填一个非空字符串即可
  baseUrl: 'http://127.0.0.1:10001/v1',
  defaultOptions: const ChatOpenAIOptions(
    model: 'qwen3.5', // 填 llama-server 加载的模型名，通常可任意写
  ),
);

final _embeddings = OpenAIEmbeddings(apiKey: 'dummy', baseUrl: 'http://127.0.0.1:10002/v1', );

final llmProvider = Provider<ChatOpenAI>((ref) => _llm);

final embeddingsProvider = Provider<OpenAIEmbeddings>((ref) => _embeddings);