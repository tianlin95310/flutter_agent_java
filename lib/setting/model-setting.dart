import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_colorpicker/flutter_colorpicker.dart';
import 'package:flutter_lib_common/extension/main.dart';
import 'package:flutter_lib_common/i18n/riverpod/tl-localizations.dart';
import 'package:flutter_lib_common/main.dart';
import 'package:flutter_lib_common/themes/main-riverpod-m3.dart';
import 'package:flutter_lib_common/widget/image-cut-view.dart';
import 'package:flutter_lib_common/store/main.dart';

class ModelSetting extends ConsumerStatefulWidget {
  const ModelSetting({super.key});

  @override
  ConsumerState<ConsumerStatefulWidget> createState() {
    return ModelSettingState();
  }
}

class ModelSettingState extends BaseStateRP<ModelSetting> {
  Uint8List? _uintListUser;

  Uint8List? _uintListAI;

  ThemeMode? _themeMode;

  @override
  void initState() {
    initAvatar();
    _themeMode = ref.read(themeNotifierProvider).themeMode;
    super.initState();
  }
  void initAvatar() async {
    String base64 = await StoreUtil.get<String>('user-head');
    if (base64.isNotEmpty) {
      _uintListUser = base64Decode(base64);
    }
    String base64AI = await StoreUtil.get<String>('ai-head');
    if (base64AI.isNotEmpty) {
      _uintListAI = base64Decode(base64AI);
    }
    setState(() {});
  }
  @override
  PreferredSizeWidget? getAppBar(BuildContext context) {
    return AppBar(
      leading: BackButton(onPressed: () => context.canPop() ? context.pop() : context.go('/home')),
      title: Text(context.t('page_setting')),
    );
  }

  @override
  Widget getBody(BuildContext context) {
    return Material(
      child: Center(
        child: Column(
          children: [
            ListTile(
              leading: Icon(Icons.account_circle_outlined, color: Theme.of(context).colorScheme.primary),
              title: Text(context.t('user_head')),
              onTap: () async {
                final result = await ImageCutView.imagePicker(context);
                if (result != null) {
                  _uintListUser = result;
                  String base64 = base64Encode(result);
                  debugPrint(base64);
                  StoreUtil.set('user-head', base64);
                }
                setState(() {});
              },
              trailing: _uintListUser != null ? ClipOval(child: Image.memory(_uintListUser!)) : Text(context.t('system_default')),
            ),
            Divider(),
            ListTile(
              title: Text(context.t('ai_head')),
              leading: Icon(Icons.android_outlined, color: Theme.of(context).colorScheme.primary),
              onTap: () async {
                final result = await ImageCutView.imagePicker(context);
                if (result != null) {
                  _uintListAI = result;
                  String base64 = base64Encode(result);
                  debugPrint(base64);
                  StoreUtil.set('ai-head', base64);
                }
                setState(() {});
              },
              trailing: _uintListAI != null ? ClipOval(child: Image.memory(_uintListAI!)) : Text(context.t('system_default')),
            ),
            Divider(),
            ListTile(
              title: Text(context.t('language_setting')),
              leading: Icon(Icons.language, color: Theme.of(context).colorScheme.primary),
              onTap: () async {
                ref.read(localeNotifierProvider.notifier).switchLocale();
              },
              trailing: Text(context.t(ref.read(localeNotifierProvider).languageCode)),
            ),
            Divider(),
            ListTile(
              title: Text(context.t('themeSetting')),
              leading: Icon(Icons.color_lens_outlined, color: Theme.of(context).colorScheme.primary),
              onTap: () async {
                Color pickerColor = ref.read(themeNotifierProvider).seedColor;
                showDialog(
                  context: context,
                  builder: (BuildContext context) {
                    return AlertDialog(
                      title: const Text('Pick a color!'),
                      content: SingleChildScrollView(
                        child: ColorPicker(
                          pickerColor: pickerColor,
                          onColorChanged: (color) => setState(() {
                            pickerColor = color;
                          }),
                        ),
                      ),
                      actions: <Widget>[
                        ElevatedButton(
                          child: const Text('Got it'),
                          onPressed: () {
                            setState(() {
                              ref.read(themeNotifierProvider.notifier).seedColor = pickerColor;
                              // StoreUtil
                            });
                            Navigator.of(context).pop();
                          },
                        ),
                      ],
                    );
                  },
                );
              },
              trailing: Container(width: 20, height: 20, color: ref.read(themeNotifierProvider).seedColor),
            ),
            Divider(),
            ListTile(
              title: Text(context.t('mode_select')),
              leading: Icon(
                ref.read(themeNotifierProvider).themeMode == ThemeMode.dark ? Icons.dark_mode_outlined : Icons.dark_mode,
                color: Theme.of(context).colorScheme.primary,
              ),
              // subtitle: Text(ref.read(themeProvider).themeMode == ThemeMode.dark ? '暗黑模式' : '跟随系统'),
              trailing: RadioGroup<ThemeMode>(
                groupValue: _themeMode,
                onChanged: (value) {
                  setState(() {
                    _themeMode = value;
                  });
                  if (value != null) {
                    ref.read(themeNotifierProvider.notifier).themeMode = value;
                  }
                },
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text('light'),
                    const Radio(value: ThemeMode.light),
                    Text('dark'),
                    const Radio(value: ThemeMode.dark),
                    Text('system'),
                    const Radio(value: ThemeMode.system),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
