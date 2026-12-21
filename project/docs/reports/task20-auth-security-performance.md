# Task 20 — Auth security and performance

Status: implementation, automated regression and comparative benchmarks finalized on 15 November 2026 within the requested 15-minute closeout. The operator subsequently confirmed successful real Gmail registration, OTP receipt/verification and login. Functional acceptance is closed; the performance limitations below remain, including unavailable SMTP/inbox timing.

## Scope and implementation

The baseline is the 746-file source/hash snapshot in `mobile/build/task20-before`, including the previously accepted Tasks 15–18. Git HEAD also contains older work and is not a valid Task 20-only diff. No applied migration, public API, MySQL production table, BCrypt cost, OTP purpose/quota, JWT verification or server authorization policy was changed.

- Post pages now obtain grouped Like/viewer-Like summaries and published Comment counts through their owning services. Missing groups remain zero; hidden comments remain excluded. Feed/Profile/Saved filtering, pagination and bookmark state are unchanged.
- Profile opened from Feed returns to the existing route. Refresh keeps current rows until the replacement page arrives, preserving usable content and scroll position on a network failure. Logout still empties private data.
- Own Profile remembers selected Saved tab and scroll offset in two session-owned values. Session clear resets them; an old screen cannot write its offset into another account's session.
- Initial own Profile reuses an identity verified within 30 seconds; explicit refresh, settings return and app resume retain verification. Hidden Feed/Profile routes do not independently refresh on resume, and Feed does not refresh after logout.
- Login becomes visible after secure local cleanup, while remote logout continues. New login/registration submissions remain blocked until logout completes. The same server revocation call, duplicate-submission guard, failure notice and fail-closed local session behavior remain in place.

## Measurement setup

