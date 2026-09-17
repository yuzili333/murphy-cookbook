# Murphy iPad 信号流导览视频

主成片：`out/murphy-ipad-flow-12s.mp4`；无背景音乐版：`out/murphy-ipad-flow-12s-nobgm.mp4`。两版共用同一条 H.264 视频轨；无音乐版保留全部触点和线路音效。视觉/时间轴说明见 `design-spec.md`，独立核验结论见 `final-review.md`。

源页面是上一层的 `murphy-ipad-user-workflow.html`，制作时抓取其真实深色、`signal-flow` 状态为 `public/textures/diagram-full.png` 和 `src/layout.json`。视频层沿四条真实 SVG 边绘制确定性的信号流；没有改动源 HTML。

重新生成：在本目录执行 `npm install`，另开终端于仓库根目录启动 `python3 -m http.server 4319 --bind 127.0.0.1 --directory docs/diagrams`，再运行 `node scripts/capture-page.mjs`。随后使用本机 Chrome 渲染：

```bash
npx tsc --noEmit
npx remotion render src/index.tsx MurphyFlowVideo out/qa/bgm-render.mp4 --browser-executable '/Applications/Google Chrome.app/Contents/MacOS/Google Chrome' --concurrency=4
npx remotion render src/index.tsx MurphyFlowVideo out/qa/nobgm-render.mp4 --props=props-nobgm.json --browser-executable '/Applications/Google Chrome.app/Contents/MacOS/Google Chrome' --concurrency=4
ffmpeg -i out/qa/nobgm-render.mp4 -vf 'blackdetect=d=0.02:pix_th=0.03' -an -f null /dev/null
ffmpeg -i out/qa/bgm-render.mp4 -vf 'blackdetect=d=0.02:pix_th=0.03' -an -f null /dev/null
ffmpeg -i out/qa/nobgm-render.mp4 -i out/qa/bgm-render.mp4 -map 0:v:0 -map 1:a:0 -c copy out/murphy-ipad-flow-12s.mp4
ffmpeg -i out/qa/nobgm-render.mp4 -map 0:v:0 -map 0:a:0 -c copy out/murphy-ipad-flow-12s-nobgm.mp4
```

上述封装命令以无音乐渲染的视频轨通过黑帧扫描为前提；若它有非设计黑帧，就换用另一条通过扫描的视频轨或用低并发重新渲染。独立重渲的画面会有微弱编码差异；最终成片需选一条干净视频轨分别封装两版音轨。此次并行渲染的带音乐版视频轨在 f283/f329 出现偶发空帧，因此交付采用无音乐原始渲染的干净视频轨；具体音画测量及两版码流校验见 `audio-qa.md`。发布前请在真实扬声器或耳机上审听两版音轨，并复核所用 Mixkit 素材的最新使用条款。
