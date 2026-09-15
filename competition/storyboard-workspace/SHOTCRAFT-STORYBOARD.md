# MurphyProduct39s V2 — 真实 Simulator 录屏分镜

## V2原则

- 停用截图拼接、`PageCam`屏幕替换和额外设备壳。
- 每个镜头直接使用一段完整 Simulator 窗口录屏，裁掉顶部工具栏后整层缩放进16:9画布。
- 画面层静音；配音、字幕、音乐、拟音全部延后到剪映。
- 每镜只回答一个功能问题，镜头顺序与后期旁白逐条一致。

## 帧级时间线

| 镜头 | from | duration | 功能焦点 | 真实录屏源 | QA帧 |
|---|---:|---:|---|---|---:|
| PROD-01 | 0 | 180 | 照片菜单、文字输入、语音入口同屏 | `captures/device-recordings/prod-01-device.mp4` | 90 |
| PROD-02 | 180 | 120 | 番茄、鸡蛋、青菜确认卡 | `captures/device-recordings/prod-02-device.mp4` | 240 |
| PROD-03 | 300 | 180 | 番茄营养、产地气候、搭配与安全 | `captures/device-recordings/prod-03-device.mp4` | 390 |
| PROD-04 | 480 | 180 | 推荐菜谱与番茄炒蛋首选 | `captures/device-recordings/prod-04-device.mp4` | 570 |
| PROD-05 | 660 | 180 | 步骤与家长协助分工 | `captures/device-recordings/prod-05-device.mp4` | 750 |
| PROD-06 | 840 | 180 | 番茄炒蛋汉字与拼音 | `captures/device-recordings/prod-06-device.mp4` | 930 |
| PROD-07 | 1020 | 150 | RecipeVideoView真实播放 | `captures/device-recordings/prod-07-device.mp4` | 1095 |

总计1170帧。Remotion只负责顺序拼接与画幅适配，不再重建机身或屏幕内容。

## 录制方式

- UITest入口：`testRecordProductShot01`至`testRecordProductShot07`。
- 原始窗口录像：`product-shotcraft/public/captures/window-recordings/`。
- 设备纯净录像：`product-shotcraft/public/captures/device-recordings/`。
- 设备纯净录像统一裁切参数：去除顶部Simulator工具栏，保留完整真实iPad边框。
- 产品母版：`product-shotcraft/exports/murphy-product-39s-picture-only-v2.mp4`。

