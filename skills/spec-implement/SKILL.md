---
name: spec-implement
description: "tasks.md 의 미완료 항목(- [ ])을 실제로 실행할 때 써요 — 레인 배정이 끝난 tasks.md 를 돌릴 때도 이 skill 이에요. 트리거: '구현 시작', 'tasks 실행', 'task 진행', '레인 실행', '레인으로 돌려', '/spec-implement'. 안 쓰는 경우: tasks.md 가 아직 없을 때(spec-tasks), 레인을 어떻게 가를지 정할 때(lane), spec 없이 들어온 새 작업 요청 '구현해줘'(triage 가 먼저)."
---

# spec-implement — 구현 단계

## 시작 전 필수
`.ax/spirit/values.md`, `tone.md` 따라요.

## 발동 트리거
- `/spec-implement`
- "spec 005 구현 시작"
- "tasks.md 실행해줘"
- "다음 task 진행"
- "레인 실행", "레인으로 돌려줘" (tasks.md 에 `레인:` 배정이 있을 때 — 없으면 `/lane` 먼저)

## 1. 컨텍스트 로드

```bash
SPEC=$(jq -r '.spec_dir | split("/") | .[-1]' .ax/current-task.json 2>/dev/null)
SPEC_DIR=".ax/docs/spec/$SPEC"

# 필수 파일 검증 (plan.md 폐기 — spec.md + tasks.md 만)
for f in spec.md tasks.md; do
 [ ! -f "$SPEC_DIR/$f" ] && { echo "$f 누락 — 먼저 작성"; exit 1; }
done

# 다음 미완료 task 찾기 — 없으면 끝난 게 아니라 §8 완료 게이트로 가요 (게이트가 완료를 판정해요)
# 맨 grep 은 템플릿 펜스 안의 예시(`- [ ] T001 [P] [AC2] <한 줄 설명>`)를 집어요 — mark-task.sh --next 는 펜스 밖만 봐요.
# 의존(`의존:` 줄)이 전부 [x]·[~] 인 첫 미완료 task 를 골라요 — tasks-plan.sh 와 같은 파서예요.
NEXT_JSON=$(bash .ax/scripts/bash/mark-task.sh --spec "$SPEC" --next --json)
NEXT_TASK=$(printf '%s\n' "$NEXT_JSON" | jq -r '.result.task // empty')
if [ "$(printf '%s\n' "$NEXT_JSON" | jq -r '.result.blocked // false')" = true ]; then
 printf '%s\n' "$NEXT_JSON" | jq -r '.next_step'     # 미완료는 있는데 전부 의존에 막혔어요 — 끝난 게 아니에요. §6 처럼 halt
elif [ -z "$NEXT_TASK" ]; then
 echo "미완료 task 없음 → §8 완료 게이트로"
fi
```

context로 로드:
- `CLAUDE.md` (Layer 1)
- `<영향 받는 모듈>/CLAUDE.md` (Layer 2)
- `$SPEC_DIR/spec.md` (요구사항 + §7.5 Technical Context)
- 관련 ADR `docs/adr/<id>-*.md` (설계 결정 — spec.md §7.5 의 *진입 ADR* 인용)
- `$SPEC_DIR/tasks.md` (체크리스트)

## 1.5 진입 게이트 — `[P]` 주장 검증 + 실행 모드 결정

`lane` 을 거쳤든 안 거쳤든 여기서 다시 확인해요. 계획서가 권고한 것을 실행자가 검사하지
않으면, 계획을 건너뛰는 순간 방어가 0 이에요.

```bash
PLAN=$(bash .ax/scripts/bash/tasks-plan.sh --spec "$SPEC" --json)
VIOL_N=$(printf '%s\n' "$PLAN" | jq '.result.violations | length')
if [ "$VIOL_N" -gt 0 ]; then
 printf '%s\n' "$PLAN" | jq -r '.result.violations[] | "  \(.tasks | join("↔")) — \(.file)"'
 echo "[P] 인데 파일이 겹치는 task 가 ${VIOL_N}쌍 — 진행 중단. tasks.md 를 먼저 고치세요 (/lane)"
 exit 1
fi

LEDGER=$(bash .ax/scripts/bash/lanes-dispatch.sh --spec "$SPEC" --status --json)
LANE_N=$(printf '%s\n' "$LEDGER" | jq '.result.lanes | length')
CONFLICT_N=$(printf '%s\n' "$LEDGER" | jq '.result.lane_file_conflicts | length')
[ "$CONFLICT_N" -gt 0 ] && { printf '%s\n' "$LEDGER" | jq -r '.next_step'; exit 1; }
```

