# Offline speech: Vosk default, Sherpa-ONNX KWS opt-in

On-device logs showed the platform recogniser mangling "Aegis" in
Spanish and failing bursts with errors 7 (no match) and 11 (server
disconnected). AEGIS therefore moves speech on-device with open
source, instead of building wake/STT from scratch.

## What ships

| Piece | Engine | Licence | Delivery |
|---|---|---|---|
| Command STT (ES) | Vosk `vosk-model-small-es-0.42` (~40 MB) | Apache-2.0 (code + weights) | Downloaded on demand to app-private storage |
| Command STT (JA) | Vosk `vosk-model-small-ja-0.22` (~50 MB) | Apache-2.0 (code + weights) | Downloaded on demand |
| Wake gate | Transcript gate (`WakeGate`) on Vosk output | This repo (MIT) | In APK |
| Fallback STT | Platform `SpeechRecognizer` | Device vendor | Used until a model is downloaded, and for en-US |
| Dedicated wake engine | Sherpa-ONNX KeywordSpotter (real adapter) | Engine Apache-2.0; ES weights tagged Apache-2.0, not cleanly verified | **Opt-in download only — see below** |

- Dependency: `com.alphacephei:vosk-android:0.3.75@aar` +
  `net.java.dev.jna:jna:5.18.1@aar` (JNA dual LGPL-2.1-or-later /
  Apache-2.0; used under Apache-2.0). See `NOTICE`.
- ABI filters `arm64-v8a` + `x86_64` (Pixel + CI emulator) keep dead
  native libraries out of the APK. Models are never bundled.
- Audio: 16 kHz mono PCM16 (`core/AudioConfig`), the format both
  Vosk and Sherpa-ONNX consume. `AudioRecordPipeline` feeds float
  frames to a `WakeWordEngine` and reports RMS level for the avatar.
- Wake phrases: `aegis`, `oye aegis`, `ok aegis`
  (`core/WakeKeywords`), plus the recogniser spellings `WakeGate`
  already accepts (ejis/egis/ayis/...).
- Engine choice is pure policy (`SpeechEnginePolicy`): Vosk when its
  model is installed, platform STT otherwise, clean stop when
  neither can run. Debug log records engine kind only, never
  transcripts.
- Model unpacking is zip-slip guarded and staged: a failed download
  never leaves a half model.

## Sherpa-ONNX status (verified 2026-12-31)

Engine: official AAR `sherpa-onnx-1.13.8.aar` from k2-fsa GitHub
releases (Apache-2.0, still no Maven Central artifact), fetched at
build time with pinned SHA-256
`633c24321e06b1fe79feafa03ea16cbc0f8a286641e2da3559bac91bdb13bd96`
(app/build.gradle.kts `fetchSherpaAar`, cached under build/, never
committed). ABI filters prune native libs to arm64-v8a + x86_64;
expect a materially larger APK (ONNX Runtime). `SherpaWakeEngine`
implements `WakeWordEngine` over the real `KeywordSpotter`
(16 kHz float frames, reset after a spot, guarded close).

Spanish model: `jguerrisi/sherpa-onnx-kws-zipformer-es-3M-2026-08-08`
pinned revision `b55eae785857eba4af1e24b200104354be23a975`, int8
encoder+decoder+joiner+tokens ~5 MB, per-file SHA-256/size pinned in
`core/SherpaKwsModel.kt`. Licence verdict: **not cleanly verified**.
The repo is tagged Apache-2.0 and the author confirmed Apache-2.0
intent for the weights, listing Piper augmentation voices
(es_ES-davefx CC0, es_ES-sharvard CC BY 3.0, es_MX-ald Unlicense;
MLS/MUSAN CC BY 4.0), but the model card calls the licence a
"suggested default", asks redistributors to verify voice licences,
and the author gives no unconditional third-party warranty (one
voice model has research-only ancestry). Therefore: weights are
never bundled, auto-downloaded or redistributed;
`SherpaKwsModelManager.download` refuses without explicit
licence acknowledgement, verifies hashes, stages atomically.
`SherpaWakeEngineFactory` returns null until installed, so default
wake stays Vosk transcripts + WakeGate. keywords.txt is BPE-tokenised
for aegis/ejis/egis/áegis/oye aegis/ok aegis at the card's operating
point (boost 1.0, threshold 0.20); unseen-phrase recall is unproven
until emulator/device audio tests pass — do not claim it works yet.

Sources: https://github.com/k2-fsa/sherpa-onnx/releases/tag/v1.13.8 ·
https://huggingface.co/jguerrisi/sherpa-onnx-kws-zipformer-es-3M-2026-08-08

## Testing

Core tests cover the model catalog/licences, engine policy, wake
phrases, Vosk JSON parsing into the wake gate + command parser
(corpus path), PCM16 conversion, zip-slip guard, fake wake engine
and download progress. The CI emulator gate keeps running the
virtualised voice environment with fake STT/TTS; real Vosk quality
on the Pixel (ES/JA), battery and RAM are device-only checks via
the debug log (`engine=vosk-offline`).

## VAD duty-cycle gate (2026-12-26)

Burst-loop no longer runs Vosk open-ended. `DutyCycleVad` probes
800 ms, closes the mic for 700 ms, and starts Vosk only after
300 ms of consecutive speech-like frames (energy vs adaptive
noise floor + voice-like zero-crossing rate), feeding the probe
pre-roll. Trailing silence (800 ms) or an 8 s cap stops the
recogniser; ambient noise gives up as a miss after 14 probes.
Regression: `VadGateTest.ambientNoiseNeverStartsRecognizerOrKeepsMicOn`.
Sherpa-onnx VAD/KWS remains blocked as above; this reuses the
existing AudioRecord/Vosk components only.

## Sherpa-ONNX seam

`core/SherpaSpeech.kt`: KWS/VAD/ASR/TTS interfaces + licence gate (unverified or non-HTTPS models never load automatically). `core/SherpaKwsModel.kt`: pinned engine/model catalog + keywords. Fallbacks: Vosk transcripts, VadGate, platform TTS. See `SherpaKws.BLOCKER`.
