# ADR 0017 — Task 20 measurement and targeted performance work

Status: targeted implementation and automated verification completed on 15/11/2026; the operator subsequently accepted real Gmail registration, OTP and login. Functional acceptance is closed. SMTP/inbox latency was not captured and remains an explicit measurement limitation. See [Task 20 report](../reports/task20-auth-security-performance.md) for actual before/after measurements and limitations. Scope is the supplied `20-auth-security-performance-addendum.md`; no separate base Task 20 prompt exists in this workspace.

Preserve the accepted Tasks 15–18 authentication policies, BCrypt cost, OTP purposes/quotas, JWT/session verification, ownership checks and schema V11. The workspace has prior uncommitted work; Task 20 starts from the source/hash snapshot in `mobile/build/task20-before`, not from Git HEAD alone.

Measure before optimizing. Use an isolated API/database with real REST/JWT behavior and explicit benchmark fixtures, plus a separate Android emulator. Record debug and profile results independently; no physical Android device is currently connected. Test fixtures are not production auth mocks or synthetic server responses. Main development data/runtime remain separate from the controlled benchmark dataset.

Add Flutter's SDK `flutter_driver` only as a development dependency for the explicit benchmark entrypoint/driver. Keep command/communication logging disabled and export only timing, counts, status codes and sanitized route names. Do not export credentials, headers, raw request/response bodies, user emails or debug service URLs. Frame timings come from Flutter's actual scheduler/VM timeline, not fabricated FPS. Fault-injected latency/offline cases are labelled separately from normal local-network measurements.

The host reported only 131 MB free of roughly 12 GB RAM while two AVDs were resident. The user chose emulator testing and authorized closing the unused AVD. Close the offline Fold through its authenticated console, keep Pixel_9_Pro and build the explicit test entrypoint with opt-in Gradle property `task20Benchmark=true`, adding the application ID suffix `.benchmark`. Normal application IDs/builds stay unchanged. This avoids both another emulator and overwriting the accepted app's secure storage. Record host memory/load with measurements; emulator results do not establish real-device FPS.

Any later targeted change must cite a measured bottleneck and preserve the public API/schema. A migration or major authentication-flow change requires a minimal plan, risks and rollback proposal approved before implementation, per the supplied Task 20 instructions. Routine rendering/cache/request-coalescing fixes retain account-specific invalidation and server authorization.

Results, samples, commands, safety regressions and remaining limitations will be recorded in the Task 20 report after execution. No Task 21, Google authentication, chat or unrelated redesign is authorized here.