| `LANE_N` | 모드 | 어디로 |
|---|---|---|
| 0 | **단일 레인** — 이 세션이 순차로 구현해요 | §3 |
| > 0 | **레인 모드** — 이 세션은 코디네이터, 구현은 `lane-worker` | §3.5 |

사용자가 "레인으로 돌려" 라고 했는데 `레인:` 이 없으면 `/lane` 로 먼저 배정해요. 배정은
판단이라 여기서 대신 정하지 않아요 — 원장에 없는 배정은 다음 세션이 못 봐요.

## 1.6 phase 기록 — HUD 가 여기서 움직여요

구현이 시작됐다는 사실을 파일에 적어요. 이 한 줄이 없으면 statusline 이 구현 내내 `tasks` 에
멈춰 있어요 (이전 판까지의 실제 결함 — spec-implement 가 phase 를 안 썼어요).

```bash
# 이 작업의 id 를 진입할 때 한 번 잡아 두고 이후 갱신에 계속 넘겨요. 같은 프로젝트에서 다른 세션이 다른 작업을
# 열면 current-task.json 의 "지금 작업" 이 바뀌는데, --task 를 주면 내 작업 파일(.ax/tasks/<id>.json)만 고쳐요.
# triage 가 이 대화에서 연 작업 id 가 우선이에요 — 모를 때만 지금 작업을 읽어요 (그 사이 다른 세션이 바꿨을 수 있어요)
WORK_ID="${WORK_ID:-$(jq -r '.task_id // empty' .ax/current-task.json 2>/dev/null)}"   # tasks.md 의 T0NN 과 다른 작업 id 예요
bash .ax/scripts/bash/update-task.sh --phase implementing ${WORK_ID:+--task "$WORK_ID"} --json
bash .ax/scripts/bash/update-state.sh >/dev/null 2>&1 || true    # HUD 캐시 (review 단계 표시 여부)
```

## 2. Friction 모드 결정 — Confirmation Friction Policy 적용

policy SSOT: `.ax/docs/reference/confirmation-policy.md` (Decision Rules C1~C5).

```bash
# 1. config 읽기
CONF_MODE=$(awk '/^confirmation:/{f=1;next} f && /^[a-z]/{exit} f && /^  mode:/{print $2; exit}' \
            .ax/config.yml 2>/dev/null)
CONF_MODE="${CONF_MODE:-phase_gate}"   # default

L3_OVERRIDE=$(awk '/^confirmation:/{f=1;next} f && /^[a-z]/{exit} f && /^  l3_override:/{print $2; exit}' \
              .ax/config.yml 2>/dev/null)
L3_OVERRIDE="${L3_OVERRIDE:-per_task}"

MISTAKE_THRESHOLD=$(awk '/^confirmation:/{f=1;next} f && /^[a-z]/{exit} f && /^  mistake_threshold:/{print $2; exit}' \
                    .ax/config.yml 2>/dev/null)
MISTAKE_THRESHOLD="${MISTAKE_THRESHOLD:-3}"

# 2. current-task.json 에서 분류 결과 읽기
TASK_RISK=$(jq -r '.risk // "L0"' .ax/current-task.json)
TASK_DOMAIN=$(jq -r '.domain // "default"' .ax/current-task.json)
TASK_FRICTION=$(jq -r '.friction // empty' .ax/current-task.json)   # 사용자가 이 task 에 미리 준 확인 강도 (C0)

# 3. effective mode 결정 (priority: C5 > C3 > C0 > C1)
EFFECTIVE_MODE="${TASK_FRICTION:-$CONF_MODE}"               # C0: task 단위 사전 승인이 config 기본값보다 우선해요
[ "$TASK_RISK" = "L3" ] && EFFECTIVE_MODE="$L3_OVERRIDE"   # C5: L3 override — 사전 승인도 못 넘어요

# 4. mistake recurrence 체크 (C3)
RECURRENCE=$(grep -lE "^category:.*\\b${TASK_DOMAIN}\\b" .ax/mistakes/*.md 2>/dev/null | wc -l | tr -d ' ')
[ "$RECURRENCE" -ge "$MISTAKE_THRESHOLD" ] && CATEGORY_GATED=true
```

`TASK_FRICTION` 은 사용자가 **이 task 에 한해** 확인 강도를 말한 걸 triage 가 `update-task.sh --set friction=…`
으로 적어 둔 값이에요 (triage §3.5 "friction — 자연어로 받아요"). 대화에서 들은 걸 이 세션이 기억하는 게 아니라
파일에서 읽어요 — 압축 뒤에도, 다음 세션에도 같은 답이 나와야 해요. 없으면 config 기본값이에요.

