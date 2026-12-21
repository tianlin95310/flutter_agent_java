class RegExpUtil {
  // r 的作用
  // 在普通字符串里，\` 是**转义字符**（比如 \n 是换行，\ 才表示一个真正的反斜杠 `）。
  // 在 r'...' 原始字符串里，反斜杠没有特殊含义，它就是普通的 \`；同时 $` 也不会触发字符串插值。
  static const String toolName = r'\[(.*?)\]';
  static const String filePath = r'\`(.*?)\`';
}