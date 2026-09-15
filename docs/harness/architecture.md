# Architecture index for repository work

| Area | Source of truth | Integration boundary |
| --- | --- | --- |
| Web client | `apps/frontend/src/App.tsx`, `apps/frontend/src/lib/api.ts`, `apps/frontend/src/types/index.ts` | Calls `/api/v1` endpoints and renders SSE events; browser history and caches are local. |
| API | `apps/server/app.ts`, `apps/server/service.ts`, `apps/server/modelRouter.ts` | Express and Netlify Functions share routes. Recommendation and detail endpoints have JSON and SSE variants. |
| iOS client | `apps/ios/MurphyCore/APIClient.swift`, `apps/ios/MurphyCore/AppModel.swift`, `apps/ios/project.yml` | Uses the existing API and SSE contract; the checked-in Xcode project is generated from `project.yml`. |
| Product contracts | `requirements.md`, `frontend-prd.md`, `backend-api-list.md`, `stream-message-ast.md` | These describe user behavior and serialized response expectations; confirm against current code and tests before changing a contract. |

The server routes model calls through SiliconFlow and `ModelRouter`. Browser and iOS persistence belong to their clients. The competition and video-design directories contain product and production artifacts, not coding-agent instructions. Product prompts under `prompts/` are runtime or product material.

Start with the area named in the task, then inspect its caller across the boundary only when the behavior crosses platforms. Check `git status` before editing because this workspace may contain active iOS and media work.
