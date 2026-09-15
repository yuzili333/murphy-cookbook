# Verification by changed platform

The [validation map](validation.json) lists script names checked by `pnpm harness:check`. Choose checks by affected behavior; use `pnpm harness:verify` when a Web or Server change may affect the shared baseline. It runs the static self-test, API tests, and Web/Server build in that order.

| Changed area | Local checks | Evidence to report |
| --- | --- | --- |
| Server routes, model routing, data | `pnpm test:api`; `pnpm build:server` | Relevant test count, build result, and any model/network path that was not exercised. |
| Web UI or API integration | `pnpm build:frontend`; `pnpm test:e2e` when the changed flow has usable browser coverage | Build result and the tested interaction or screenshot. |
| Shared Web/Server contract or Harness | `pnpm harness:verify` | Static check, API tests, and both builds. |
| iOS model, API, UI, project | Run the shared Xcode scheme on an available local simulator | Simulator ID, `xcodebuild` command, test result, and any UI evidence relevant to the change. |

For iOS, run `xcrun simctl list devices available` and select an available simulator UDID. From the repository root:

```bash
xcodebuild -project apps/ios/MurphyCookbook.xcodeproj -scheme MurphyCookbook -destination 'platform=iOS Simulator,id=<SIMULATOR_UDID>' test
```

Replace the placeholder with the selected UDID. The shared Debug scheme can start the local API as a pre-action. If `project.yml` changes, regenerate the Xcode project with XcodeGen first and inspect the generated diff. iOS tests are local in this Harness version; the Linux CI job does not run them. The E2E script is targeted and optional, since it is not part of the existing CI baseline.

These commands do not call a paid model in the normal test environment. The separate `benchmark:llm-latency` command requires a configured provider and is outside routine Harness verification.
