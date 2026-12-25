# DYStudio

轻量级 iOS Objective-C 插件工程（Theos 结构），专注于 **主页模仿（双模式）** 与 **直播间本地礼物**，附带 **无水印保存** 与 **配置备份/恢复**。

## 目录结构

```
DYStudio/
├── Makefile                        # Theos 构建配置 (arm64, iOS 14.0+)
├── control                         # Debian 打包描述
├── DYStudio.plist                  # Substrate Filter (com.ss.iphone.ugc.Aweme)
└── src/
    ├── Tweak.m                     # 分阶段延迟启动入口
    ├── Core/
    │   ├── DYSSwizzle.h            # 运行时安全 Swizzle（防重复替换、缺类容错）
    │   ├── DYSModuleRegistry.h/.m  # 模块注册表
    │   ├── DYSSettings.h/.m        # 统一配置中心（dys.* 命名空间）
    │   └── DYSUtils.h/.m           # KeyWindow / TopVC / Safe KVC / Toast / 沙盒存储
    ├── ProfileMimic/
    │   ├── DYSProfileMimic.h/.m        # 双模式主页模仿（AWEUserModel 原生展示层 Hook + 克隆按钮 + 下拉恢复）
    │   └── DYSProfileMimicEditorVC.h/.m # 主页模仿管理与手动自定义编辑页
    ├── LocalGift/
    │   └── DYSLocalGift.h/.m       # 直播间本地刷礼物引擎（虚拟余额、原生特效管线、神豪横幅、稀有礼物捕获库）
    ├── Tools/
    │   ├── DYSMediaSaver.h/.m      # 无水印视频/图集/头像保存（多画质档位）
    │   └── DYSConfigBackup.h/.m    # 配置剪贴板导出/导入/撤销/恢复默认
    └── UI/
        └── DYSSettingsPanel.h/.m   # 主设置面板 + 三大入口（抖音设置页按钮 / 三指轻点 / 可选悬浮球）
```

## 编译与打包（macOS + Theos）

1. 确保已安装 Theos 与 iOS 16.5 SDK（或修改 `Makefile` 中的 `TARGET` SDK 版本）。
2. 在工程根目录执行：
   ```bash
   make package FINALPACKAGE=1
   ```
3. 如需打包为无越狱注入用的独立 `.dylib`，编译完成后在 `.theos/obj/DYStudio.dylib` 获取产物（`Makefile` 已设置 `@executable_path/Frameworks/DYStudio.dylib`）。

## 真机验证清单

1. **入口呼出**：
   - 在任意页面**三指轻点**，确认弹出 `DYStudio` 设置面板；
   - 进入抖音「我 → 右上角菜单 → 设置」，确认导航栏右上角出现 `DYStudio` 按钮；
   - 在面板中开启「显示快捷悬浮球」，确认悬浮球可拖动贴边且重启后位置保持。
2. **主页模仿（双模式）**：
   - **克隆模式**：打开任意他人主页，确认右上角出现「模仿主页」胶囊按钮，点击预览并确认后切回「我」主页，核对昵称/头像/粉丝/获赞/简介/IP 是否同步生效，且他人主页仍正常显示原数据；
   - **手动模式**：在 `DYStudio → 主页模仿` 中修改相册头像、数字字段、黄V/蓝V 认证，点「应用」后回「我」主页核对；
   - **恢复**：在「我」主页大力下拉刷新或关闭开关，确认立即还原真实主页。
3. **本地礼物**：
   - 进入 `DYStudio → 直播间本地礼物`，确认免责弹窗并开启总开关；
   - 进入直播间打开礼物面板送礼，确认**扣虚拟余额、零扣真钻**，且原生全屏特效/连击条/横幅正常触发；关闭总开关后确认恢复正常送礼。
4. **无水印保存 & 配置备份**：
   - 在视频/图集分享面板点击「无水印保存」，确认相册保存成功；
   - 在 `DYStudio → 配置备份与恢复` 测试导出、重置、再导入，确认所有开关状态还原。
