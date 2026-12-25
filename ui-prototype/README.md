# DYStudio · 独立 UI 原型预览环境

> **重要说明**：本目录（`ui-prototype/`）是基于 HTML / CSS / JavaScript 的**桌面浏览器 UI 原型与设计参数调试工具**，完全独立于 `src/` 下的 Objective-C / UIKit 真实插件代码，**不是最终的 iOS 插件运行界面**，也不会被 Theos `Makefile` 打包进 `.dylib`。

## 如何使用
1. 直接在电脑上双击打开 `index.html`（支持 Chrome / Edge / Safari，无需安装 Node.js 或启动服务器）。
2. **左侧 iPhone 预览区**：
   - 完整模拟 `UITableViewStyleInsetGrouped` 导航栈，与 `src/` 下的 Objective-C 控制器一一对应（页面底部会实时显示当前映射的 UIKit 类名与源文件路径）；
   - 支持交互测试：原生开关（`UISwitch`）、按钮、ActionSheet 选择框、带输入框的 Alert 弹窗、Toast 提示、口令门禁弹窗、悬浮球预览、深浅色模式切换。
3. **右侧样式编辑器**：
   - 实时修改**颜色**、**字体**、**间距**、**圆角**；
   - 自动实时保存到浏览器 `localStorage`；
   - 支持 **导出 / 导入 `dystudio-ui-config.json`** 保存设计方案；
   - 支持一键生成 **Objective-C UIKit 样式常量**（`UIColor` / `CGFloat`），方便确认满意后同步回填到 `src/UI/` 真实 iOS 插件代码中。
