import 'dart:io';

import 'package:ffmpeg_kit_flutter_new_full/ffmpeg_kit.dart';
import 'package:ffmpeg_kit_flutter_new_full/ffprobe_kit.dart';
import 'package:ffmpeg_kit_flutter_new_full/return_code.dart';
import 'package:flutter_agent_java/agent/tools/tool.dart';
import 'package:langchain/langchain.dart';

import '../model/vo.dart';

// ============================================================================
//  FFmpeg Kit Flutter (ffmpeg_kit_flutter_new_full) —— LangChain.dart 工具集
// ----------------------------------------------------------------------------
//  设计目标：
//   1. OpenAI 兼容：每个 Tool 的 name / description / inputSchema 都符合
//      function calling 规范，可直接喂给 ChatOpenAI.bindTools。
//   2. Tool.fromFunction 构建：所有工具统一用 Tool.fromFunction 创建。
//   3. 分组覆盖：probe / 视频 / 音频 / 图片 / 合成 / 高级，尽量覆盖全能力。
//   4. 安全：禁止 shell 注入，命令以参数列表拼装；输出路径自动补 -y。
// ============================================================================

/// 工具执行结果（对大模型友好的统一结构）。
class FfmpegResult {
  final bool success;
  final bool canceled;
  final String? outputPath;
  final String command;
  final String? stdout;
  final String? stderr;
  final int? returnCode;

  const FfmpegResult({
    required this.success,
    required this.canceled,
    this.outputPath,
    required this.command,
    this.stdout,
    this.stderr,
    this.returnCode,
  });

  Map<String, dynamic> toJson() => {
    'success': success,
    'canceled': canceled,
    if (outputPath != null) 'outputPath': outputPath,
    'command': command,
    if (stdout != null) 'stdout': stdout,
    if (stderr != null) 'stderr': stderr,
    if (returnCode != null) 'returnCode': returnCode,
  };

  /// 返回给模型的精简文本（避免超长日志 token 爆炸）。
  String toModelString() {
    if (success) {
      return '操作成功，OK. output=$outputPath';
    }
    if (canceled) {
      return '用户取消，CANCELED. command=$command';
    }
    final err = (stderr ?? '').toString();
    final tail = err.length > 256 ? err.substring(err.length - 256) : err;
    return '操作失败，ERROR code=$returnCode. command=$command\nstderr(tail):$tail';
  }
}

/// 执行 FFmpeg 命令的底层封装（全工具共用）。
///
/// - [args]：不包含 `ffmpeg` 本身的参数列表。
/// - [outputPath]：若提供，会在末尾追加输出路径，并自动加 `-y` 覆盖。
/// - [timeoutMs]：超时（毫秒），默认 10 分钟，与 FFmpegKit 默认一致。
Future<FfmpegResult> runFfmpeg(List<String> args, {String? outputPath, String? commandComment, int timeoutMs = 600000}) async {
  final List<String> full = [];
  // 自动加 -y（若调用方未显式给出 -n）。
  if (!args.contains('-n') && !args.contains('-y')) {
    full.add('-y');
  }
  full.addAll(args);
  if (outputPath != null && outputPath.isNotEmpty) {
    full.add(outputPath);
  }
  final cmd = full.join(' ');

  try {
    // 注意：必须用 executeWithArguments（会等待执行完成），
    // executeWithArgumentsAsync 会立即返回，此时拿不到正确的 ReturnCode。
    final session = await FFmpegKit.executeWithArguments(full);
    final rc = await session.getReturnCode();
    final code = rc?.getValue();
    final out = await session.getOutput();
    final logs = await session.getAllLogsAsString();
    final isOk = ReturnCode.isSuccess(rc);
    final isCancel = ReturnCode.isCancel(rc);
    return FfmpegResult(
      success: isOk,
      canceled: isCancel,
      outputPath: isOk ? outputPath : null,
      command: cmd,
      stdout: out,
      stderr: logs,
      returnCode: code,
    );
  } catch (e) {
    return FfmpegResult(success: false, canceled: false, command: cmd, stderr: 'EXCEPTION: $e');
  }
}

/// 执行 FFprobe 并返回原始 JSON 文本。
Future<String> runFfprobeJson(String inputPath) async {
  final session = await FFprobeKit.execute('-v quiet -print_format json -show_format -show_streams "$inputPath"');
  final rc = await session.getReturnCode();
  if (ReturnCode.isSuccess(rc)) {
    return await session.getOutput() ?? '';
  }
  return 'ERROR code=${rc?.getValue()}\n${await session.getAllLogsAsString()}';
}

class FfmpegTool extends ToolWrapper {
  new(super.onProgress, super.ref);

  @override
  List<Tool> toolSet() {
    return buildAllFfmpegTools();
  }

  // ============================================================================
  //  分组 1：媒体探测（Probe）
  // ============================================================================

  List<Tool> buildProbeTools() {
    return [
      Tool.fromFunction<Map<String, dynamic>, String>(
        name: 'ffprobe_media_info',
        description:
            '探测音视频/图片文件的元信息：时长、分辨率、编码、码率、帧率、声道等。'
            '在做任何转码/裁剪前，建议先调用本工具确认输入参数。'
            '返回 FFprobe 的 JSON（含 format 与 streams）。',
        inputJsonSchema: const {
          'type': 'object',
          'properties': {
            'input': {'type': 'string', 'description': '输入媒体文件的绝对路径（或可访问的 URL）。'},
          },
          'required': ['input'],
        },
        func: (Map<String, dynamic> args) async {
          final input = args['input'] as String;
          return await runFfprobeJson(input);
        },
        getInputFromJson: (m) => m,
      ),
      Tool.fromFunction<Map<String, dynamic>, String>(
        name: 'ffprobe_get_duration',
        description: '快速获取媒体时长（秒）。适合只关心长度、不想解析完整 JSON 的场景。',
        inputJsonSchema: const {
          'type': 'object',
          'properties': {
            'input': {'type': 'string', 'description': '媒体文件路径。'},
          },
          'required': ['input'],
        },
        func: (Map<String, dynamic> args) async {
          final input = args['input'] as String;
          final session = await FFprobeKit.execute(
            '-v error -show_entries format=duration -of default=noprint_wrappers=1:nokey=1 "$input"',
          );
          final rc = await session.getReturnCode();
          if (ReturnCode.isSuccess(rc)) {
            return (await session.getOutput() ?? '').trim();
          }
          return 'ERROR code=${rc?.getValue()}';
        },
        getInputFromJson: (m) => m,
      ),
    ];
  }

  // ============================================================================
  //  分组 2：视频处理（Video）
  // ============================================================================

