<!-- [WIKI:START] Personal Wiki Reference - 직접 수정 금지 -->
<!-- 작업 경로: E:\FluxStudio\nexusflow -->
<!-- 생성: 2026-05-24 09:48 -->

## 참조 문서 (원본 위치 — 필요 시 직접 Read)
- Codex Common Rules: `00_Constitution/agents-common.md`
- Resource Optimization Rules: `00_Constitution/resource-optimization.md`
- AI Behavior Rules: `00_Constitution/ai-behavior-rules.md`
- Anti-Patterns: `00_Constitution/anti-patterns.md`
- 프로젝트 노트 (NexusFlow): `03_Projects/FLUXSTUDIO/nexusflow.md`

## 확정 선호 (CEO 승인)
전체 목록: `04_Memory/Preference/` (status: confirmed, 총 8개). 작업과 관련 있어 보이면 열람할 것.

최근 확정 5건:
- **no_visible_console_windows**: 사용자가 일부러 띄운 창을 제외한 모든 프로세스는 화면에 보이면 안 된다. 백그라운드·예약·스크립트 실행이 검은 콘솔 창(깜빡임 포함)을 만드는 것은 결함이다. (`04_Memory/Preference/no_visible_console_windows.md`)
- **instruction_md_auto_optimize**: 모든 세션·모든 도구에서 AGENTS.md·CLAUDE.md·preference 등 지시 문서를 추가/변경/삭제할 때, CEO에게 요청받지 않아도 자동으로 최적화... (`04_Memory/Preference/instruction_md_auto_optimize.md`)
- **auto-finish-after-each-task**: 모든 프로젝트·모든 세션·모든 코딩 프로그램에서, 작업 단위가 실제로 완료될 때마다 "마무리해" 지시 없이 자동으로 마무리 시퀀스를 실행한다. 항상, 어디서든,... (`04_Memory/Preference/auto-finish-after-each-task.md`)
- **humanlike-cadence-naver-actions**: Naver 계열 액션은 사람이 하는 것처럼 일정하고 인간적인 cadence로 실행해야 한다. 기계적인 high-throughput 패턴 (예: sub-1초/요청,... (`04_Memory/Preference/humanlike-cadence-naver-actions.md`)
- **pro-main-relay-pipeline**: opencode 메인 세션(사용자 창) 진입 모델은 MiniMax-M3다 (OC-P14, 2026-08-16). 진입 에이전트(pro-main)는 사용자 지시를... (`04_Memory/Preference/pro-main-relay-pipeline.md`)

<!-- [WIKI:END] -->

## 과거 기록 보관
비관리 영역에 있던 과거 기록(원인 로그 등)은 `AGENTS_ARCHIVE.md`로 이전했다. 필요 시 열람.
<!-- FLOW-DEVICE-ISOLATION:START -->
## 프로젝트별 테스트 기기 분리 (사용자 명시 지시)
- 이 프로젝트의 전용 기기는 emulator-5566 (Flow_NexusFlow)이다. 켜기: & 'E:\FluxStudio\.tools\flow-emulator\Start-FlowEmulator.ps1' -App NexusFlow . 모든 ADB 호출은 -s emulator-5566 를 지정한다.
- 기기 목록에 한 대만 보여도 자기 기기로 간주하지 않는다. 다른 프로젝트 기기에 설치·실행·종료·UI 조작 금지. 공용 매핑: E:\FluxStudio\.tools\flow-emulator\emulators.json .
- 보호 래퍼는 식별된 프로젝트와 대상 기기의 owner가 다르면 종료 코드 75로 막는다. 식별 불가 호출은 통과할 수 있으므로 차단되지 않았다고 소유권을 추정하지 않는다. 래퍼 우회·adb.real.exe 호출 금지.
- 설치는 데이터 유지 install -r, 실행은 resolve-activity 후 am start. monkey 금지. 백그라운드 콘솔 창을 띄우지 않는다.

## 에뮬레이터 디스크 관리 (2026-10-09, FashionFlow 검증 방식 이식)
- AVD는 E:\FluxStudio\NexusFlow\.runtime\android-avd\Flow_NexusFlow.avd (C: 밖 관리, emulators.json에 avdHome 등록됨).
- **수칙: 에뮬레이터 세션 종료 후 반드시 스냅샷 정리 1회** — 이 AVD는 부팅할 때마다 snapshots/default_boot/ram.img 약 3GB가 재생성된다(실측: 첫 부팅 후 3.03GB → ClearSnapshots 후 1.14GB).
- 관리 스크립트(프로젝트 소유, UTF-8 BOM): `tools/Invoke-NexusFlowEmulatorDiskMaintenance.ps1`
  - 용량 보고: `-App NexusFlow`
  - 세션 종료 후 기본: `-ClearSnapshots -App NexusFlow` (중지 상태에서, 앱 설치·데이터 보존)
  - 보존형 회수: 실행 중 `-TrimGuest -App NexusFlow` → 중지 후 `-Compact -App NexusFlow`
  - 앱 데이터 초기화: `-ClearAppData -App NexusFlow -Package com.nexusflow.app` (실행 중)
  - 최후 수단: `-WipeData -App NexusFlow` (앱·데이터 전부 삭제)
  - 빌드 중간산출물 정리: `-CleanBuildOutputs -App NexusFlow` (build/ 2.9GB 수준 유지)
- Stop-FlowEmulator가 STOP_HOLD로 실패해도 qemu 프로세스만 확인하면 된다 — 프로세스가 없으면 실질 종료 완료. 이때 남는 것:
  1) `.tools\flow-emulator\logs\quickboot-control\NexusFlow.quickboot-lifecycle.json` 삭제 (재기동 시 PRIOR_QUICKBOOT_FINALIZER_NOT_CLOSED 방지). 좀비 finalizer(pwsh, CommandLine에 QuickbootPolicy 포함)가 재생성하면 프로세스 kill 후 삭제.
  2) AVD의 hardware-qemu.ini.lock 잔존 시 삭제.
  3) 재기동 전 quickboot 시드 확인: AVD 루트에 cache.img(빈 파일) + quickbootChoice.ini('false') — §24(FashionFlow HANDOFF) 수동 복구 절차.
- adb 호출 전 반드시 cd E:\FluxStudio\NexusFlow (래퍼 소유권 가드, 타 앱 에뮬레이터 접근 시 exit 75). 타 앱 AVD는 보고만 하고 삭제 금지.
<!-- FLOW-DEVICE-ISOLATION:END -->
