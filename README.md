# Dilo

Dilo 是一个极简的西语表达 iOS App：输入任意语言，由 Gemini 自动识别并生成自然、日常的西班牙语，再使用 Apple 系统西班牙语语音朗读。

## 当前功能

- 任意语言多行输入与自动语言识别
- Gemini 生成主要表达、口语替代表达和必要的简短说明
- 正常速度与慢速 Apple TTS（优先 `es-ES`）
- 复制主要表达、清空输入和结果
- 保存在设备本地的生成历史
- 明确的加载、成功和友好错误状态

不包含登录、数据存储、课程、订阅、支付、分析、后端服务或云端语音。

## 技术栈

- SwiftUI，最低 iOS 17
- Swift Concurrency (`async/await`)
- `URLSession` 调用 Gemini REST API，无第三方依赖
- `AVSpeechSynthesizer` 本地朗读
- 简单的 View / ViewModel / Service / Model 分层

## 配置 Gemini API Key

1. 打开 [Google AI Studio](https://aistudio.google.com/apikey)，登录并创建 Gemini API Key。
2. 在项目根目录执行：

   ```sh
   cp Config/Secrets.example.xcconfig Config/Secrets.xcconfig
   ```

3. 编辑 `Config/Secrets.xcconfig`：

   ```text
   GEMINI_API_KEY = 你的真实_API_Key
   ```

`Secrets.xcconfig` 已加入 `.gitignore`。不要提交、截图或分享真实 Key。Key 缺失时 App 会显示配置提示，不会崩溃，也不会在日志中输出 Key。

## 运行

1. 用 Xcode 打开 `Dilo.xcodeproj`。
2. 如需真机运行，在 Dilo target 的 Signing & Capabilities 中选择自己的 Team，并按需修改 Bundle Identifier。
3. 选择 iOS 17 或更新版本的模拟器/设备，点击 Run。

## 隐私与安全限制

只有用户主动点击“Generate Spanish”后，输入文本才会发送到 Google Gemini API。生成历史保存在设备本地的 UserDefaults 中，不会被额外上传。App 不请求麦克风、通讯录、定位、相册或通知权限。

这是个人原型，API Key 会随 App 构建进入客户端，具备客户端应用可被提取密钥的固有限制。公开发布前应增加由后端保管密钥的代理服务，并配置配额、认证与滥用防护。

## 当前未包含

收藏、离线生成、账号同步、地区西语选择、自动播放、测试 target 和后端代理均不在本版本范围内。

## 可选的下一步

- 后端代理与请求限流
- 收藏与历史搜索
- 可选择西语地区与语音
- 单元测试、UI 测试和更完整的无障碍验证
- App 图标与发布配置