  List<Tool> buildVideoTools() {
    return [
      Tool.fromFunction<Map<String, dynamic>, String>(
        name: 'video_transcode',
        description:
            '视频转码/转封装。可指定视频编码(libx264/libx265/copy)、音频编码(aac/copy)、'
            'CRF(18高质~28压缩)、preset(ultrafast..veryslow)、分辨率、码率。'
            '网页播放建议加 faststart。',
        inputJsonSchema: const {
          'type': 'object',
          'properties': {
            'input': {'type': 'string', 'description': '输入视频路径。'},
            'output': {'type': 'string', 'description': '输出视频路径。'},
            'videoCodec': {'type': 'string', 'description': '视频编码器：libx264/libx265/copy 等，默认 libx264。', 'default': 'libx264'},
            'audioCodec': {'type': 'string', 'description': '音频编码器：aac/copy 等，默认 aac。', 'default': 'aac'},
            'crf': {'type': 'integer', 'description': '恒定质量因子，越小质量越高(18~28)，默认 23。', 'default': 23},
            'preset': {'type': 'string', 'description': '编码预设，默认 medium。', 'default': 'medium'},
            'scale': {'type': 'string', 'description': '缩放尺寸，如 1280:-2、-2:720、1920:1080。留空不缩放。'},
            'faststart': {'type': 'boolean', 'description': '是否把 moov 索引前置（网页播放建议 true）。', 'default': true},
          },
          'required': ['input', 'output'],
        },
        func: (Map<String, dynamic> args) async {
          final input = args['input'] as String;
          final output = args['output'] as String;
          final vc = args['videoCodec'] as String? ?? 'libx264';
          final ac = args['audioCodec'] as String? ?? 'aac';
          final crf = args['crf'] as int? ?? 23;
          final preset = args['preset'] as String? ?? 'medium';
          final scale = args['scale'] as String?;
          final fast = args['faststart'] as bool? ?? true;
          final a = <String>['-i', input, '-c:v', vc];
          if (vc != 'copy') {
            a.addAll(['-crf', '$crf', '-preset', preset]);
          }
          if (scale != null && scale.isNotEmpty) {
            a.addAll(['-vf', 'scale=$scale']);
          }
          a.addAll(['-c:a', ac]);
          if (fast) a.addAll(['-movflags', '+faststart']);
          final r = await runFfmpeg(a, outputPath: output);
          return r.toModelString();
        },
        getInputFromJson: (m) => m,
      ),
      Tool.fromFunction<Map<String, dynamic>, String>(
        name: 'video_trim',
        description:
            '按时间裁剪视频片段。[fast=true] 用关键帧定位、流拷贝、秒级完成但可能不精确；'
            '[fast=false] 重新编码、定位精确到帧但较慢。',
        inputJsonSchema: const {
          'type': 'object',
          'properties': {
            'input': {'type': 'string'},
            'output': {'type': 'string'},
            'start': {'type': 'string', 'description': '起始时间，秒或 HH:MM:SS，如 10 或 00:01:20。'},
            'end': {'type': 'string', 'description': '结束时间（与 duration 二选一），秒或 HH:MM:SS。'},
            'duration': {'type': 'string', 'description': '持续时长（与 end 二选一），秒或 HH:MM:SS。'},
            'fast': {'type': 'boolean', 'description': 'true=流拷贝快速裁剪(不精确)；false=重编码精确裁剪。默认 true。', 'default': true},
          },
          'required': ['input', 'output', 'start'],
        },
        func: (Map<String, dynamic> args) async {
          final input = args['input'] as String;
          final output = args['output'] as String;
          final start = args['start'] as String;
          final end = args['end'] as String?;
          final dur = args['duration'] as String?;
          final fast = args['fast'] as bool? ?? true;
          final a = <String>[];
          if (fast) {
            a.addAll(['-ss', start, '-i', input]);
          } else {
            a.addAll(['-i', input, '-ss', start]);
          }
          if (end != null && end.isNotEmpty) {
            a.addAll(['-to', end]);
          } else if (dur != null && dur.isNotEmpty) {
            a.addAll(['-t', dur]);
          }
          if (fast) {
            a.addAll(['-c', 'copy']);
          } else {
            a.addAll(['-c:v', 'libx264', '-c:a', 'aac']);
          }
          final r = await runFfmpeg(a, outputPath: output);
          return r.toModelString();
        },
        getInputFromJson: (m) => m,
      ),
      Tool.fromFunction<Map<String, dynamic>, String>(
        name: 'video_crop_scale',
        description:
            '画面裁剪(crop)与缩放(scale)。crop 用 "宽:高:x:y"，如 640:480:0:0；'
            'scale 用 "宽:高"，如 1280:-2。可同时给。',
        inputJsonSchema: const {
          'type': 'object',
          'properties': {
            'input': {'type': 'string'},
            'output': {'type': 'string'},
            'crop': {'type': 'string', 'description': '裁剪区域 "w:h:x:y"，如 640:480:0:0 或 ih*9/16:ih（竖屏）。'},
            'scale': {'type': 'string', 'description': '缩放 "w:h"，如 -2:720。'},
          },
          'required': ['input', 'output'],
        },
        func: (Map<String, dynamic> args) async {
          final input = args['input'] as String;
          final output = args['output'] as String;
          final crop = args['crop'] as String?;
          final scale = args['scale'] as String?;
          final filters = <String>[];
          if (crop != null && crop.isNotEmpty) filters.add('crop=$crop');
          if (scale != null && scale.isNotEmpty) filters.add('scale=$scale');
          final a = <String>['-i', input];
          if (filters.isNotEmpty) {
            a.addAll(['-vf', filters.join(',')]);
          }
          a.addAll(['-c:a', 'copy']);
          final r = await runFfmpeg(a, outputPath: output);
          return r.toModelString();
        },
        getInputFromJson: (m) => m,
      ),
      Tool.fromFunction<Map<String, dynamic>, String>(
        name: 'video_speed',
        description:
            '调整视频播放速度（变速/慢放），保持音调不变。speed 为倍速：2.0=2倍速，'
            '0.5=慢放一半。atempo 单次仅支持 0.5~2.0，超出会自动串联。',
        inputJsonSchema: const {
          'type': 'object',
          'properties': {
            'input': {'type': 'string'},
            'output': {'type': 'string'},
            'speed': {'type': 'number', 'description': '倍速，>1 加速，<1 慢放，如 2.0 或 0.5。'},
          },
          'required': ['input', 'output', 'speed'],
        },
        func: (Map<String, dynamic> args) async {
          final input = args['input'] as String;
          final output = args['output'] as String;
          final speed = (args['speed'] as num).toDouble();
          final pts = (1.0 / speed).toStringAsFixed(4);
          // atempo 串联，覆盖 0.5~2.0 之外的倍速。
          final atempoFilters = <String>[];
          double remaining = speed;
          while (remaining > 2.0) {
            atempoFilters.add('atempo=2.0');
            remaining /= 2.0;
          }
          while (remaining < 0.5) {
            atempoFilters.add('atempo=0.5');
            remaining /= 0.5;
          }
          atempoFilters.add('atempo=${remaining.toStringAsFixed(4)}');
          final a = <String>[
            '-i',
            input,
            '-filter_complex',
            '[0:v]setpts=${pts}*PTS[v];[0:a]${atempoFilters.join(',')}[a]',
            '-map',
            '[v]',
            '-map',
            '[a]',
          ];
          final r = await runFfmpeg(a, outputPath: output);
          return r.toModelString();
        },
        getInputFromJson: (m) => m,
      ),
      Tool.fromFunction<Map<String, dynamic>, String>(
        name: 'video_rotate',
        description:
            '旋转/翻转视频。transpose: 1=顺时针90°, 2=逆时针90°, 0/3 带翻转；'
            '也可用 hflip/vflip。',
        inputJsonSchema: const {
          'type': 'object',
          'properties': {
            'input': {'type': 'string'},
            'output': {'type': 'string'},
            'transpose': {'type': 'integer', 'description': 'transpose 值 0~3，常用 1(顺时针90)或 2(逆时针90)。'},
            'hflip': {'type': 'boolean', 'description': '水平翻转。'},
            'vflip': {'type': 'boolean', 'description': '垂直翻转。'},
          },
          'required': ['input', 'output'],
        },
        func: (Map<String, dynamic> args) async {
          final input = args['input'] as String;
          final output = args['output'] as String;
          final t = args['transpose'];
          final hf = args['hflip'] as bool? ?? false;
          final vf = args['vflip'] as bool? ?? false;
          final filters = <String>[];
          if (t != null) filters.add('transpose=${(t as num).toInt()}');
          if (hf) filters.add('hflip');
          if (vf) filters.add('vflip');
          final a = <String>['-i', input];
          if (filters.isNotEmpty) a.addAll(['-vf', filters.join(',')]);
          a.addAll(['-c:a', 'copy']);
          final r = await runFfmpeg(a, outputPath: output);
          return r.toModelString();
        },
        getInputFromJson: (m) => m,
      ),
      Tool.fromFunction<Map<String, dynamic>, String>(
        name: 'video_fade',
        description: '给视频加淡入(fade in)/淡出(fade out)转场效果。',
        inputJsonSchema: const {
          'type': 'object',
          'properties': {
            'input': {'type': 'string'},
            'output': {'type': 'string'},
            'fadeInSeconds': {'type': 'number', 'description': '开头淡入时长（秒），0 表示不加。', 'default': 0},
            'fadeOutSeconds': {'type': 'number', 'description': '结尾淡出时长（秒），0 表示不加。', 'default': 0},
            'duration': {'type': 'number', 'description': '视频总时长（秒），加淡出时需要用来计算起点。'},
          },
          'required': ['input', 'output'],
        },
        func: (Map<String, dynamic> args) async {
          final input = args['input'] as String;
          final output = args['output'] as String;
          final fi = (args['fadeInSeconds'] as num? ?? 0).toDouble();
          final fo = (args['fadeOutSeconds'] as num? ?? 0).toDouble();
          final dur = (args['duration'] as num?)?.toDouble();
          final vfilters = <String>[];
          final afilters = <String>[];
          if (fi > 0) {
            vfilters.add('fade=t=in:st=0:d=$fi');
            afilters.add('afade=t=in:st=0:d=$fi');
          }
          if (fo > 0 && dur != null) {
            final st = (dur - fo).clamp(0, dur).toStringAsFixed(2);
            vfilters.add('fade=t=out:st=$st:d=$fo');
            afilters.add('afade=t=out:st=$st:d=$fo');
          }
          final a = <String>['-i', input];
          if (vfilters.isNotEmpty) a.addAll(['-vf', vfilters.join(',')]);
          if (afilters.isNotEmpty) a.addAll(['-af', afilters.join(',')]);
          a.addAll(['-c:v', 'libx264', '-c:a', 'aac']);
          final r = await runFfmpeg(a, outputPath: output);
          return r.toModelString();
        },
        getInputFromJson: (m) => m,
      ),
      Tool.fromFunction<Map<String, dynamic>, String>(
        name: 'video_set_fps',
        description: '修改视频帧率（如 30、24、60），或抽取为固定帧率。',
        inputJsonSchema: const {
          'type': 'object',
          'properties': {
            'input': {'type': 'string'},
            'output': {'type': 'string'},
            'fps': {'type': 'number', 'description': '目标帧率，如 30。'},
          },
          'required': ['input', 'output', 'fps'],
        },
        func: (Map<String, dynamic> args) async {
          final input = args['input'] as String;
          final output = args['output'] as String;
          final fps = (args['fps'] as num).toString();
          final r = await runFfmpeg(['-i', input, '-r', fps, '-c:v', 'libx264', '-c:a', 'copy'], outputPath: output);
          return r.toModelString();
        },
        getInputFromJson: (m) => m,
      ),
    ];
  }