Windows, i5-12450HX, 12 logical processors, approximately 12 GB RAM; one Pixel_9_Pro API 37 x86_64 emulator, 1280×2856 physical pixels, density 480 (approximately 427 dp). User authorized closing the unused AVD and closed unnecessary applications. Serial changed from 5556 to 5554 after restart. Emulator timings do not establish real-device FPS; [Flutter recommends physical-device profiling](https://docs.flutter.dev/perf/ui-performance).

Isolated real Spring REST/JWT runtime on loopback port 18080; MySQL 8.4.13 on 3308. Default runtime profile, Hibernate validate, normal V1–V11 Flyway history, no mock auth/mailer, registration/recovery disabled during automated fixtures. Dataset: 44 users, 120 posts, 40 image posts, eight 2048×1536 PNGs, two likes and two published plus one hidden comment per post; A has 20 friends, 40 notifications and 30 saves; B has none. After database is a clone of the corrected baseline fixture. Main Cirvia database/runtime are separate.

Java source-launcher encoding initially corrupted the Vietnamese fixture string. This was found by inspecting an actual screenshot, corrected only in the isolated fixture, and both profile/debug baseline runs were repeated. Earlier smoke/encoding-invalid runs are excluded from acceptance metrics.

Profile: five warm samples per ordinary flow; debug: three, reported separately. Slow logout uses an explicit 2000 ms client fault (three samples); offline logout uses a SocketException fault (one sample). These are labelled faults, not normal Gmail/network performance. API/JMX/SQL measurements have eight measured samples after three warmups per endpoint. Raw samples remain in ignored `backend/target/task20`; sanitized exports are included alongside this report when finalized.

`driverObservedMs` includes host-driver command/observation overhead and is not a pure native presentation latency. `loginFormObservedMs` measures form visibility separately from completion of server revocation. Secure clear timing measures successful deletion of the three owned encrypted keys. Frame build/raster durations come from Flutter Scheduler FrameTiming, filtered by the measurement time window; they do not measure actual presented FPS. API timing includes response-body receipt; image requests made by ImageProvider are not part of API request counts. Tomcat processingTime and MySQL performance_schema digest deltas provide separate server/SQL evidence. No password, OTP, token, header, raw body or VM service URL is exported.

## Confirmed SQL result

| Endpoint, page size 10 | Before SQL queries | After SQL queries |
|---|---:|---:|
| Feed | 46 | 18 |
| Own posts | 47 | 19 |
| Saved posts | 44 | 16 |

The real MySQL probe also asserts every fixture row still returns two likes, two published comments and the correct viewer-Like state. Friends/Notifications retain their existing queries and permissions.

## Before/after measurements

Each cell below is median / nearest-rank p95 in milliseconds. With n=3 or n=5, p95 is the maximum observed sample; these are small local runs, not population estimates.

| Profile mode, ordinary n=5 | Before | After |
|---|---:|---:|
| Warm login to observed usable Feed | 406.803 / 426.479 | 768.583 / 817.760 |
| Own Profile | 144.439 / 483.522 | 228.658 / 252.628 |
| Return to Feed | 101.994 / 111.158 | 94.172 / 102.575 |
| Saved selection | 236.863 / 270.328 | 180.866 / 252.478 |
| Slow logout: Login form visible, n=3 median | 2033.193 | 176.247 |

Returning to Feed makes two requests rather than three (one Feed fetch rather than two, plus notification count). Profile initial identity verification is avoided when freshly verified. Saved selection is now restored, so later Profile entries also refresh the saved page: Profile request counts change from `5,5,5,5,5` to `4,5,5,5,5`, and Saved-selection counts from `1,1,1,1,1` to `1,0,0,0,0`. Do not interpret that relocation of work as eliminating every Saved fetch. No claim of a general login speedup is made: login regressed in this run, although its observed p95 remained below the two-second target. Remote logout still takes roughly two seconds under the two-second fault; only form visibility is accelerated.

| Debug mode, n=3 | Before median / p95 | After median / p95 |
|---|---:|---:|
| Warm login | 610.932 / 625.352 | 931.700 / 977.881 |
| Own Profile | 410.134 / 531.345 | 1262.521 / 1438.024 |
| Return to Feed | 388.201 / 1043.322 | 230.901 / 860.220 |
| Slow logout form, median | 2078.843 | 198.855 |

Profile-mode frame build/raster p95: Feed navigation `13.562/18.530 → 6.252/19.617 ms`; Profile `19.487/31.209 → 27.469/26.046 ms`; scripted Feed scroll `1.876/16.408 → 0.978/16.330 ms`. Scroll has one 12-gesture trace per build, not multiple independent traces. The saved selection restoration exposes the existing eager Saved panel earlier; its build cost remains a limitation, especially in debug. A consistent 60 FPS result is not demonstrated.

API elapsed median/p95, n=8: Feed `20.343/21.693 → 35.792/49.457 ms`, own posts `12.826/23.544 → 32.068/42.715 ms`, Saved `12.556/15.275 → 27.752/35.566 ms`. Unchanged control endpoints also slowed (Friends median `6.029 → 28.614 ms`, Notifications `6.257 → 23.747 ms`). Host paging/load and runtime warmup vary; query reduction is proven, an API latency improvement is not. An earlier after-probe overlapping analysis was replaced by the final quiet after-probe. Use [full API/server/SQL CSV](assets/task20/api-metrics.csv) and [all UI/frame CSV](assets/task20/mobile-metrics.csv) for every case and Tomcat/SQL timings.

Actual fixture screenshots: [before](assets/task20/home-before-profile.png), [after](assets/task20/home-after-profile.png). They show the existing design; Task 20 changes performance/state behavior. Both use corrected Vietnamese text and contain no operator credentials.

## Security and regression evidence

- Full H2 backend: 127 discovered, 122 executed successfully, five conditional tests skipped; zero failures/errors. Reports preserved before the MySQL run.
- Fresh MySQL schema with Flyway and Hibernate validate: 68 auth/OTP/password/session/Bookmark tests passed, zero skips/failures/errors. This includes registration OTP scopes, recovery/change, logout revocation, expired JWT, role/ownership and hidden/blocked/deleted saved-content behavior. Tests use a test-only mail adapter; they do not establish Gmail inbox timing.
- Full Flutter run: 237 passed. Includes new Feed refresh/failure behavior, return to existing Feed route, local-cleanup/remote-logout gating, duplicate logout, and A→B state isolation. Profile layout regression covers 360/430 dp and enlarged text.
- Analyze: no errors/warnings; 18 pre-existing informational findings, exit 1 because infos are reported. Final source checks are recorded in the command log.
- Real emulator profile/debug before and after A→B checks all passed: B identity, empty B friends/notifications/saves, no A list data. Profile runs each contain 48 samples, debug runs 34, including explicit slow/offline fault cases. Form visibility does not bypass the pending server-logout gate.

Successful online logout revocation is proven by the MySQL session tests. Offline logout cannot revoke a copied bearer on an unreachable server: it fails closed locally and retains the existing warning. A still-valid copied bearer can remain usable until expiry or another supported server invalidation such as password reset/change; no background retry or stronger revocation guarantee is invented.

## Commands and artifacts

Commands use local Flutter/Dart, Maven 3.9.9 offline cache and JDK 17. No `mvn clean`, production DB reset, migration edit or dependency upgrade was performed. Flutter's SDK `flutter_driver` is a development dependency for explicit test entrypoints only. Benchmark APKs require the opt-in flag and a separate `.benchmark` application ID, checked before installation; normal app identity and secure storage are preserved.

- `flutter test --no-pub --reporter expanded`
- `flutter analyze --no-pub`
- `mvn -o -q ... test` with isolated H2/MySQL datasource, MockMvc printing off and a bounded test JVM.
- `target/task20/build-mobile.ps1`, `run-mobile.ps1`, `MeasureApi.java` and `export-metrics.ps1` record reproducible build/method details; these private local helpers/data are not production code.

## Operator Gmail acceptance and limits

Tasks 16–18 real Gmail registration/recovery/change were previously accepted by the operator. Task 20 does not alter those backend flows. On 15 November 2026, the operator confirmed the final Task 20 check: registration, receipt of the Gmail OTP and login all succeeded. This is operator-reported functional acceptance; no email, password or OTP was requested in chat or read from the form/mailbox.

The separate four-minute timing collector recorded no authentication requests during its observation window and ended without observing an authenticated state. It therefore provides no timing or independent trace for the operator's successful run. This does not override the operator's functional confirmation; API acceptance and inbox-delivery latency remain unmeasured. No repeated manual test is required to record functional acceptance. SMTP acceptance is not inbox delivery, no recipient is hardcoded, and no latency is invented from an empty capture.

No physical-device FPS guarantee, release-mode timing, exhaustive large-list memory/decode profile or Gmail inbox-delay guarantee is claimed. Existing Saved panel eager layout is retained; the task does not justify a speculative list rewrite without measured evidence. Remaining performance decisions must use the final comparative data, not debug jank alone.

## Rollback and deployment

Source changes are reversible against `mobile/build/task20-before`. Existing main DB backup and pre-Task20 APK/JAR hashes are in ignored `main-baseline.json`. No schema rollback is needed. Main app deployment must use the normal entrypoint/API configuration, never a benchmark APK. Restart the IntelliJ backend to load the changed service code; do not start a second server on 8888.

## Files and diff

[Modified file list](assets/task20/modified-files.txt) contains the 26 modified files relative to the Task 20 snapshot, approximately +354/-25 lines at closeout. Added source: `PostLikeSummary.java`, `PostCommentCount.java`; three explicit `mobile/test_driver/task20_*.dart` entrypoints/drivers; ADR 0017, this report and its PNG/CSV/text artifacts. Existing production dependency versions are unchanged; lockfile additions are the SDK driver and its development transitive dependencies. Scoped `git diff --check` passed. The pre-existing unrelated `project/prompts/MOBILE-UI.md` trailing-blank-line finding is outside this task and was not edited.

Normal emulator APK output: `mobile/build/task20-app-debug.apk`, normal `lib/main.dart` entrypoint, production application ID, API `http://10.0.2.2:8888/api/v1`. The separate `.benchmark` app talks only to the isolated test API. Backend artifact: `backend/target/task20/after-backend.jar`. Never copy private fixtures, test datasource configuration or test crypto into the main runtime.