**값이 있으면 진입 때 한 줄 되비춰요** — 새 세션은 지난 세션이 준 승인을 이 줄로만 알아요. 되묻지 않아요:

```
 friction  autopilot — triage 사전 승인 (task 2026-09-22-017 · 2026-09-22T08:41Z). 바꾸려면 말씀
```

사용자가 구현 도중에 "이제부터 물어봐" · "그냥 쭉 해" 처럼 바꾸면 triage 와 같은 기준(의도 · 확신 없으면 안 적음)으로
`bash .ax/scripts/bash/update-task.sh --set friction=<모드> --json` 으로 **파일에 먼저** 적고 같은 줄로 되비춰요.
§4 의 Phase 경계마다 `jq -r '.friction // empty' .ax/current-task.json` 을 다시 읽어 `EFFECTIVE_MODE` 를 다시
정해요 — 진입 때 한 번 읽은 값으로 끝까지 가면 도중에 바꾼 값이 반영되지 않아요.

결정 결과:
- `EFFECTIVE_MODE = autopilot` → 모든 task silent, 실패·범위이탈·elevated 만 halt
- `EFFECTIVE_MODE = phase_gate` → Phase 경계에서만 사용자 확인 (정보 밀도 풍부)
- `EFFECTIVE_MODE = per_task` → 매 task 강제 게이트 (legacy + L3 override)
- `CATEGORY_GATED = true` → mistake 누적 카테고리 task 만 추가 게이트

## 3. Task 실행 흐름

**화면이 산출물인 task**(화면·부품·문구를 만들거나 고치는 task)는 `screen` skill 절차로 돌려요 — 스펙 표를 먼저
채우고 screen-designer 가 구현·렌더·실측한 뒤 `screen-report-check.sh` 로 리포트를 판정해요. task 의 `검증:` 은
그 판정(`verdict: 통과`, 렌더 도구가 없으면 `실측 아님` + 미해결 확인)으로 대신해요.

### 3.1 Silent 진행 (autopilot / phase_gate 의 phase 내부)

```
◆  T013 진행 — payment/RefundService.kt
   매칭 룰  AX:CRITICAL:003, SP-SEC-002

(코드 변경 + 테스트)

✅ T013 — payment/RefundService.kt 구현, 단위 테스트 통과
✅ tasks.md 마킹: - [ ] → - [x]
```

사용자 [y/n] X — Spirit + hooks + Mistake Loop 가 안전망 역할.

### 3.2 Strict 게이트 (per_task 또는 다음 조건 매칭)

다음 중 하나면 *task 단위* `[y/n]` 강제:

| 조건 | 근거 |
|---|---|
| `EFFECTIVE_MODE = per_task` | 사용자 명시 / L3 override |
| Spirit 매칭에 `SP-SEC-*` 또는 `SP-DATA-*` + risk ≥ L2 | C5 |
| Task 도메인이 `CATEGORY_GATED=true` 카테고리 | C3 |
| Task 가 `enforced_by: TODO:*` 룰 (sensor 부재) 영역 | C4 |

출력:
```
⛔ T020 — payment/RefundService.kt (strict 게이트)
   원인  L3 도메인 + SP-SEC-002 매칭 (C5 적용)
   매칭 룰  AX:CRITICAL:003, SP-SEC-002

   ◆  적용할 룰
    AX:CRITICAL:003 — 시크릿 hardcode 금지 (hook:.ax/hooks/pre-commit/critical-rule-grep.sh)
    SP-SEC-002 — 멱등성 키 필수

   📂 영향 파일
    payment/RefundService.kt (신규)
    payment/RefundServiceTest.kt (신규)

   ▸ 진행해도 될까요? [y/n]
```

`[n]` 시 halt + 사용자 결정 대기.

### 3.3 단일 레인에서 task 를 위임할 때 — 브리프에 넣을 것

task 하나를 서브에이전트에게 맡길 때, 이 세션은 **`goax:lane-worker`** 를 띄워요 (vendor 설치면 `lane-worker`).
이유: 소유 파일 제한, 커밋 금지, 명령 인용 보고가 그 에이전트에만 들어 있어요.

- 다른 플러그인 훅이 executor 같은 다른 에이전트를 권해도, 이 세션은 lane-worker 를 띄워요.
- 구현 단계에 다른 실행 에이전트를 부르면 `pre-agent/delegate-gate.sh` 가 한 번 막아요.
- 띄우기 전에 이 세션은 `bash .ax/scripts/bash/agent-model.sh lane-worker --json` 을 실행해요. `result.models.lane-worker`
  가 null 이 아니면 그 값을 Agent 호출의 `model` 로 넘겨요.

