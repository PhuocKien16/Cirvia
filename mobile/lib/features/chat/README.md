# Cirvia Chat

T27 REST/private media, T28 authenticated WebSocket, T29 Flutter, T30 Shared Post,
T31.5 theme/cards and T31.6 composer/voice use the existing injected repositories/controllers.
No HTTP or recorder calls live in widgets. Active contract: project/contracts/chat.openapi.json.

AUDIO uses audio/mp4 AAC-LC, <=120s/10 MiB, real duration and null image dimensions.
ChatVoiceController coordinates VoiceRecorder permission/capture, preview, cancellation,
private upload/message idempotency and cleanup. AndroidVoiceRecorder is a MethodChannel
adapter to VoiceRecorderBridge; permission is requested only on explicit recording.
No package was added. Native cache paths are owner-scoped, never public media URLs.

ChatAudioController reuses the installed video_player texture decoder for audio-only;
private playback revalidates metadata/session, pauses other audio and stops on lifecycle/session changes.
ChatVoicePanel and ChatAudioCard use CommunityTheme and preserve the existing text/media cards.
Native Android build/hardware QA remains user-authorized only; see ADR 0042 and the T31.6 voice report.