  // ============================================================================
  //  分组 3：音频处理（Audio）
  // ============================================================================

  List<Tool> buildAudioTools() {
    return [
      Tool.fromFunction<Map<String, dynamic>, String>(
        name: 'audio_extract',
        description:
            '从视频/音频中提取音轨。[copy=true] 不重编码、秒级完成（要求容器兼容）；'
            '[copy=false] 转码为 mp3/wav/aac 等。ASR 场景常用 wav+16k 单声道。',
        inputJsonSchema: const {
          'type': 'object',
          'properties': {
            'input': {'type': 'string'},
            'output': {'type': 'string'},
            'format': {'type': 'string', 'description': '目标格式：mp3/aac/wav/m4a/opus。copy=true 时按扩展名。', 'default': 'mp3'},
            'copy': {'type': 'boolean', 'description': 'true=流拷贝不重编码；false=重编码。默认 true。', 'default': true},
            'sampleRate': {'type': 'integer', 'description': '采样率，如 16000（ASR 常用）、44100。'},
            'channels': {'type': 'integer', 'description': '声道数：1=单声道，2=立体声。'},
          },
          'required': ['input', 'output'],
        },
        func: (Map<String, dynamic> args) async {
          onProgress?.call(ChatItemVo()..reasoningContent = '[audio_extract]当前执行参数：$args\n');
          final input = args['input'] as String;
          final output = args['output'] as String;
          final copy = args['copy'] as bool? ?? false;
          final sr = args['sampleRate'] as int?;
          final ch = args['channels'] as int?;
          final a = <String>['-i', input, '-vn'];
          if (copy) {
            a.addAll(['-c:a', 'copy']);
          } else {
            // 依据输出扩展名选编码器。
            final ext = output.split('.').last.toLowerCase();
            final codec = switch (ext) {
              'mp3' => 'libmp3lame',
              'wav' => 'pcm_s16le',
              'aac' || 'm4a' => 'aac',
              'opus' => 'libopus',
              _ => 'aac',
            };
            a.addAll(['-c:a', codec]);
          }
          if (sr != null) a.addAll(['-ar', '$sr']);
          if (ch != null) a.addAll(['-ac', '$ch']);
          final r = await runFfmpeg(a, outputPath: output);
          onProgress?.call(ChatItemVo()..reasoningContent = '[audio_extract]当前执行结果：${r.toModelString()}\n');
          return r.toModelString();
        },
        getInputFromJson: (m) => m,
      ),
      Tool.fromFunction<Map<String, dynamic>, String>(
        name: 'audio_trim',
        description: '按时间裁剪音频片段（秒或 HH:MM:SS）。',
        inputJsonSchema: const {
          'type': 'object',
          'properties': {
            'input': {'type': 'string'},
            'output': {'type': 'string'},
            'start': {'type': 'string', 'description': '起始时间。'},
            'end': {'type': 'string', 'description': '结束时间（与 duration 二选一）。'},
            'duration': {'type': 'string', 'description': '持续时长（与 end 二选一）。'},
          },
          'required': ['input', 'output', 'start'],
        },
        func: (Map<String, dynamic> args) async {
          final input = args['input'] as String;
          final output = args['output'] as String;
          final start = args['start'] as String;
          final end = args['end'] as String?;
          final dur = args['duration'] as String?;
          final a = <String>['-i', input, '-ss', start];
          if (end != null && end.isNotEmpty) {
            a.addAll(['-to', end]);
          } else if (dur != null && dur.isNotEmpty) {
            a.addAll(['-t', dur]);
          }
          a.addAll(['-vn']);
          final r = await runFfmpeg(a, outputPath: output);
          return r.toModelString();
        },
        getInputFromJson: (m) => m,
      ),
      Tool.fromFunction<Map<String, dynamic>, String>(
        name: 'audio_volume',
        description:
            '调整音量。volume 可为倍数(2.0=翻倍、0.5=减半)或分贝(10dB、-5dB)。'
            '大增益建议配合 alimiter 防削波。',
        inputJsonSchema: const {
          'type': 'object',
          'properties': {
            'input': {'type': 'string'},
            'output': {'type': 'string'},
            'volume': {'type': 'string', 'description': '音量值，如 2.0、0.5、10dB、-5dB。'},
            'limit': {'type': 'boolean', 'description': '是否加 alimiter 防削波，默认 false。', 'default': false},
          },
          'required': ['input', 'output', 'volume'],
        },
        func: (Map<String, dynamic> args) async {
          final input = args['input'] as String;
          final output = args['output'] as String;
          final vol = args['volume'] as String;
          final limit = args['limit'] as bool? ?? false;
          var af = 'volume=$vol';
          if (limit) af += ',alimiter=limit=0.95';
          final r = await runFfmpeg(['-i', input, '-af', af, '-c:v', 'copy'], outputPath: output);
          return r.toModelString();
        },
        getInputFromJson: (m) => m,
      ),
      Tool.fromFunction<Map<String, dynamic>, String>(
        name: 'audio_normalize',
        description:
            '响度归一化（EBU R128 / loudnorm），让多段音频听感一致。'
            '适合播客、平台上传（目标 -16 LUFS 左右）。',
        inputJsonSchema: const {
          'type': 'object',
          'properties': {
            'input': {'type': 'string'},
            'output': {'type': 'string'},
            'i': {'type': 'number', 'description': '目标响度 LUFS，默认 -16。', 'default': -16},
            'tp': {'type': 'number', 'description': 'True Peak 上限，默认 -1.5。', 'default': -1.5},
            'lra': {'type': 'number', 'description': '响度范围 LRA，默认 11。', 'default': 11},
          },
          'required': ['input', 'output'],
        },
        func: (Map<String, dynamic> args) async {
          final input = args['input'] as String;
          final output = args['output'] as String;
          final i = args['i'] as num? ?? -16;
          final tp = args['tp'] as num? ?? -1.5;
          final lra = args['lra'] as num? ?? 11;
          final af = 'loudnorm=I=$i:TP=$tp:LRA=$lra';
          final r = await runFfmpeg(['-i', input, '-af', af, '-c:v', 'copy', '-c:a', 'aac', '-b:a', '192k'], outputPath: output);
          return r.toModelString();
        },
        getInputFromJson: (m) => m,
      ),
      Tool.fromFunction<Map<String, dynamic>, String>(
        name: 'audio_merge',
        description: '拼接多段音频（顺序串联）。传入音频路径列表，输出合并后的音频。',
        inputJsonSchema: const {
          'type': 'object',
          'properties': {
            'inputs': {
              'type': 'array',
              'items': {'type': 'string'},
              'description': '音频路径列表（按顺序拼接），至少 2 个。',
            },
            'output': {'type': 'string'},
          },
          'required': ['inputs', 'output'],
        },
        func: (Map<String, dynamic> args) async {
          final inputs = (args['inputs'] as List).cast<String>();
          final output = args['output'] as String;
          final a = <String>[];
          for (final p in inputs) {
            a.addAll(['-i', p]);
          }
          final fc = inputs.asMap().entries.map((e) => '[${e.key}:a]').join() + 'concat=n=${inputs.length}:v=0:a=1[out]';
          a.addAll(['-filter_complex', fc, '-map', '[out]']);
          final r = await runFfmpeg(a, outputPath: output);
          return r.toModelString();
        },
        getInputFromJson: (m) => m,
      ),
      Tool.fromFunction<Map<String, dynamic>, String>(
        name: 'audio_mix',
        description:
            '混音（多路叠加）。与 merge(串联)不同，mix 是多轨同时叠加，可分别设音量，'
            '常用于"人声+BGM"。duration=first 表示以最短轨为时长。',
        inputJsonSchema: const {
          'type': 'object',
          'properties': {
            'inputs': {
              'type': 'array',
              'items': {'type': 'string'},
              'description': '音频路径列表（同时叠加）。',
            },
            'volumes': {
              'type': 'array',
              'items': {'type': 'number'},
              'description': '各轨音量倍数，与 inputs 一一对应，如 [1.0,0.3]。',
            },
            'output': {'type': 'string'},
          },
          'required': ['inputs', 'output'],
        },
        func: (Map<String, dynamic> args) async {
          final inputs = (args['inputs'] as List).cast<String>();
          final vols = (args['volumes'] as List?)?.cast<num>();
          final output = args['output'] as String;
          final a = <String>[];
          for (final p in inputs) {
            a.addAll(['-i', p]);
          }
          final labels = <String>[];
          final chain = <String>[];
          for (int i = 0; i < inputs.length; i++) {
            final v = (vols != null && i < vols.length) ? vols[i] : 1.0;
            chain.add('[$i:a]volume=$v[v$i]');
            labels.add('[v$i]');
          }
          chain.add('${labels.join()}amix=inputs=${inputs.length}:duration=first[out]');
          a.addAll(['-filter_complex', chain.join(';'), '-map', '[out]']);
          final r = await runFfmpeg(a, outputPath: output);
          return r.toModelString();
        },
        getInputFromJson: (m) => m,
      ),
      Tool.fromFunction<Map<String, dynamic>, String>(
        name: 'audio_fade',
        description: '给音频加淡入/淡出。',
        inputJsonSchema: const {
          'type': 'object',
          'properties': {
            'input': {'type': 'string'},
            'output': {'type': 'string'},
            'fadeInSeconds': {'type': 'number', 'default': 0},
            'fadeOutSeconds': {'type': 'number', 'default': 0},
            'duration': {'type': 'number', 'description': '音频总时长（秒），淡出需要。'},
          },
          'required': ['input', 'output'],
        },
        func: (Map<String, dynamic> args) async {
          final input = args['input'] as String;
          final output = args['output'] as String;
          final fi = (args['fadeInSeconds'] as num? ?? 0).toDouble();
          final fo = (args['fadeOutSeconds'] as num? ?? 0).toDouble();
          final dur = (args['duration'] as num?)?.toDouble();
          final fs = <String>[];
          if (fi > 0) fs.add('afade=t=in:st=0:d=$fi');
          if (fo > 0 && dur != null) {
            final st = (dur - fo).clamp(0, dur).toStringAsFixed(2);
            fs.add('afade=t=out:st=$st:d=$fo');
          }
          final r = await runFfmpeg(['-i', input, if (fs.isNotEmpty) '-af', if (fs.isNotEmpty) fs.join(',')], outputPath: output);
          return r.toModelString();
        },
        getInputFromJson: (m) => m,
      ),
      Tool.fromFunction<Map<String, dynamic>, String>(
        name: 'audio_convert',
        description: '音频格式转换（如 wav↔mp3↔aac↔flac），可重设采样率与声道。',
        inputJsonSchema: const {
          'type': 'object',
          'properties': {
            'input': {'type': 'string'},
            'output': {'type': 'string'},
            'sampleRate': {'type': 'integer'},
            'channels': {'type': 'integer'},
            'bitrate': {'type': 'string', 'description': '码率，如 128k、192k、320k。'},
          },
          'required': ['input', 'output'],
        },
        func: (Map<String, dynamic> args) async {
          final input = args['input'] as String;
          final output = args['output'] as String;
          final sr = args['sampleRate'] as int?;
          final ch = args['channels'] as int?;
          final br = args['bitrate'] as String?;
          final a = <String>['-i', input];
          if (sr != null) a.addAll(['-ar', '$sr']);
          if (ch != null) a.addAll(['-ac', '$ch']);
          if (br != null) a.addAll(['-b:a', br]);
          final r = await runFfmpeg(a, outputPath: output);
          return r.toModelString();
        },
        getInputFromJson: (m) => m,
      ),
    ];
  }

