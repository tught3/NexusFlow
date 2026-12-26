# NexusFlow N1 — Play 제출 전 허위 주장·권한·삭제·오류은폐 정리 (Codex 구현용)

작성: Claude (감사·계획). 구현: Codex. 2026-11-03. 아래 사실은 Claude가 코드·명령으로 직접 확인한 것(✔)과 조사 에이전트 보고만 있고 Claude가 확인하지 못한 것(△)을 구분해 적었다. △는 구현 전에 Codex가 먼저 확인한다.

## 작업 범위·금지
- 작업 위치 `E:\FluxStudio\NexusFlow` 안의 `lib/`, `test/`, `android/`(매니페스트·gradle), `docs/play-store/`, `.gitignore`. 새 브랜치 `fix/nexusflow-n1-20261103`을 만들어 항목마다 커밋한다(main 직접 커밋·push·merge 금지).
- 수정 금지: `AGENTS.md`, `CLAUDE.md`(남의 미커밋 변경 있음), `.runtime/` 안 파일(adbkey 등 개인키 포함 — **열지도 말 것**), `upload-keystore.jks`·`key.properties`(열기·출력 금지), `.zcodeignore`.
- 폰·에뮬레이터·ADB 금지, Supabase 서버 배포·원격 DB 변경 금지, 실호출 과금 금지. 검증은 `flutter analyze`·`flutter test`·정적 확인만. APK/AAB 빌드는 하지 않는다.
- 기준선(✔ Claude 실측, `E:\FluxStudio\NexusFlow`): `flutter test --concurrency=1` 73개 통과(exit 0). `flutter analyze` 60건(error 16, warning 11, info 33), exit 1.

## 먼저 알아둘 상태
NexusFlow는 FluxOS 라우팅에서만 "휴면"이고 실제로는 10월에 Play 등록 자료·서명 커밋이 있다(✔ git log). 출시를 계속할지는 CEO 결정이므로 이 계획은 "출시 준비 상태를 정직하게 만드는" 최소 정리만 다룬다. 새 기능 개발은 하지 않는다.

## 항목 N1-1 — 개별 기록 삭제·계정 삭제 수단 부재 (HIGH, Play 심사)
✔ `lib/screens` 전체에서 `삭제|delete|계정 삭제` 검색 0건. 설정 화면에는 로그아웃뿐. `docs/play-store/data-safety.md`(14·31행 근처)는 "앱 화면에서 개별 삭제 가능"이라고 쓴다.
수정:
1. 기록(raw_sources/관련 레코드)·거래처 등 사용자가 만든 데이터를 앱에서 삭제하는 최소 UI(확인 대화상자 포함). 삭제는 본인 `user_id` 조건으로만 수행하고, 스키마를 모르는 테이블에는 손대지 않는다 — 어떤 테이블이 사용자 데이터인지 `nexusflow_pipeline.dart`의 insert 대상에서 직접 도출해 목록을 보고서에 적는다.
2. 계정 삭제: 설정에 "계정 및 데이터 삭제 요청" 항목. 서버 삭제 로직(Edge Function/RPC)은 이 저장소에 없다(△ 확인 필요 — `supabase/` 폴더 유무). 없다면 클라이언트는 확인 절차 + 요청 방법 안내(문의처)까지만 만들고, **존재하지 않는 테이블/함수를 호출하는 코드는 만들지 말 것**. 대신 `docs/play-store/account-deletion-server-proposal.md`에 필요한 서버 측 SQL/함수 제안을 작성한다. 실제 서버 배포는 Claude/CEO가 별도로 한다. 이 갈래를 보고서에 명확히 적을 것.
완료 조건: 삭제 UI 위젯 테스트(확인 후 호출 mock 검증, 취소 시 미호출), 계정 삭제 진입점 존재 테스트.

## 항목 N1-2 — Vault 암호화 허위 주장 (HIGH, 문서)
✔ `lib/nexusflow_core/secure_vault/secure_vault_service.dart` 110-125행: XOR, 키 힌트(`encryption_key_hint`)를 암호문과 같은 행으로 서버에 저장(36행). 주석이 "AES로 교체 권장"이라 인정. `privacy-policy.md:40`은 "암호화 저장 기능 제공"이라고 주장. △ 조사 에이전트: provider 정의 외 사용처 없음 — Codex가 `lib/`·`test/`에서 참조를 다시 검색해 확인.
수정: 사용처가 없으면 코드는 건드리지 않고 **개인정보처리방침·리스팅·data-safety에서 암호화 저장 주장을 삭제**한다(없는 기능을 홍보하지 않는다). 서비스 파일 상단에 "미사용·실암호화 아님, 사용 금지" 주석과 `@Deprecated`를 붙인다. 사용처가 있으면 즉시 중단하고 보고(수정하지 말 것).
완료 조건: 문서에서 해당 주장 제거 확인(검색), 코드 참조 0건 증거.

