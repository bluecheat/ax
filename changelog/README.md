# Changelog

릴리스 기록이에요. 사용자는 굳이 볼 필요 없어요. goax는 plugin이라 항상 최신을 쓰면 돼요.

## 버전

- [0.7.19](0.7.19.md) — spec 포함 항목에 출처(요청, 제안)를 적고 없으면 경고, 사전 부검과 운영 영향의 기본값 "기존과 같음, 새 장치 없음", evaluator 의 "빼도 되는 것", 룰 대조의 `extra_rule_files`
- [0.7.18](0.7.18.md) — audit 을 마치면 `last_audit` 이 바뀌어요 (`--skill audit` 이 `.last-audit` 기록) · rule skill 마무리의 `--json` 제거
- [0.7.12](0.7.12.md) — 에이전트 모델을 `config.yml` `agent_models` 로 정해요 · 모든 스크립트의 `--json` 이 한 줄 envelope · `--dry-run` 통일 · smoke 병렬 조각화(188초 → 약 1분) · 실제 설치본 fixture · zsh 검사
- [0.7.11](0.7.11.md) — 새 워크트리에서 `/up` 없이 이어져요 (런타임 상태 템플릿 seed) · zsh `echo` 로 받아도 `--json` 이 안 깨져요 · 에이전트 기본 모델
- [0.7.10](0.7.10.md) — `--next` 가 `의존:` 을 봐요 · 완료 전 룰 대조(G7 · `rules-auditor`) · 관례 위치 · 끝난 spec 후속 작업(`--follow-up`) · 합의 리뷰 상한의 사용자 승인(`--override`)
- [0.7.9](0.7.9.md) — 레인이 보고·검증 뒤 스스로 정리돼요 (`TaskStop` · `ListAgents` 대조) · 레인은 브리프가 허락한 외부 쓰기만 · 종료 응답은 객체로
- [0.7.8](0.7.8.md) — 화면을 만들고 재고 고친 뒤에만 보여주는 `screen` skill · `screen-designer` (외부 도구 없이도, 게이트 20개를 숫자로)
- [0.7.7](0.7.7.md) — 병렬 작업이 서로 상태를 덮지 않아요 (`.ax/tasks/`) · 스킬 description 을 발동 조건만으로 · 훅 출력 10,000자 상한 · 에러가 다음 할 일을 알려줘요
- [0.7.6](0.7.6.md) — 무관한 커밋엔 spec 경고가 한 줄만 · TS 타입 선언 시크릿 오탐 · 위반마다 file:line · 스크래치패드 정리가 안 막혀요 · `contract:` 추적 · 레인 공용 자원
- [0.7.5](0.7.5.md) — 인계 노트에 spec ID 만 적어도 Stop 게이트가 알아봐요
- [0.7.4](0.7.4.md) — 레인의 일부만 맡겨도 원장이 그대로 적어요 (`--dispatch T010,T011` · `mark-task --task T010,T011`)
- [0.7.3](0.7.3.md) — audit 이 경고만 있는 룰을 만들던 것: 룰 본문은 가이드("어떻게 해야 하나")부터, grep 경고는 커밋을 멈춰야 하는 룰에만 · "집행 사다리" → "막는 방법 우선순위"
- [0.7.2](0.7.2.md) — task 하나를 끝냈는데 본문에 이름만 나온 다른 task 까지 완료로 바뀌던 것 (`mark-task.sh`)
- [0.7.1](0.7.1.md) — lint 결과가 모델에게 닿고, 품질 설정 완화는 이유부터, 압축 뒤에도 위치를 기억해요 · 응답 이모지 정리
- [0.7.0](0.7.0.md) — 룰을 읽기 전엔 편집을 막고, 되돌리기 어려운 명령은 사실부터 적게 해요 · spec/ADR ID 가 브랜치끼리 안 겹쳐요
- [0.6.3](0.6.3.md) — 0.6.2 의 두 자리: `--delta` 가 1 라운드에서 "전부 바뀜" 이라고 하던 것(이름표를 경로로 씀) · 긴 한글 placeholder 줄이 `cut -c` 바이트 절단으로 JSON 을 깨던 것(리눅스만)
- [0.6.2](0.6.2.md) — spec 합의 리뷰 마찰 절감: 라운드는 본 만큼만(재사용·교체) · architect·evaluator 병렬 + 검토 범위 분리 + `## 비차단` · `--delta`/`--fixup`/`--stage tasks` · 인라인 코드 placeholder 오탐 · `friction` 사전 승인(C0) · `update-state` 자가 복구 · 리뷰 원장 gitignore
- [0.6.1](0.6.1.md) — external 룰의 "자동 실행 안 됨" 경고(I6)가 git 프로젝트에서 한 번도 안 뜨던 것 + 임시 파일·git 이 막힌 환경에서 doctor·`up` 이 틀리게 통과하던 것 (일반 환경 체감 없음) + eval 이 hook·스크립트 층까지
- [0.6.0](0.6.0.md) — 룰의 `검출 패턴:` 마커를 실제로 집행 (grep 룰의 승격 = 집행)
- [0.5.13](0.5.13.md) — `spec-completion-gate.sh` 가 spec 없는 triage 직후 매 커밋마다 jq 에러를 찍던 것
- [0.5.12](0.5.12.md) — 상태 파일을 쓰는 SKILL.md 인라인 jq 가 무락이던 것 (`update-task.sh` 신설 · `update-state.sh --skill` · 20군데 흡수 · writer 계약 · `goax_help`)
- [0.5.11](0.5.11.md) — 인계 노트가 세 번째 상태 파일이던 것 (`.ax/docs/STATUS.md` → `current-task.json` 의 `handoff`)
- [0.5.10](0.5.10.md) — dry-run 이 spec 번호를 태우던 것 (예약은 쓰기인데 호출부가 --dry-run 을 안 넘김) + 중첩 `.suggested` gitignore 구멍
- [0.5.9](0.5.9.md) — I5 가 pre-commit hook 을 늘 미등록으로 세던 것 (glob 디스패처를 안 봐서 — 문서는 처음부터 맞게 적혀 있었어요)
- [0.5.8](0.5.8.md) — 한글을 반으로 가르며 awk 를 죽이던 길이 상한, 그 실패가 ok 로 나가던 것 (`GOAX_AWK_CLIP` 낱말 경계 clip SSOT + build-memory 자기 점검)
- [0.5.7](0.5.7.md) — 안전망이 반쪽만 켜져 있던 자리 넷: 시크릿 SSOT · 파일 쓰기 락 6곳 · zero-verify 주석 파서 · warning 회귀 (+ 리눅스 stat·멀티바이트 브래킷)
- [0.5.6](0.5.6.md) — 리눅스에서 placeholder 게이트가 조용히 꺼져 있던 것 (GNU grep 의 `[가-힣]` 범위 거부)
- [0.5.5](0.5.5.md) — 게이트가 서 있는 바닥: 원장 락 · 템플릿이 게이트를 통과하게 · 막히면 닫히게 (멀티모델 리뷰 P0 11·P1 19 반영)
- [0.5.4](0.5.4.md) — hook 도달 범위: SubagentStart 포인터 · Stop 게이트 · 주입 중복 제거(실측 1,200회) · 인계 노트 기한 추적
- [0.5.3](0.5.3.md) — 산문이던 진단을 스크립트로(rules·spirit 폐기, doctor-scan 도달 지도) + 세션 간 인계 노트 STATUS.md
- [0.5.2](0.5.2.md) — 계획 시점의 합의 리뷰(architect → evaluator, Size 축) + 하네스 위치만 보여주는 HUD
- [0.5.1](0.5.1.md) — 문서가 앞서 있던 엣지 셋을 코드로: 레인 원장 · 레인 모드 · evaluator 게이트
- [0.5.0](0.5.0.md) — 0에서 1로 가는 길과, 가를 수 있는지부터 묻는 병렬
- [0.4.2](0.4.2.md) — 검색이 슬러그를 넘어서고, 설치가 파일이 됐어요
- [0.4.1](0.4.1.md) — 하네스 테제의 빈 절반 채우기 + 실사용에서 드러난 결함 정리
- [0.4.0](0.4.0.md) — 공개 준비: 훅 우회 차단 + 집행 강도의 정직한 문서화
- [0.3.1](0.3.1.md) — 집행 실체 검증 (I6·sensor liveness) + git hook 전 환경 기본
- [0.3.0](0.3.0.md) — 재베이스라인: 행동 스캐폴딩 lean 전환 + model_tier 분기
- [0.2.5](0.2.5.md) — 플러그인 전면 정비: SSOT 버그·유령 참조 제거 + smoke 재작성
- [0.2.4](0.2.4.md) — triage 4단계 역면접(Reverse Interview) + intent_notes 스키마 실체화
- [0.2.3](0.2.3.md) — MEMORY.md 회상 인덱스 품질·토큰 개선
- [0.2.2](0.2.2.md) — triage-search 공백 키워드 크래시 수정
- [0.2.1](0.2.1.md) — triage 검색 연관성·토큰 효율 개선 + MEMORY.md·BM25 인덱스
- [0.2.0](0.2.0.md) — OpenCode Hybrid 호환 + AGENTS.md Constitution SSOT
- [0.1.20](0.1.20.md) — 보안 경화 + CLI-agnostic fallback + L3 일반화 + slash wrapper 폐기
- [0.1.19](0.1.19.md) — audit §4.2 압축·탈맥락 원칙 박스
- [0.1.18](0.1.18.md) — brownfield 보호 + spec-validate visibility + friction anti-pattern + install→up rename
- [0.1.17](0.1.17.md) — doctor 시각화 개편 (emoji 매핑 + Plugin update 단일 y/n + changelog 발췌)
- [0.1.16](0.1.16.md) — SDD 슬림화 (plan.md 폐기 + tier 2 단계 + spec-validate 강화)
- [0.1.15](0.1.15.md) — spec/README 출고 제거 (Layer 3 책임 분리)
- [0.1.14](0.1.14.md) — Confirmation Friction Policy
- [0.1.13](0.1.13.md) — MANIFEST install 검증 + rules-tokens 재작성
- [0.1.12](0.1.12.md) — ops.md opt-in 강등
- [0.1.11](0.1.11.md) — audit 3단계 강제 + mistake archive
- [0.1.10](0.1.10.md) — mistake skill 본문 작성 강제 + template 청소
- [0.1.9](0.1.9.md) — rule-enforcement 스키마 + mistake/audit 분리 + CLAUDE.md no-append
- [0.1.8](0.1.8.md) — capture 안전성 + install upgrade-safe (mistake loop 기반 다지기)
- [0.1.7](0.1.7.md) — hook bootstrap guard + CONVENTION 카운트 정확화 + onboarding Sub-Q5 codify
- [0.1.6](0.1.6.md) — skill 명명 일관화 + null-guard + doctor disclosure + plugin perspective cleanup
- [0.1.5](0.1.5.md) — hook `set -e` 일관 제거 + 신규 hook 가드 #5 #6
- [0.1.4](0.1.4.md) — awk count 패턴 수정 + 신규 project hook 4가지 가드 + CONVENTION 형식 통일
- [0.1.3](0.1.3.md) — state.json 버전 stamp + hook chain safety + xargs 보안 hardening
- [0.1.2](0.1.2.md) — 템플릿 이주 (`_TEMPLATE` 인스턴스 디렉토리에서 `_templates/`로 통합, 우회 필터 5군데 제거)
- [0.1.1](0.1.1.md) — mistakes 자기충돌 차단 + SSOT 안내 정정 + @import 클레임 정합화 + hook modernization
- [0.1.0](0.1.0.md) — Initial release

## 업데이트

```
/plugin marketplace update goax
/plugin install goax
```

이게 끝이에요.
