# Murphy's Cookbook

Murphy 是面向小学生和家庭的双语烹饪助手。你可以在 Chat 里描述想吃的菜、拍下食材或发送语音，点开推荐卡片查看菜谱，也可以追问怎样调整份量和做法。

## iPhone 与 Web 3.0

- 首页的五道精选菜支持自动轮播和手动滑动。照片入口在 Chat，识别结果不确定时需先确认。菜谱有匹配的本地照片时显示照片，否则显示餐盘占位图。
- 联网时，Express 通过 Mastra 和 SiliconFlow 提供识别、食材知识、流式推荐、按需生成步骤、问答与反馈。视频只匹配审核过的资源。
- 断网时，可以在本地搜索和烹饪。联网时，Chat 可以复用 30 道内置菜谱和配图。需要大人协助的操作会在步骤内高亮显示，无需逐步确认。请和大人一起检查过敏原及包装标签。
- 食谱集包含收藏、做过的菜、浏览记录和勋章。语言偏好、忌口、计时器和烹饪进度保存在本机。不同设备之间不自动同步。

## 运行和验证

- 分别运行 `pnpm dev:server` 和 `pnpm dev:frontend` 启动本地开发环境。视频管理页在开发环境的 `/cookbook-video-config`。
- `pnpm harness:verify` 验证 API 和构建。`pnpm test:e2e` 在本机临时端口测试 Web 生产构建。浏览器测试使用模拟响应和本地素材。
- iPhone 食谱变更后，在装有 Swift 的 Mac 上运行 `bash scripts/export-phone-catalog.sh` 更新 Web 目录。照片和中文翻译直接引用 iOS 资源。
- Web 生产构建以 `/murphy/` 为根，API 位于 `/murphy/api/v1`。首次联网完成缓存后，支持离线刷新。只缓存应用和静态资源。开发服务器不注册离线缓存。
- [Murphy Web](https://lilicoconut.me/murphy/) 与 iPhone 共用[云端部署](docs/github-actions-deploy.md)的 API。旧页面和管理界面不对外开放。模型凭据在容器启动时注入，请勿写入镜像、前端或版本库。

更完整的图形化技术报告见：

- [智能体技术架构报告 HTML](competition/agent-technical-architecture-report.html)
- [智能体技术架构报告 PPT](competition/agent-technical-architecture-report.pptx)
- [产品演示报告 HTML](competition/product-demo-report.html)
- [产品演示报告 PDF](competition/product-demo-report.pdf)
- [产品演示报告 PPT](competition/product-demo-report.pptx)

## 项目结构

```text
apps/frontend/              React + TypeScript 前端应用
apps/server/                Node.js / Express / Mastra 服务端
competition/                参赛材料、产品演示报告、技术架构报告
docs/                       部署与项目说明
video-design/               Seedance / 即梦视频生成方案与角色素材
frontend-prd.md             前端 PRD 与验收范围
stream-message-ast.md       流式输出渲染架构说明
```

## 本地开发

### 环境要求

- Node.js `>=22.13.0`
- pnpm `10.26.0`

### 安装依赖

```bash
pnpm install
```

### 配置环境变量

```bash
cp .env.example .env
```

关键变量：

```text
VITE_API_BASE_URL=/api/v1
VITE_DEV_API_PROXY_TARGET=http://localhost:3001
PORT=3001
SILICONFLOW_API_KEY=
SILICONFLOW_QWEN_MODEL=Qwen/Qwen3.5-9B
MODEL_VISION=Qwen/Qwen3-VL-8B-Instruct
MODEL_TIMEOUT_MS=45000
AI_MINUTE_LIMIT=15
AI_DAY_LIMIT=200
AI_CONCURRENCY=4
```