## 항목 N1-3 — 통화 기능 미구현·권한 과다·문서 불일치 (HIGH/MEDIUM)
✔ `CallDetectionManager.kt:90` 전사는 `NOT_IMPLEMENTED`, `:145` recordingFilePath 항상 null. 그런데 리스팅·MASTER_PLAN은 통화 후 기록을 약속(△ listing.md:25 등 정확한 줄은 직접 확인).
✔ 매니페스트: `READ_CALL_LOG` 선언, `BIND_NOTIFICATION_LISTENER_SERVICE`가 `uses-permission`으로 선언됨(서비스 속성으로는 별도 존재). `android:allowBackup` 미지정.
수정:
1. 통화 후 기록 약속 문구를 리스팅·data-safety·방침에서 현재 사실로 고친다. 통화 감지 토글이 UI에 있다면 "준비 중"으로 표시하거나 숨긴다 — 둘 중 하나를 코드에서 근거 있게 선택하고 보고.
2. 사용되지 않는 권한 제거: 제거 전 각 권한(`READ_CALL_LOG`, `RECEIVE_BOOT_COMPLETED`, `FOREGROUND_SERVICE`, `uses-permission`의 `BIND_NOTIFICATION_LISTENER_SERVICE`)에 대해 Kotlin·Dart·플러그인 사용을 검색해 근거를 보고서 표로 남긴다. 실제 쓰이는 권한은 건드리지 않는다. data-safety 권한표를 최종 매니페스트와 1:1로 맞춘다.
3. `<application>`에 `android:allowBackup="false"` 추가(Android 12+ `dataExtractionRules`가 필요한지 설정 검토로 판단, 빌드는 돌리지 않음).
완료 조건: 매니페스트 문자열 검사 테스트(allowBackup=false, 제거한 권한 부재), 권한표 일치 확인.

## 항목 N1-4 — 릴리스 서명 폴백 (MEDIUM)
△ `android/app/build.gradle.kts` 58-62행 근처: `key.properties`가 없으면 release가 debug 키로 서명, 11행 주석은 "키스토어는 저장소 밖"이라 하지만 실제 jks는 `android/app/` 안에 있음(조사 에이전트가 존재만 확인, 내용은 열지 않음). `.gitignore`에 `*.jks`, `key.properties` 패턴 있음(`android/.gitignore`).
수정: release 계열 태스크(`bundleRelease`/`assembleRelease`)에서 `key.properties`가 없으면 **빌드를 실패**시킨다(debug 폴백 제거). 일반 debug 빌드는 영향 없어야 한다. 주석을 실제 위치에 맞게 고친다. 빌드는 돌리지 말고 gradle 스크립트를 읽어 논리를 설명한다.

## 항목 N1-5 — 오류 은폐 (MEDIUM)
1. `home_provider.dart:83`이 `action_items`에서 `title`을 select하는데, 파이프라인 삽입은 `content`만 채운다(`nexusflow_pipeline.dart:369`), `insight_engine.dart:29`도 `content`를 select한다(✔ 코드 확인). ✔ 서버 실측(2026-11-03, Supabase 읽기 전용): `public.action_items`에는 `title`과 `content` 컬럼이 **둘 다** 있고 `due_at`/`due_date`도 둘 다 있다. 따라서 쿼리 오류는 아니지만 파이프라인이 만든 행은 `title`이 비어 홈의 마감 임박 항목이 제목 없이(또는 빈 문자열로) 나온다. 수정: 홈 쿼리가 `content`를 읽고(`title`은 폴백), `due_date`/`due_at` 중 파이프라인이 채우는 쪽을 코드에서 확인해 일치시킨다. 홈 화면에서 파이프라인이 만든 형태의 행이 제목과 함께 나오는 테스트를 추가한다.
2. `home_provider`/`account_provider`의 "스키마 미확정 폴백"이 쿼리 실패를 빈 목록으로 위장한다(△). 폴백을 제거하지는 말고, 실패 시 사용자에게 "불러오지 못했어요" 상태를 보이게(빈 상태와 구분) 한다. 최소: 에러 상태 위젯 + 테스트 1개.
3. `nexusflow_ai_service.dart`의 실패→`_fallbackResult`(원문을 summary로 채운 빈 구조, △): 호출자가 AI 실패를 구분하도록 결과에 실패 표시를 넣고, 파이프라인이 그 기록을 "검수 필요"로 라우팅하며 화면에 AI 분석 실패 문구를 보인다. 현재 confidence 0.5로 LOW 대기열에 가는 동작은 유지.
4. 감지 서비스(sms/kakao/call/screenshot/overlay)의 `start/stop` `catch (_) {}`(△): 시작 실패 시 토글이 "켜짐"으로 남지 않게 실패를 상태로 반영하고 안내를 띄운다. 이번에는 sms/kakao 두 개와 공통 헬퍼까지만(범위 확장 금지, 못한 것은 목록으로 보고).

