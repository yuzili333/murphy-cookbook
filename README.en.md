# Murphy's Cookbook

Murphy is a bilingual cooking assistant for elementary-school children and their families. Describe a meal, share photos or record a voice note in Chat. Open a recipe card for instructions or ask a follow-up about servings or substitutions.

## iPhone and Web 3.0

- Swipe through five featured dishes on Home or let them rotate automatically. Add photos in Chat and confirm uncertain ingredients before sending. Recipe cards show matching local photos or a plate illustration.
- Online, Express uses Mastra and SiliconFlow for recognition, ingredient facts, streaming recommendations, directions, questions and feedback. Videos are matched against a reviewed catalog.
- Search and cook locally when offline. Chat can reuse all 30 built-in recipes and their photos. Assisted steps highlight the exact task for a grown-up inline. Review allergens and labels together.
- Cookbooks includes saved, cooked and recent recipes and awards. Language, exclusions, timers and progress stay on this device.

## Run and verify

- Run `pnpm dev:server` and `pnpm dev:frontend` in separate terminals for local development. The video admin page is at `/cookbook-video-config` in development.
- Run `pnpm harness:verify` for API tests and builds. Run `pnpm test:e2e` to exercise the Web production build with local assets and simulated API responses.
- After editing iPhone recipes, run `bash scripts/export-phone-catalog.sh` on a Mac with Swift to update the Web catalog. Photos and Chinese strings come directly from iOS resources.
- The production Web build uses `/murphy/` and calls `/murphy/api/v1`. After the first online cache installation, the application can reload offline. Only the shell and static files are cached. Development mode does not install the worker.
- [Murphy Web](https://lilicoconut.me/murphy/) and iPhone use the same [production API](docs/github-actions-deploy.md). Retired pages and video administration remain unavailable to the public. Supply model credentials at container startup and keep them out of images, frontend assets and Git.

Architecture and demo reports:

- [Agent Technical Architecture Report HTML](competition/agent-technical-architecture-report.html)
- [Agent Technical Architecture Report PPT](competition/agent-technical-architecture-report.pptx)
- [Product Demo Report HTML](competition/product-demo-report.html)
- [Product Demo Report PDF](competition/product-demo-report.pdf)
- [Product Demo Report PPT](competition/product-demo-report.pptx)

## Repository Structure

```text
apps/frontend/              React + TypeScript frontend
apps/server/                Node.js / Express / Mastra server
competition/                Competition materials and reports
docs/                       Deployment and project notes
video-design/               Seedance / Jimeng video-generation plans and role assets
frontend-prd.md             Frontend PRD and acceptance scope
stream-message-ast.md       Streaming response rendering architecture
```

## Local Development

### Requirements

- Node.js `>=22.13.0`
- pnpm `10.26.0`

### Install

```bash
pnpm install
```

### Environment Variables

```bash
cp .env.example .env
```

Important variables:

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