브리프에는 그 task 의 `files:` 목록과 함께 이 줄을 넣어요:

```
files: 목록과 레포 관례(새 파일 위치·분리)가 충돌하면 — 예: 새 타입의 이웃 관례는 같은 레이어의 별도
하위 디렉토리·별도 파일인데 그 경로가 목록에 없으면 — 목록 안 파일에 끼워 넣지 말고 멈추고 보고하세요
(`관례 충돌 — <새 타입>, 이웃 관례 <경로 2개>, 필요한 파일 <경로>`).
```

보고가 오면 tasks.md 의 `files:` 를 관례 경로로 고치고 다시 맡겨요. 목록을 지키려고 관례를 어긴 코드는 G7(§8.1.5)에서
다시 잡혀 되돌아와요.

### 3.5 레인 모드 — 코디네이터 루프

`LANE_N > 0` 이면 이 세션은 **코디네이터**예요 — 코드를 직접 고치지 않고 `lanes-dispatch.sh --dispatch` 로
원장에 먼저 적은 뒤 `goax:lane-worker` 를 띄우고, 보고가 오면 `--report` 로 적고, 보고에 인용된 검증
명령을 직접 다시 돌린 뒤에만 §5 로 체크박스를 켜요. 루프 전체(준비 task 묶기 · 브리프 · 격리 · 보고
수신 · 바뀐 이름 인계 · 항목별 재디스패치 · 종료 조건 · 통합 검증)는 **`references/lane-mode.md`** 를
읽고 그대로 따라요. 단일 레인이면 읽지 않아요.

## 4. Phase 경계 게이트 — 정보 밀도 풍부

`tasks.md` 의 `## Phase N` 섹션 경계에서 (`EFFECTIVE_MODE = phase_gate` 일 때) 1회 확인. 형식적 [y/n] X — *의사결정 컨텍스트* 출력:

```
◆  Phase 2 → Phase 3 전환

│  ✅ 완료 — Phase 2 (T007~T012, 6 task, 12분 소요)
│   └─ commerce-data 4 파일 — port + service + adapter 통합
│
│  📍 다음 — Phase 3 (T013~T015, 3 task)
│   └─ commerce-batch — HandlerRegistry / R-P-W / cron 등록
│
│  ◆  적용될 룰 (Phase 2 와의 차이)
│   + SP-OPS-002 — chunk size 명시 (Phase 3 신규)
│   + SP-DATA-007 → 그대로 유지
│
│  📂 영향 파일 (예정)
│   commerce-batch/.../HandlerRegistry.kt (신규)
│   commerce-batch/.../DispatchJobConfig.kt (신규)
│   .deploy/commerce/values.yml (cron 추가)
│
│  ❗ 주의
│   T013 의 HandlerRegistry 가 Phase 2 의 ScheduledNotificationHandler 인터페이스에 의존.
│   Phase 2 결과물 검토 권장.
│
└  ▸ 진행 / 변경 사항 있으면 말씀
```

핵심: 이전 Phase 결과 요약 + 다음 Phase 파일 + 적용 룰 delta + 의존성 주의. *비판적 사고가 작동하도록* 정보 제공. `Phase N → Phase N+1` 전환 외에는 묻지 않음.

끝난 Phase 를 evaluator 에게 따로 보일지(Phase 리뷰, 선택)는 `references/phase-review.md` 를 따라요. 입력을 거르는 task 가 있던 Phase 면 띄워요.
경계에 설 때마다 §2 의 `TASK_FRICTION` 을 파일에서 다시 읽어요 — 도중에 사용자가 바꾼 값은 파일에만 있어요.
`autopilot` 이면 이 박스를 찍지 않고 넘어가요 (사용자가 이미 준 답이에요). L3 override(C5) 는 그래도 우선해요.

## 5. 완료 마킹 — silent

```bash
# 방금 끝낸 task 의 ID 를 변수로 — 예시값을 그대로 쓰면 엉뚱한 task 가 체크돼요.
TASK_ID="$COMPLETED_TASK_ID"     # 예: T013

# 체크박스는 mark-task.sh 가 켜요 — 줄 앞 ID 만 보고, 펜스 안은 건너뛰고, 락을 잡고, [x] 가 정확히 하나 늘었는지 확인해요.
# 인라인 sed(`.*T013`)는 본문에 다른 task 를 언급한 줄("T009 가 해소")까지 켰어요.
bash .ax/scripts/bash/mark-task.sh --spec "$SPEC" --task "$TASK_ID" --json
# 의도적 보류는 --state '~' (사유는 task 줄에 `보류: <사유>` 로 적어요)
# 레인 보고로 여러 task 가 한꺼번에 검증을 통과했으면 --task T010,T011 — 하나라도 없으면 아무것도 안 켜요
```