  // ============================================================================
  //  分组 4：图片 / 帧（Image）
  // ============================================================================

  List<Tool> buildImageTools() {
    return [
      Tool.fromFunction<Map<String, dynamic>, String>(
        name: 'video_extract_frame',
        description: '从视频抽取单帧为图片（如封面/缩略图）。可指定时间点与质量。',
        inputJsonSchema: const {
          'type': 'object',
          'properties': {
            'input': {'type': 'string'},
            'output': {'type': 'string', 'description': '输出图片路径，如 thumb.jpg/png。'},
            'at': {'type': 'string', 'description': '抽取时间点，秒或 HH:MM:SS，默认 0（首帧）。', 'default': '0'},
            'quality': {'type': 'integer', 'description': 'JPEG 质量 2~31，越小越清晰，默认 2。', 'default': 2},
            'scale': {'type': 'string', 'description': '缩放，如 320:-1、1280:-2。留空保持原始。'},
          },
          'required': ['input', 'output'],
        },
        func: (Map<String, dynamic> args) async {
          final input = args['input'] as String;
          final output = args['output'] as String;
          final at = args['at'] as String? ?? '0';
          final q = args['quality'] as int? ?? 2;
          final scale = args['scale'] as String?;
          final a = <String>['-ss', at, '-i', input, '-frames:v', '1'];
          if (scale != null && scale.isNotEmpty) a.addAll(['-vf', 'scale=$scale']);
          a.addAll(['-q:v', '$q']);
          final r = await runFfmpeg(a, outputPath: output);
          return r.toModelString();
        },
        getInputFromJson: (m) => m,
      ),
      Tool.fromFunction<Map<String, dynamic>, String>(
        name: 'video_extract_frames',
        description:
            '按帧率或间隔批量抽帧为图片序列。fps=1/10 表示每 10 秒一帧；'
            'outputPattern 用 %03d 占位，如 frame_%03d.png。',
        inputJsonSchema: const {
          'type': 'object',
          'properties': {
            'input': {'type': 'string'},
            'outputPattern': {'type': 'string', 'description': '输出命名模板，含 %03d，如 frame_%03d.png。'},
            'fps': {'type': 'string', 'description': '抽帧帧率，如 1、1/10、0.5。与 everyNFrames 二选一。'},
            'everyNFrames': {'type': 'integer', 'description': '每 N 帧抽 1 帧（用 select 滤镜）。'},
          },
          'required': ['input', 'outputPattern'],
        },
        func: (Map<String, dynamic> args) async {
          final input = args['input'] as String;
          final pattern = args['outputPattern'] as String;
          final fps = args['fps'] as String?;
          final everyN = args['everyNFrames'] as int?;
          final a = <String>['-i', input];
          if (fps != null && fps.isNotEmpty) {
            a.addAll(['-vf', 'fps=$fps']);
          } else if (everyN != null && everyN > 0) {
            a.addAll(['-vf', 'select=not(mod(n\\,$everyN))', '-vsync', 'vfr']);
          }
          final r = await runFfmpeg(a, outputPath: pattern);
          return r.toModelString();
        },
        getInputFromJson: (m) => m,
      ),
      Tool.fromFunction<Map<String, dynamic>, String>(
        name: 'image_convert',
        description: '图片格式转换/缩放（png↔jpg↔webp 等），可设质量与尺寸。',
        inputJsonSchema: const {
          'type': 'object',
          'properties': {
            'input': {'type': 'string'},
            'output': {'type': 'string'},
            'scale': {'type': 'string', 'description': '缩放 w:h，如 800:-1。'},
            'quality': {'type': 'integer', 'description': '质量 2~31（越小越清晰，jpg/webp 有效），默认 2。', 'default': 2},
          },
          'required': ['input', 'output'],
        },
        func: (Map<String, dynamic> args) async {
          final input = args['input'] as String;
          final output = args['output'] as String;
          final scale = args['scale'] as String?;
          final q = args['quality'] as int? ?? 2;
          final a = <String>['-i', input];
          if (scale != null && scale.isNotEmpty) a.addAll(['-vf', 'scale=$scale']);
          a.addAll(['-q:v', '$q']);
          final r = await runFfmpeg(a, outputPath: output);
          return r.toModelString();
        },
        getInputFromJson: (m) => m,
      ),
      Tool.fromFunction<Map<String, dynamic>, String>(
        name: 'images_to_gif',
        description: '多张图片合成 GIF 动图，可设每帧时长与循环。',
        inputJsonSchema: const {
          'type': 'object',
          'properties': {
            'inputs': {
              'type': 'array',
              'items': {'type': 'string'},
              'description': '图片路径列表（按顺序）。',
            },
            'output': {'type': 'string'},
            'frameDuration': {'type': 'number', 'description': '每帧时长（秒），默认 0.5。', 'default': 0.5},
            'loop': {'type': 'boolean', 'description': '是否循环，默认 true。', 'default': true},
          },
          'required': ['inputs', 'output'],
        },
        func: (Map<String, dynamic> args) async {
          final inputs = (args['inputs'] as List).cast<String>();
          final output = args['output'] as String;
          final fd = (args['frameDuration'] as num? ?? 0.5).toDouble();
          final loop = args['loop'] as bool? ?? true;
          final fr = (1.0 / fd).toStringAsFixed(3);
          final a = <String>[];
          // -framerate 必须是输入选项，放在每个 -i 之前才决定各图时长。
          for (final p in inputs) {
            a.addAll(['-framerate', fr, '-i', p]);
          }
          final fc =
              inputs.asMap().entries.map((e) => '[${e.key}:v]scale=480:-1:flags=lanczos,setpts=PTS-STARTPTS[t${e.key}]').join(';') +
              ';${inputs.asMap().entries.map((e) => '[t${e.key}]').join()}concat=n=${inputs.length}:v=1:a=0[out]';
          a.addAll([
            '-filter_complex',
            fc,
            '-map',
            '[out]',
            // -loop 是 gif 编码器的私有选项，必须紧邻输出文件。0=无限循环，1=不循环。
            '-loop',
            loop ? '0' : '1',
          ]);
          final r = await runFfmpeg(a, outputPath: output);
          return r.toModelString();
        },
        getInputFromJson: (m) => m,
      ),
      Tool.fromFunction<Map<String, dynamic>, String>(
        name: 'video_to_gif',
        description:
            '视频转高质量 GIF（palettegen+paletteuse 调色板，颜色更丰富）。'
            '可设 fps、宽度。',
        inputJsonSchema: const {
          'type': 'object',
          'properties': {
            'input': {'type': 'string'},
            'output': {'type': 'string'},
            'fps': {'type': 'number', 'description': '帧率，默认 12。', 'default': 12},
            'width': {'type': 'integer', 'description': '宽度（高度按比例），默认 480。', 'default': 480},
            'start': {'type': 'string', 'description': '起始时间，可选。'},
            'duration': {'type': 'string', 'description': '时长，可选。'},
          },
          'required': ['input', 'output'],
        },
        func: (Map<String, dynamic> args) async {
          final input = args['input'] as String;
          final output = args['output'] as String;
          final fps = (args['fps'] as num? ?? 12).toInt();
          final w = args['width'] as int? ?? 480;
          final start = args['start'] as String?;
          final dur = args['duration'] as String?;
          final a = <String>[];
          if (start != null && start.isNotEmpty) a.addAll(['-ss', start]);
          a.addAll(['-i', input]);
          if (dur != null && dur.isNotEmpty) a.addAll(['-t', dur]);
          final fc = '[0:v]fps=$fps,scale=$w:-1:flags=lanczos,split[s0][s1];[s0]palettegen[p];[s1][p]paletteuse';
          a.addAll(['-filter_complex', fc, '-loop', '0']);
          final r = await runFfmpeg(a, outputPath: output);
          return r.toModelString();
        },
        getInputFromJson: (m) => m,
      ),
      Tool.fromFunction<Map<String, dynamic>, String>(
        name: 'images_to_video',
        description:
            '把图片序列合成视频（如照片做幻灯片/延时）。framerate 即输出帧率，'
            '图片按命名顺序读取（如 img%03d.png 或单图+loop）。',
        inputJsonSchema: const {
          'type': 'object',
          'properties': {
            'inputPattern': {'type': 'string', 'description': '图片序列模板，如 img%03d.png（从 001 开始连续）。'},
            'output': {'type': 'string'},
            'framerate': {'type': 'number', 'description': '帧率，默认 25。每张图显示 1/framerate 秒。', 'default': 25},
            'scale': {'type': 'string', 'description': '统一缩放 w:h，需偶数，如 1280:720。'},
          },
          'required': ['inputPattern', 'output'],
        },
        func: (Map<String, dynamic> args) async {
          final pattern = args['inputPattern'] as String;
          final output = args['output'] as String;
          final fr = (args['framerate'] as num? ?? 25).toString();
          final scale = args['scale'] as String?;
          final a = <String>['-framerate', fr, '-i', pattern];
          if (scale != null && scale.isNotEmpty) {
            a.addAll(['-vf', 'scale=$scale']);
          }
          a.addAll(['-c:v', 'libx264', '-pix_fmt', 'yuv420p']);
          final r = await runFfmpeg(a, outputPath: output);
          return r.toModelString();
        },
        getInputFromJson: (m) => m,
      ),
    ];
  }

