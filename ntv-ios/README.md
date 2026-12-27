# 网页电视 iOS（iPhone 13 / iOS 15.4.1 / TrollStore）

Android 的 nTV APK 不能转换为 iOS IPA：运行环境（Dalvik/ART vs ObjC runtime）、原生库（ELF ARM vs Mach-O arm64）、媒体框架（IJK vs AVFoundation）与界面框架（Android View vs UIKit）完全不同，需要用 iOS SDK 重新编译。

本目录是可直接编译出 TrollStore 可安装 IPA 的零依赖 Objective-C 工程：

- 内置原生央视频道：从 nTV 1.8.3 提取的 63 条 `webview://` 央视频/卫视频道（CCTV-1~17、CCTV4K/8K、CGTN 及各省卫视），点击以内置 WKWebView 打开央视频直播页，与 nTV 原生方式一致；加密直连备用线路不参与 iOS 播放，避免有声无画。
- 内置 `channels.m3u`：从 nTV 1.8.3 源中逐条实测筛选出的 **297 条 HTTPS 未加密 HLS**，均已验证首分片含 H.264/HEVC 视频轨与音频轨，排除加密、纯音频、超时和 404 源。
- 支持搜索、分组、收藏、上一台/下一台、画面比例切换、导入本地 `.m3u` 或在线下载 M3U 列表；起播失败或 9 秒无画面自动切换下一频道（最多连续 3 次）。
- 横屏启动、允许 HTTP 明文流、ad-hoc 签名 + TrollStore entitlements。

## 在 Mac 上生成 IPA

```bash
cd nTv-iOS
chmod +x build-ipa.sh
./build-ipa.sh
```

输出 `nTv-iOS-TrollStore.ipa`（约 100 KB，不含视频解码库，使用系统 AVFoundation）。

## 安装到 iPhone 13（iOS 15.4.1）

1. 把 `nTv-iOS-TrollStore.ipa` 传到手机（AirDrop / 文件 App / SCP）。
2. 打开 **TrollStore → 右上角 + → 选择 IPA** 安装。
3. 桌面打开「网页电视」，默认加载 297 条已验证 HLS 频道；点「源」可导入 [ntv-ios-verified.m3u](../../dist/ntv-ios-verified.m3u) 或你自己的列表。

## 已知限制

- AVPlayer 原生支持 HLS（`.m3u8`），对裸 TS/FLV 与央视频加密 `cdrmldcctv*` 分片不支持；因此内置源只保留 `.m3u8`。
- 导入的自定义 M3U 与收藏保存在本地 `NSUserDefaults`，不会上传。
- 若 TrollStore 提示签名无效，可在 Mac 上执行 `brew install ldid && ldid -S"$(pwd)/nTv-iOS.entitlements" build/Payload/nTv-iOS.app/nTv-iOS` 后重新打包。