각 task 완료 후 1줄 보고 (대화 [y/n] X):
```
✅ T020 — payment/RefundService.kt 구현, 단위 테스트 통과
```

레인 모드에선 **코디네이터만** 켜요 — 원장에 `보고:` 가 적힌 뒤, 검증 명령을 직접 돌린 뒤에요.
레인이 켜면 `tasks-gate.sh` G5 가 "보고 없이 완료 표시" 로 잡아 완료를 막아요.

## 6. 실패 처리 (halt) — 모드 불문 강제

테스트 실패·빌드 실패·룰 위반 시:
```
❌ T020 실패
 원인: RefundService.kt:42 — AX:CRITICAL:003 위반 (PG 키 평문)
 조치: secrets-vault 사용으로 수정 후 재시도

 진행 중단해요. 사용자 확인 필요.
```

자동 우회 X. 사용자 결정 받음. mistake 캡처는 audit 으로 위임.

**멈추면 인계 노트에 적어요** — 다음 세션(또는 압축 뒤의 이 세션)이 "어디서 왜 멈췄는지" 를 대화가
아니라 파일에서 읽게요:

```bash
bash .ax/scripts/bash/status-note.sh --set now "spec $SPEC 구현 중 — T0NN 에서 halt: <사유 한 줄>" --json
bash .ax/scripts/bash/status-note.sh --add open "<사용자 결정이 필요한 것>" --json      # 결정 대기일 때만
```

이 노트를 안 쓰고 넘어가도 완전히 조용하진 않아요 — 턴이 끝나는 시점에 `stop/spec-gate.sh`
가 한 번 더 봐요. `implementing`/`review` phase 인데 `tasks-gate.sh` 가 여전히 실패면, 이 노트가
24시간 이내 시각으로 없는 한 그 턴의 종료를 한 번 막아요 (세션당 상한 있음). 그러니 halt 할 땐
위 두 명령을 실제로 실행해요 — Stop 게이트를 피하려고가 아니라, 다음 세션이 볼 유일한 창구라서요.

## 7. 범위 이탈 / Elevated — 모드 불문 강제

다음은 mode 불문 즉시 halt:
- task 가 `tasks.md` 에 명시되지 않은 파일 수정
- 외부 명령(`rm -rf`, `git push --force`, 외부 API 호출, secrets 접근)
- `.ax/config.yml` 의 `protected_paths` 매칭

```
⛔ 범위 이탈 감지
 task: T020 (payment/RefundService.kt 만 명시)
 시도: payment/PaymentGateway.kt 수정 (tasks.md 외)

 사용자 결정 필요. tasks.md 갱신 또는 작업 중단 중 선택.
```

## 8. 모든 task 완료 시 — 게이트 + evaluator

완료 판정은 게이트에 위임해요. 빈 체크박스만 세면 (a) 수용 기준은 안 채워졌는데 task 만 끝난
경우, (b) 미완료를 지워서 통과시킨 경우, (c) 레인이 보고 없이 체크박스를 켠 경우를 구분 못 해요.
그리고 **체크박스를 채운 세션이 검사받는 세션이면 그건 게이트가 아니라 자기보고예요.** 그래서
size×risk 가 높으면 다른 컨텍스트가 한 번 봐야 완료예요 (G6).

```bash
GATE=$(bash .ax/scripts/bash/tasks-gate.sh --spec "$SPEC" --json)
COMPLETE=$(printf '%s\n' "$GATE" | jq -r '.result.complete')
OPEN=$(printf '%s\n' "$GATE" | jq -r '.result.open')
REVIEW_REQ=$(printf '%s\n' "$GATE" | jq -r '.result.review_required')
VERDICT=$(printf '%s\n' "$GATE" | jq -r '.result.review_verdict // ""')

if [ "$OPEN" != "0" ] || [ "$(printf '%s\n' "$GATE" | jq -r '.result.task_count_drop')" != "0" ] \
   || [ "$(printf '%s\n' "$GATE" | jq '.result.ac_uncovered | length')" != "0" ] \
   || [ "$(printf '%s\n' "$GATE" | jq '.result.dispatched_unreported + .result.done_without_report | length')" != "0" ]; then
 printf '%s\n' "$GATE" | jq -r '.next_step'
 echo "  → 남은 걸 끝내거나, 의도적 보류면 `- [~] T0NN … 보류: <사유>` 로 표기하세요."
 exit 0
fi
```