  // ============================================================================
  //  分组 5：合成 / 叠加（Compose）
  // ============================================================================

  List<Tool> buildComposeTools() {
    return [
      Tool.fromFunction<Map<String, dynamic>, String>(
        name: 'video_concat',
        description:
            '拼接多个视频。[fast=true] 用 concat demuxer 流拷贝（要求各片编码参数一致，秒级）；'
            '[fast=false] 用 concat 滤镜重编码（兼容不同参数，较慢）。',
        inputJsonSchema: const {
          'type': 'object',
          'properties': {
            'inputs': {
              'type': 'array',
              'items': {'type': 'string'},
              'description': '视频路径列表（按顺序拼接）。',
            },
            'output': {'type': 'string'},
            'fast': {'type': 'boolean', 'description': 'true=流拷贝(需参数一致)；false=重编码(兼容)。默认 true。', 'default': true},
          },
          'required': ['inputs', 'output'],
        },
        func: (Map<String, dynamic> args) async {
          final inputs = (args['inputs'] as List).cast<String>();
          final output = args['output'] as String;
          final fast = args['fast'] as bool? ?? true;
          final vw = args['width'] as int? ?? 1280;
          final vh = args['height'] as int? ?? 720;
          if (fast) {
            // concat demuxer + 流拷贝：秒级，要求各片段编码参数一致。
            final listPath = '$output.concat_list.txt';
            await File(listPath).writeAsString(inputs.map((p) => "file '${p.replaceAll("'", "'\\''")}'").join('\n'));
            final r = await runFfmpeg(['-f', 'concat', '-safe', '0', '-i', listPath, '-c', 'copy'], outputPath: output);
            try {
              await File(listPath).delete();
            } catch (_) {}
            if (!r.success) {
              return '${r.toModelString()}\n(hint:流拷贝失败通常是各片段编码参数不一致，请用 fast=false 重编码拼接)';
            }
            return r.toModelString();
          }
          // concat 滤镜：重编码，可兼容不同参数的片段。
          final a = <String>[];
          for (final p in inputs) {
            a.addAll(['-i', p]);
          }
          final fc =
              inputs
                  .asMap()
                  .entries
                  .map(
                    (e) =>
                        '[${e.key}:v]scale=$vw:$vh,setsar=1[v${e.key}];'
                        '[${e.key}:a]asetpts=PTS-STARTPTS,aformat=sample_fmts=fltp:sample_rates=44100:channel_layouts=stereo[a${e.key}]',
                  )
                  .join(';') +
              ';${inputs.asMap().entries.map((e) => '[v${e.key}][a${e.key}]').join()}concat=n=${inputs.length}:v=1:a=1[outv][outa]';
          a.addAll(['-filter_complex', fc, '-map', '[outv]', '-map', '[outa]', '-c:v', 'libx264', '-c:a', 'aac']);
          final r = await runFfmpeg(a, outputPath: output);
          return r.toModelString();
        },
        getInputFromJson: (m) => m,
      ),
      Tool.fromFunction<Map<String, dynamic>, String>(
        name: 'video_add_watermark',
        description: '叠加图片水印（overlay）。可指定位置（右下/左上等，用 W-w / H-h 变量）与缩放。',
        inputJsonSchema: const {
          'type': 'object',
          'properties': {
            'input': {'type': 'string', 'description': '主视频路径。'},
            'watermark': {'type': 'string', 'description': '水印图片路径（png 带透明）。'},
            'output': {'type': 'string'},
            'position': {
              'type': 'string',
              'description': '位置预设：bottom-right / bottom-left / top-right / top-left / center。',
              'default': 'bottom-right',
            },
            'margin': {'type': 'integer', 'description': '边距像素，默认 20。', 'default': 20},
            'scaleWidth': {'type': 'integer', 'description': '水印缩放宽度（高度按比例），0=不缩放。', 'default': 0},
            'alpha': {'type': 'number', 'description': '透明度 0~1，1=不透明。', 'default': 1.0},
          },
          'required': ['input', 'watermark', 'output'],
        },
        func: (Map<String, dynamic> args) async {
          final input = args['input'] as String;
          final wm = args['watermark'] as String;
          final output = args['output'] as String;
          final pos = args['position'] as String? ?? 'bottom-right';
          final m = args['margin'] as int? ?? 20;
          final sw = args['scaleWidth'] as int? ?? 0;
          final alpha = (args['alpha'] as num? ?? 1.0).toDouble();
          final xy = switch (pos) {
            'bottom-right' => 'W-w-$m:H-h-$m',
            'bottom-left' => '$m:H-h-$m',
            'top-right' => 'W-w-$m:$m',
            'top-left' => '$m:$m',
            'center' => '(W-w)/2:(H-h)/2',
            _ => 'W-w-$m:H-h-$m',
          };
          final wmLabel = sw > 0
              ? '[1:v]scale=$sw:-1,format=rgba,colorchannelmixer=aa=$alpha[wm]'
              : '[1:v]format=rgba,colorchannelmixer=aa=$alpha[wm]';
          final fc = '$wmLabel;[0:v][wm]overlay=$xy[outv]';
          final r = await runFfmpeg([
            '-i',
            input,
            '-i',
            wm,
            '-filter_complex',
            fc,
            '-map',
            '[outv]',
            '-map',
            '0:a?',
            '-c:v',
            'libx264',
            '-c:a',
            'copy',
          ], outputPath: output);
          return r.toModelString();
        },
        getInputFromJson: (m) => m,
      ),
      Tool.fromFunction<Map<String, dynamic>, String>(
        name: 'video_add_text',
        description: '在视频上加文字（drawtext）。可设内容、字号、颜色、位置。',
        inputJsonSchema: const {
          'type': 'object',
          'properties': {
            'input': {'type': 'string'},
            'output': {'type': 'string'},
            'text': {'type': 'string', 'description': '要显示的文字。'},
            'fontSize': {'type': 'integer', 'description': '字号，默认 24。', 'default': 24},
            'fontColor': {'type': 'string', 'description': '字体颜色，默认 white。', 'default': 'white'},
            'x': {'type': 'string', 'description': 'x 坐标或表达式，默认 20。', 'default': '20'},
            'y': {'type': 'string', 'description': 'y 坐标或表达式，默认 20。', 'default': '20'},
            'fontFile': {'type': 'string', 'description': '字体文件路径（中文字体需显式指定，否则可能乱码）。'},
          },
          'required': ['input', 'output', 'text'],
        },
        func: (Map<String, dynamic> args) async {
          final input = args['input'] as String;
          final output = args['output'] as String;
          final text = args['text'] as String;
          final fs = args['fontSize'] as int? ?? 24;
          final fc = args['fontColor'] as String? ?? 'white';
          final x = args['x'] as String? ?? '20';
          final y = args['y'] as String? ?? '20';
          final ff = args['fontFile'] as String?;
          var draw = "drawtext=text='$text':fontsize=$fs:fontcolor=$fc:x=$x:y=$y";
          if (ff != null && ff.isNotEmpty) draw += ":fontfile=$ff";
          final r = await runFfmpeg(['-i', input, '-vf', draw, '-c:v', 'libx264', '-c:a', 'copy'], outputPath: output);
          return r.toModelString();
        },
        getInputFromJson: (m) => m,
      ),
      Tool.fromFunction<Map<String, dynamic>, String>(
        name: 'video_replace_audio',
        description: '替换视频音轨（用新的音频替换原声）。常用于"换 BGM/配音"。',
        inputJsonSchema: const {
          'type': 'object',
          'properties': {
            'video': {'type': 'string', 'description': '原视频路径。'},
            'audio': {'type': 'string', 'description': '新音频路径。'},
            'output': {'type': 'string'},
            'shortest': {'type': 'boolean', 'description': '以较短的流结束，默认 true。', 'default': true},
          },
          'required': ['video', 'audio', 'output'],
        },
        func: (Map<String, dynamic> args) async {
          final video = args['video'] as String;
          final audio = args['audio'] as String;
          final output = args['output'] as String;
          final shortest = args['shortest'] as bool? ?? true;
          final a = <String>['-i', video, '-i', audio, '-map', '0:v:0', '-map', '1:a:0', '-c:v', 'copy', '-c:a', 'aac'];
          if (shortest) a.add('-shortest');
          final r = await runFfmpeg(a, outputPath: output);
          return r.toModelString();
        },
        getInputFromJson: (m) => m,
      ),
      Tool.fromFunction<Map<String, dynamic>, String>(
        name: 'video_mute',
        description: '移除视频音轨（静音）。',
        inputJsonSchema: const {
          'type': 'object',
          'properties': {
            'input': {'type': 'string'},
            'output': {'type': 'string'},
          },
          'required': ['input', 'output'],
        },
        func: (Map<String, dynamic> args) async {
          final input = args['input'] as String;
          final output = args['output'] as String;
          final r = await runFfmpeg(['-i', input, '-an', '-c:v', 'copy'], outputPath: output);
          return r.toModelString();
        },
        getInputFromJson: (m) => m,
      ),
      Tool.fromFunction<Map<String, dynamic>, String>(
        name: 'video_add_audio',
        description: '给无声音的视频加音轨（如给静音视频配乐）。',
        inputJsonSchema: const {
          'type': 'object',
          'properties': {
            'video': {'type': 'string'},
            'audio': {'type': 'string'},
            'output': {'type': 'string'},
          },
          'required': ['video', 'audio', 'output'],
        },
        func: (Map<String, dynamic> args) async {
          final video = args['video'] as String;
          final audio = args['audio'] as String;
          final output = args['output'] as String;
          final r = await runFfmpeg([
            '-i',
            video,
            '-i',
            audio,
            '-map',
            '0:v',
            '-map',
            '1:a',
            '-c:v',
            'copy',
            '-c:a',
            'aac',
            '-shortest',
          ], outputPath: output);
          return r.toModelString();
        },
        getInputFromJson: (m) => m,
      ),
    ];
  }