## 항목 N1-6 — `flutter analyze` 에러 16건 + 경고 정리 (MEDIUM)
✔ 에러 16건은 모두 `lib/flow_core/voice_input/voice_command_router.dart`(1행 `import 'voice_command_pipeline.dart'` 해석 실패 및 파생 오류). 이상한 점(✔ 직접 확인): 그 파일은 같은 폴더에 존재하고 git 추적 중이며 단독으로는 `dart analyze` 통과, import 줄 바이트도 정상이다. 즉 원인이 **아직 설명되지 않았다**. 또 `voice_command_analysis_service.dart`가 import하는 `../core/env.dart` 등은 `lib/flow_core/core/`에 없는데(✔ Test-Path false) 단독 분석은 "No issues"로 나와 분석기 동작도 일관되지 않다.
수정 절차: (a) 원인을 먼저 재현·설명한다(분석기 캐시/인코딩 등 — 추측 말고 증거). (b) `voice_command_*` 3개 파일이 PlanFlow 복사본이고 `lib` 어디에서도 참조되지 않는다(△ 조사 보고: router→pipeline뿐, analysis_service는 router를 import)가 사실이면 해당 파일들을 **별도 커밋으로 삭제**하고 영향(테스트·문서 언급)을 보고한다 — 되돌릴 수 있도록 커밋 분리. 참조가 있으면 삭제하지 말고 원인 수정. (c) 미사용 import/필드 경고 11건 제거. info(deprecated `withOpacity` 등 33건)는 이번에 건드리지 않는다.
완료 조건: `flutter analyze` error 0, warning 0(info만 남음), 테스트 73개 이상 통과.

## 항목 N1-7 — git 위생
`.runtime/`(adbkey 등 ADB 개인키 포함, ✔ 미추적 상태)를 `.gitignore`에 추가한다. 내용 열기·삭제 금지. `AGENTS.md`/`CLAUDE.md`/`.zcodeignore`는 커밋 대상 아님.

## 제외 (이번에 하지 말 것 — Claude/CEO 후속)
- Supabase Edge Function `openai-proxy`: ✔ 2026-11-03 Claude가 서버에서 직접 읽음. NexusFlow는 별도 프로젝트가 없고 **PlanFlow Supabase 프로젝트(xqvvfnvmytjlblcngipn)를 공유**한다. 이 함수는 `verify_jwt=true`이지만 함수 안에서 사용자·모델·토큰 수·요청 크기를 전혀 검사하지 않고 받은 JSON을 그대로 OpenAI chat/completions로 전달하며 CORS는 `*`이다. 앱에 든 anon 키도 유효한 JWT이므로 키를 가진 누구나 임의 모델로 호출해 OpenAI 비용을 쓸 수 있다. 이 계획에서는 서버를 바꾸지 않는다(PlanFlow도 쓰는지 확인 전에는 수정 금지). Claude가 별도로 처리한다.
- AI 호출 상한/월 쿼터/캐시 설계, 방침의 OpenAI 데이터 사용 옵트아웃, 방침 TODO(시행일·문의처·호스팅 URL), 전송 범위(SMS 본문·알림·OCR·거래처명 50개)의 방침 본문 확장은 문구 결정이 필요해 CEO 확인 후 N2에서 다룬다.
- 출시 계속 여부, 구독/쿼터 정책, iOS·웹 플랫폼.

## 검증·보고
1. `flutter analyze`(error 0·warning 0 목표)와 `flutter test --concurrency=1` 전체. 종료 코드·통과 수 보고.
2. 항목 N1-1·N1-3(매니페스트)·N1-5(1)은 구현을 되돌리면 신규 테스트가 실패하는지 직접 확인.
3. 보고 형식: 브랜치명, 커밋 해시 목록, 항목별 변경 요약, 실행 명령과 종료 코드, 역검증 결과, △ 확인 결과(항목별), 못한 것·남은 위험, 정리 못 한 임시물 경로.