여기까지 왔으면 task 는 끝났어요. 리뷰어를 띄우기 전에, 이 세션은 **전체 검증을 기록해요** (G8).
이유: task 마다 돌린 검증 명령은 일부 테스트만 고른 명령일 수 있어서, 다른 모듈의 실패를 보지 못해요.

```bash
bash .ax/scripts/bash/zero-verify.sh --record "$SPEC" --json | jq -r '.next_step, (.result.checks[]|select(.ok==false)|.tail_lines[])'
```

- 이 명령은 `.ax/config.yml` 의 `commands.*` 를 전부 실행하고 결과를 `$SPEC_DIR/verify.json` 에 남겨요.
  `--cmd` 나 `--only` 와 함께 쓰면 거부돼요.
- 실패하면, 이 세션은 원인을 고치고 같은 명령을 다시 실행해요.
- 기록 뒤에 코드를 고치면 기록이 낡아요. 그러면 `tasks-gate.sh` 가 `verify_state: stale` 을 내고, 이 세션은 다시 기록해요.
  커밋만 한 경우는 낡은 게 아니에요.
- `commands.test` 가 비어 있으면 G8 은 요구하지 않아요 (`verify_state: unconfigured`).

이제 verdict 에 따라 나눠요:

| `REVIEW_REQ` | `VERDICT` | 할 것 |
|---|---|---|
| true | 없음 | **§8.1 evaluator 호출** — 필수예요 (size L 이상 · M×L3). §8.1.5 룰 대조와 한 메시지에 같이 띄워요 |
| false | 없음 | `EFFECTIVE_MODE = autopilot` 이면 생략, 그 외엔 한 번만 제안: "evaluator 리뷰 돌릴까요?" |
| * | `진행` | §8.2 완료 |
| * | `보강 필요` | review.md 의 지적 하나하나를 task 로 옮겨요 (`- [ ] T1NN [ACn] <지적> — files: …`), §3 으로 돌아가요. 끝나면 evaluator 를 **다시** 띄워요 — review.md 는 evaluator 가 덮어써요 |
| * | `재논의 필요` | halt. 사용자 결정 — spec 자체를 다시 봐야 한다는 뜻이에요 |

`VERIFY=$(printf '%s\n' "$GATE" | jq -r '.result.verify_state')` 가 `missing`, `stale`, `mismatch`, `fail` 중 하나면, 이 세션은 위 `--record` 를 먼저 실행해요.

룰 대조(G7 — `review-rules.md`)도 같은 표예요: 필수 여부는 `REVIEW_REQ` 와 같고, `RULES_VERDICT=$(printf '%s\n' "$GATE" | jq -r
'.result.rules_review_verdict // ""')` 가 없으면 §8.1.5, `보강 필요` 면 위반을 task 로 옮겨 §3 으로 갔다가 rules-auditor 를 다시 띄워요.

`재논의 필요`·`보강 필요` 로 이 턴이 그냥 끝나면 `stop/spec-gate.sh` 가 한 번 더 잡아요 —
phase 가 `implementing`/`review` 인데 `tasks-gate.sh` 가 아직 실패면, §6 의 인계 노트(24시간 이내)가
없는 한 턴 종료를 한 번 막고 되돌려보내요. 정상 완료(§8.2, `reset-task.sh` 가 phase 를 `idle` 로
되돌림)에는 적용되지 않아요.

### 8.1 evaluator — 새 컨텍스트로, 산출물만 주고

`Agent` 도구로 `goax:evaluator` 를 띄워요 (vendor 설치면 `evaluator`). **이 대화를 넘기지
않아요.** 구현 과정을 본 컨텍스트는 자기가 내린 결정의 근거를 이미 "맞다" 고 판단한 상태라
같은 맹점을 그대로 가지고 검토해요. **모델** — 띄우기 전에 `bash .ax/scripts/bash/agent-model.sh evaluator rules-auditor --json` 을 돌려 `result.models.<이름>` 이 null 이 아니면 그 값을 Agent 호출의 `model` 로 넘겨요. null 이면 넘기지 않아요 (에이전트 정의의 기본값 — 팀은 `.ax/config.yml` 의 `agent_models` 로 바꿔요). 브리프에 넣는 건 이 넷뿐이에요:

- spec — `$SPEC_DIR/spec.md`
- ADR — spec.md §7.5 의 진입 ADR 경로들
- diff 범위 — 브랜치면 `git diff <base>...HEAD`, 아니면 spec 시작 이후 (`current-task.json` 의
  `started_at` 부터 `git log --since`) + 워킹 트리 (`git diff HEAD`)
- 산출물 — `$SPEC_DIR/review.md` 에 직접 쓰고, **첫 줄은 `verdict: 진행 | 보강 필요 | 재논의 필요`**, 둘째 줄은 `model: <모델>` (브리프에 `모델: <넘긴 값 또는 에이전트 기본값>` 을 적어요)

띄우기 전에 phase 를 `review` 로 적어요 — HUD 체인의 `review ●` 가 여기서 켜져요:

```bash
bash .ax/scripts/bash/update-task.sh --phase review ${WORK_ID:+--task "$WORK_ID"} --json
```

evaluator 가 파일을 직접 써요. 코디네이터는 결과를 받아 적지 않아요 — 받아 적는 순간 검사받는
쪽이 검사 기록을 쓰게 돼요. 돌아오면 `tasks-gate.sh` 를 다시 돌려요. G6 이 review.md 의 첫 줄을
읽어 판정해요. `보강 필요` 로 §3 에 돌아갈 땐 phase 를 다시 `implementing` 으로 되돌려요. 지적을 사용자에게 올릴 때는 "직접 확인함" 과 "리뷰어 주장" 을 나눠요 (`references/phase-review.md`).

### 8.1.5 룰 대조 — rules-auditor, 새 컨텍스트로 (G7)

편집 훅은 룰 경로를 알려주고 `rule-read-gate.sh` 는 읽었는지만 봐요 — 지켰는지, 새 파일이 이웃 관례(위치·이름·분리)를
따랐는지는 evaluator 의 범위도 아니에요. 그래서 완료 전에 따로 대조해요. 범위는 스크립트가 정해요:

```bash
SCOPE=$(bash .ax/scripts/bash/rules-audit-scope.sh --spec "$SPEC" --json)   # 변경 파일마다 걸린 룰 · 상시 룰 · 새 파일
printf '%s\n' "$SCOPE" | jq -r '.next_step, .warnings[]?'   # warnings — config.yml extra_rule_files 중 없는 경로
```

`Agent` 도구로 `goax:rules-auditor` 를 띄워요 (vendor 설치면 `rules-auditor`) — evaluator 와 **한 메시지에 같이**, 서로의
파일은 브리프에 넣지 않아요. 브리프는 `SCOPE` 의 result(JSON 그대로) · diff 범위(§8.1 과 같은 base) · 산출물 경로
(`result.review_file`, 첫 줄 `verdict: 진행 | 보강 필요`, 둘째 줄 `model:`) 뿐이에요. 이 대화는 넘기지 않아요. 파일은 rules-auditor 가 직접
써요 — 코디네이터가 받아 적지 않아요. 돌아오면 `tasks-gate.sh` 를 다시 돌려요. `SCOPE` 가 skipped(변경 0)면 브리프 대신
`review-rules.md` 를 rules-auditor 에게 "변경 0 — 진행" 으로 쓰게 해요.

### 8.2 완료

```bash
if [ "$COMPLETE" = "true" ]; then
 echo "✅ spec $SPEC 구현 완료."
 [ -f "$SPEC_DIR/review.md" ] && echo "  ✅ evaluator verdict: $(head -1 "$SPEC_DIR/review.md")"
 [ -f "$SPEC_DIR/review-rules.md" ] && echo "  ✅ 룰 대조 verdict: $(head -1 "$SPEC_DIR/review-rules.md")"
 bash .ax/scripts/bash/reset-task.sh ${WORK_ID:+--task "$WORK_ID"} >/dev/null 2>&1 || true
 echo "  ✅ current-task.json reset → phase=idle"
 bash .ax/scripts/bash/status-note.sh --set now "" --json >/dev/null 2>&1 || true    # 끝난 항목은 지워요 — SSOT 는 git log · ADR
 bash .ax/scripts/bash/status-note.sh --add next "spec $SPEC 완료 — 다음 작업은 triage 부터" --json >/dev/null 2>&1 || true
 echo "  → 다음 작업 메시지에 triage가 다시 발동돼요."
fi
```

**왜 reset 하나**: phase가 `done`/`implementing` 으로 남으면 `triage-nudge` hook이 silent 처리 → 다음 새 작업에서도 nudge가 안 옴. spec 완료는 *명시적 작업 사이클 종료*이므로 즉시 idle로 닫는 게 맞아요.

## 9. 출력 패턴 — silent + Phase 게이트