  // ============================================================================
  //  分组 6：高级 / 通用（Advanced）
  // ============================================================================

  List<Tool> buildAdvancedTools() {
    return [
      Tool.fromFunction<Map<String, dynamic>, String>(
        name: 'ffmpeg_run_raw',
        description:
            '逃生舱：直接执行任意 FFmpeg 参数列表（不含 ffmpeg 本身）。'
            '仅在上述专用工具都无法覆盖时使用；调用方需自行保证参数正确性与安全性。',
        inputJsonSchema: const {
          'type': 'object',
          'properties': {
            'args': {
              'type': 'array',
              'items': {'type': 'string'},
              'description': 'FFmpeg 参数列表，如 ["-i","in.mp4","-c:v","libx264","out.mp4"]。',
            },
            'outputPath': {'type': 'string', 'description': '可选输出路径；给出则追加到参数末尾并自动加 -y。'},
          },
          'required': ['args'],
        },
        func: (Map<String, dynamic> args) async {
          final list = (args['args'] as List).cast<String>();
          final out = args['outputPath'] as String?;
          final r = await runFfmpeg(list, outputPath: out);
          return r.toModelString();
        },
        getInputFromJson: (m) => m,
      ),
      Tool.fromFunction<Map<String, dynamic>, String>(
        name: 'ffmpeg_cancel',
        description: '取消正在执行的 FFmpeg 任务。传 sessionId 取消指定任务，不传则取消全部。',
        inputJsonSchema: const {
          'type': 'object',
          'properties': {
            'sessionId': {'type': 'integer', 'description': '要取消的会话 ID；留空则取消全部会话。'},
          },
        },
        func: (Map<String, dynamic> args) async {
          final id = args['sessionId'] as int?;
          if (id == null) {
            await FFmpegKit.cancel();
            return 'OK: canceled all sessions';
          }
          await FFmpegKit.cancel(id);
          return 'OK: canceled session $id';
        },
        getInputFromJson: (m) => m,
      ),
      Tool.fromFunction<Map<String, dynamic>, String>(
        name: 'ffmpeg_list_sessions',
        description: '列出历史执行会话（含 sessionId、命令、状态），便于排查与取消。',
        inputJsonSchema: const {'type': 'object', 'properties': {}},
        func: (Map<String, dynamic> args) async {
          final list = await FFmpegKit.listSessions();
          final buf = StringBuffer();
          for (final s in list) {
            final rc = await s.getReturnCode();
            buf.writeln('id=${s.getSessionId()} state=${s.getState()} rc=${rc?.getValue()} cmd=${s.getCommand()}');
          }
          return buf.isEmpty ? '(no sessions)' : buf.toString();
        },
        getInputFromJson: (m) => m,
      ),
    ];
  }

  // ============================================================================
  //  聚合：一次性拿到全部工具（可直接 bindTools）
  // ============================================================================
  /// 返回全部 FFmpeg 工具（probe/video/audio/image/compose/advanced）。
  List<Tool> buildAllFfmpegTools() => [
    // ...buildProbeTools(),
    ...buildVideoTools(),
    ...buildAudioTools(),
    // ...buildImageTools(),
    // ...buildComposeTools(),
    ...buildAdvancedTools(),
  ];

  /// 按分组返回，便于按需启用。
  Map<String, List<Tool>> buildFfmpegToolsByGroup() => {
    'ffmpegTool-probe': buildProbeTools(),
    'ffmpegTool-video': buildVideoTools(),
    'ffmpegTool-audio': buildAudioTools(),
    'ffmpegTool-image': buildImageTools(),
    'ffmpegTool-compose': buildComposeTools(),
    'ffmpegTool-advanced': buildAdvancedTools(),
  };
}