### autopilot / phase_gate 의 phase 내부 (대부분의 task)
```
◆  spec-implement (spec 005, T013 진행)

 📍 task T013 — HandlerRegistry 구현
 ◆  file commerce-batch/.../ScheduledNotificationHandlerRegistry.kt
 ◆  rules SP-APP-002

 (코드 작성 → 테스트 → 마킹)

 ✅ T013 완료 — 마킹 [x]
 → 다음 task: T014 — DispatchJobConfig
```

### Phase 경계 (phase_gate)
§4 의 풍부한 컨텍스트 박스 + `▸ 진행 / 변경 사항 있으면 말씀`.

### per_task 또는 strict 매칭 (§3.2)
§3.2 의 `[y/n]` 박스.

### 레인 모드 (§3.5)
`references/lane-mode.md` 끝의 출력 패턴.

### 완료 시 (§8)
```
◆  spec 014 — task 12/12 · AC 3/3 · 원장 정합

 ▸ evaluator 필수 (L × L2) → goax:evaluator 기동 (새 컨텍스트 · spec + ADR 2 + diff)
 ✅ review.md — verdict: 진행 (발견 0건 · 검토 범위 9 파일)
 ✅ spec 014 구현 완료 · current-task.json → idle
 👉 phase 경계라 지금 `/compact` 하기 좋아요 — 인계 노트와 PreCompact 스냅샷이 작업 위치를 남겨 둬요
```

## 절대 금지

- **모드 불문 모든 task 에 [y/n] 묻기** — `EFFECTIVE_MODE` 결정 결과를 무시한 의례적 확인
- **`friction=autopilot` 인데 Phase 경계에서 묻기** — 사용자가 미리 준 답을 다시 묻는 거예요. 파일에 적힌 값이 답이에요
- **Phase 경계 게이트를 형식적 [y/n] 으로 축소** — 정보 밀도(이전 결과 + 다음 파일 + 룰 delta) 누락
- **L3 + SP-SEC/DATA 매칭 task 자동 진행** — C5 우회는 거짓 약속 (invariant 위반)
- **violations 가 남은 채로 진행** — §1.5 는 통과 의례가 아니에요. `/lane` 을 건너뛴 경우를 위해 있어요
- **원장 없이 레인 띄우기** — `--dispatch` 없이 띄운 레인은 `--report` 할 곳이 없고, 완료 판정에서 사라져요
- **레인 보고를 받고 검증 명령 없이 마킹** — "테스트 통과했어요" 는 주장이고, 코디네이터가 돌린 명령의 exit 0 이 근거예요
- **코디네이터가 review.md 를 쓰기** — evaluator 의 출력을 받아 적는 순간 검사받는 쪽이 검사 기록을 쓰는 거예요
- **evaluator 에 이 대화를 넘기기** — 새 컨텍스트가 성립 조건이에요 (`agents/evaluator.md` §성립 조건)
- **코디네이터가 review-rules.md 를 쓰기 · 룰 대조를 evaluator 에 얹기** — G7 은 rules-auditor 가 새 컨텍스트로 써요. evaluator 는 이름·패키지 관례를 보지 않아요
- **files: 목록을 지키려고 새 타입을 목록 안 파일에 끼워 넣기** — 관례와 충돌하면 멈추고 tasks.md 를 고쳐요 (§3.3)
- **`review_required = true` 인데 evaluator 생략** — G6 이 막지만, 막히기 전에 안 하는 게 맞아요
- 실패 / 범위이탈 / elevated 시 자동 우회
- 완료 task 를 다시 - [ ] 로 되돌리기
- spec.md / tasks.md 없이 implement
- 모든 task 를 한 번에 *batch 실행* — 한 task 씩 진행하되, 정상 흐름은 silent (모드에 따라 결정)

## state.json 갱신

```bash
bash .ax/scripts/bash/update-state.sh --skill spec-implement   # canonical(derived·hud 캐시) + last_skill·skill_calls 를 같은 락 안에서
```

## 관련 룰

- `references/lane-mode.md` — 레인 모드 코디네이터 루프 (`LANE_N > 0` 일 때만)
- `.ax/current-task.json` `handoff` — 인계 노트 (`status-note.sh`). halt·완료·레인 보고 시점에 갱신해요

- `.ax/docs/reference/confirmation-policy.md` — friction 결정 규칙 SSOT (C1~C5)
- `.ax/docs/reference/triage-matrix.md` — size×risk 별 friction 모드 매핑
- `.ax/config.yml` `confirmation:` 섹션 — 사용자 설정
- `CONCEPTS.md` §5.7 — Confirmation Friction Policy design rationale
