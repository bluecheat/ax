---
name: spec-validate
description: "spec 을 tasks 분해·구현으로 넘기기 전에 명료한지 확인하거나 합의 리뷰를 받을 때, 또는 spec 의 tasks·AC 진행률을 볼 때 써요. size L/XL spec 은 넘기기 전에 꼭 거쳐요. 트리거: 'spec 확인', 'spec 리뷰', '스펙 게이트', '합의 리뷰', 'goax spec check', '--consensus', 'spec 진행률', '/spec-validate'. 안 쓰는 경우: spec 을 새로 만들 때(spec), 구현이 끝난 코드의 완료 확인(spec-implement), 하네스 설치 상태 점검(doctor)."
---

# goax spec-validate — 명료성 게이팅 + 진행률 visibility

## 시작 전 필수
`.ax/spirit/values.md`, `tone.md` 따라요.

## SSOT 원칙
spec.md 가 single source of truth.

**게이팅 (fail 시 진행 차단)**
- NEEDS CLARIFICATION 마커
- 사용자 확인 전 제안 `**제안(사용자 확인 필요)**` — 사용자가 요청하지 않은 포함 항목
- placeholder `<...>` 본문
- 빈 필수 섹션

**Visibility (게이팅 X — 사용자 인지용)**
- §1.3 포함 항목 중 `출처:` 가 없는 줄 (`unsourced_scope_lines`)
- tasks.md 의 `- [ ]` / `- [x]` 비율
- spec.md §3 (성공 기준) AC 의 `- [ ]` / `- [x]` 비율

→ spec-implement 우회로 코드 commit 했는데 체크박스 동기화 안 한 케이스를 즉시 노출. "게이트가 거짓말 안 하기" 원칙.

## 발동
- "goax spec check"
- "spec 검사"
- "이 스펙으로 다음 단계 가도 돼?"

## 1. spec 디렉토리 식별

- 사용자가 번호/slug 명시: `goax spec check 005`
- 미명시: 가장 최근 수정된 `.ax/docs/spec/<id>-*/` 자동 선택, 사용자에게 "이 spec 맞아요?" 한 번 확인

## 2. 검사 — `check-spec-clarity.sh` 위임

```bash
RESULT=$(bash .ax/scripts/bash/check-spec-clarity.sh --json --spec "$SPEC")
STATUS=$(printf '%s\n' "$RESULT" | jq -r '.status')
NEEDS=$(printf '%s\n' "$RESULT" | jq -r '.result.needs_clarification')
PROPOSALS=$(printf '%s\n' "$RESULT" | jq -r '.result.unconfirmed_proposals')
UNSOURCED=$(printf '%s\n' "$RESULT" | jq -r '.result.unsourced_scope_lines | join("\n")')
PLACE=$(printf '%s\n' "$RESULT" | jq -r '.result.placeholders')
EMPTY=$(printf '%s\n' "$RESULT" | jq -r '.result.empty_sections | join(", ")')
TASKS_DONE=$(printf '%s\n' "$RESULT" | jq -r '.result.tasks_progress.completed')
TASKS_TOTAL=$(printf '%s\n' "$RESULT" | jq -r '.result.tasks_progress.total')
TASKS_OPEN=$(printf '%s\n' "$RESULT"  | jq -r '.result.tasks_progress.open')
AC_DONE=$(printf '%s\n' "$RESULT"     | jq -r '.result.ac_progress.completed')
AC_TOTAL=$(printf '%s\n' "$RESULT"    | jq -r '.result.ac_progress.total')
WARNINGS=$(printf '%s\n' "$RESULT"    | jq -r '.warnings // [] | join("; ")')
```

스크립트 검사 (게이팅 — fail 시 진행 차단):
- NEEDS CLARIFICATION 마커 잔존
- 사용자 확인 전 제안 잔존 — 항목마다 사용자에게 받아들일지 물어요. 받아들이면 `출처: 사용자 확인 "<답한 말>"` 로 바꾸고, 거절하면 지워요.
  이 세션이 대신 받아들이지 않아요. 이유: 제안 표시는 요청 밖 항목이 사용자 눈을 거치는 유일한 자리예요
- placeholder `<...>` 본문 잔존 (표 셀·URL 화이트리스트)
- 필수 섹션 (§1.1 한 줄 정의 / §3 성공 기준 / §4 사용자 시나리오) 본문 1 라인 이상

스크립트 visibility (status 영향 X — 누락 인지 신호):
- `unsourced_scope_lines`: §1.3 포함 항목 중 출처 없는 줄. 이 세션이 쓴 spec 이면 사용자 요청 원문을 찾아 인용하거나, 요청에 없으면 제안 표시로 바꿔요
- `tasks_progress`: tasks.md 의 `- [ ]` / `- [x]` 카운트
- `ac_progress`: spec.md §3 AC 의 `- [ ]` / `- [x]` 카운트

## 2.5 합의 리뷰 — 명료성이 통과한 뒤에만

계획의 품질은 diff 시점이 아니라 **계획 시점**에 리뷰해야 올라가요. OMC ralplan 의 구조를
가져왔어요 — 고정 스냅샷 하나를 Architect·Critic 이 독립으로 보고, 종합은 Planner(이 세션)만.
goax 가 얹은 건 둘이에요: 리뷰어는 §2 를 **통과한** spec 만 봐요(placeholder 지적에 리뷰어
컨텍스트를 쓰지 않아요), 그리고 verdict 가 대화가 아니라 **파일**에 남아 게이트가 읽어요.

### 발동 — Size 축만

```bash
REVIEW=$(bash .ax/scripts/bash/spec-review.sh --spec "$SPEC" --status --json)
REQ=$(printf '%s\n' "$REVIEW" | jq -r '.result.required')      # required (L·XL) | optional (M) | none (S)
```

| `REQ` | 할 것 |
|---|---|
| `none` | 건너뛰어요. S 는 리뷰 대상이 아니에요 |
| `optional` | 사용자가 이 대화에서 `--consensus`·"합의 리뷰" 라고 했거나, `current-task.json` 의 `intent_notes.consensus_review = "true"` (triage 의 M×L2 모호 영역 메뉴에서 켠 경우) 면 돌려요. 아니면 §3 으로 |
| `required` | 돌려요. `pass` 가 true 가 될 때까지 (상한: spec 단계 3 · tasks 단계 2) |

risk 는 안 봐요 — risk 는 구현 리뷰(evaluator, `tasks-gate.sh` G6)가 이미 반영해요.

### 한 라운드

```bash
SNAP=$(bash .ax/scripts/bash/spec-review.sh --spec "$SPEC" --snapshot --json)     # spec-tasks 에서 왔으면 --stage tasks
SHA=$(printf '%s\n' "$SNAP" | jq -r '.result.sha')
A_FILE=$(printf '%s\n' "$SNAP" | jq -r '.result.architect_file')
E_FILE=$(printf '%s\n' "$SNAP" | jq -r '.result.evaluator_file')
printf '%s\n' "$SNAP" | jq -r '.result.note // empty, .errors[]?'           # 라운드 재사용·교체 안내 · 상한 차단 사유
# 재리뷰일 때만 delta 를 브리프에 붙여요 — base 가 reviewed 이고 바뀐 줄이 있을 때예요.
# 1 라운드(base=snapshot)나 0줄이면 빈 diff 를 주게 돼서, 리뷰어가 "볼 게 없다" 로 읽어요.
DELTA=$(bash .ax/scripts/bash/spec-review.sh --spec "$SPEC" --delta --json \
        | jq -r 'if .result.base=="reviewed" and .result.changed_lines>0 then .result.delta_file else empty end')
```

`--snapshot` 은 부를 때마다 라운드를 올리지 않아요 — 같은 sha 면 그대로고, 직전 스냅샷을 아무도
안 봤으면(리뷰어 띄우기 전에 고친 오타) 그 자리를 바꿔 끼워요. 라운드는 리뷰어가 **실제로 본
횟수**예요.

새 라운드가 상한을 넘으면 `--snapshot` 은 아무것도 쓰지 않고 exit 1(`status: error`)로 끝나요.
그러면 이 세션은 리뷰어를 띄우지 않고 아래 4번의 "상한에 닿으면" 으로 가요.

1. **architect 와 evaluator 를 한 메시지에 같이 띄워요** (`goax:architect` · `goax:evaluator` spec 모드,
   vendor 설치면 접두사 없이). 둘은 서로의 파일을 못 보니 동시에 띄워도 독립이에요 — 순차로 띄우면
   벽시계만 두 배예요. 브리프에 넣는 건 각자 이것뿐이에요:
   - 공통: `$SPEC_DIR/spec.md` 경로 · `$SHA` · §7.5 진입 ADR 경로들 · tasks.md 가 있으면 그 경로 ·
     "첫 줄 `verdict:` 둘째 줄 `sha: $SHA` 셋째 줄 `model: <모델>`" · **재리뷰면 `$DELTA` 경로와 "바뀐 곳만 보세요"**
   - architect 에는 **출력 파일 `$A_FILE`** 만, evaluator 에는 **출력 파일 `$E_FILE`** 만. 상대 파일은
     넣지 않아요. 이 대화도 넣지 않아요.
   - **모델** — 띄우기 전에 `bash .ax/scripts/bash/agent-model.sh architect evaluator --json` 을 돌려 `result.models.<이름>` 이 null 이 아니면 그 값을 Agent 호출의 `model` 로 넘겨요. null 이면 넘기지 않아요 (에이전트 정의의 기본값 — 팀은 `.ax/config.yml` 의 `agent_models` 로 바꿔요).
     브리프에도 같은 값을 `모델: <값>` 으로 적어요. null 이면 `모델: 에이전트 기본값` 이라고 적고, 리뷰어가 시스템 프롬프트의 자기 모델 이름을 써요.
     이유: 리뷰 파일의 `model:` 줄로 어떤 모델이 이 리뷰를 썼는지 남겨요.
   - **검증 예산**: spec 단계 리뷰어는 grep·read 로만 봐요. 빌드·테스트를 돌리지 않아요 — 그건 구현
     리뷰(`tasks-gate.sh` G6)가 맡고, 여기서 돌리면 리뷰 한 번이 구현 한 번만큼 비싸져요.
2. 검토 범위가 달라요 — 같은 걸 두 번 지적받지 않게 각 agent 의 "하지 않는 것" 절로 나눠 뒀어요:
   - **architect** — 반대안·트레이드오프·되돌리기 비용·ADR 후보. AC 문구·테스트 목록·grep 전수는 안 봐요
   - **evaluator** — AC 검증 가능성·코드 현실 대조·누락 엣지·배포 전제·tasks 분해·빼도 되는 것. 대안 구조는 안 봐요
   - 둘 다 `## 비차단` 절을 따로 둬요 — 거기 적힌 건 verdict 에 안 세요. 이 세션은 비차단은 반영할지
     골라도 되고, 차단만 반드시 반영해요
   - evaluator 의 `## 빼도 되는 것` 도 verdict 에 안 세요. 이 세션은 그 목록을 사용자에게 그대로 보여주고, 뺄지는 사용자가 정해요.
     이유: 요청 밖 항목을 지우는 것도 범위 결정이라 이 세션이 혼자 정하지 않아요
3. 집계해요:

```bash
REVIEW=$(bash .ax/scripts/bash/spec-review.sh --spec "$SPEC" --status --json)
PASS=$(printf '%s\n' "$REVIEW" | jq -r '.result.pass')
printf '%s\n' "$REVIEW" | jq -r '"architect \(.result.architect.verdict // "없음") · evaluator \(.result.evaluator.verdict // "없음") — \(.result.reason)"'
```

4. `pass=false` 면 두 파일을 **이 세션이** 읽고 종합해 spec.md 를 고쳐요. 고치면 sha 가 바뀌니
   `--snapshot` 부터 다시예요 — 재리뷰 브리프엔 `--delta` 를 붙여 바뀐 곳만 보게 해요 (한쪽만 sha 가
   어긋나면 그쪽만 다시 띄워요). `재논의 필요` 가 하나라도 있으면 spec 자체가 틀렸다는 뜻이라
   사용자 결정으로 halt.

   **상한에 닿으면** — `--snapshot` 이 exit 1 이거나 마지막 라운드에서 `pass=false` 일 때예요. 이 세션은 지적을 더 반영하지
   않고 멈춘 뒤 `AskUserQuestion` 으로 사용자에게 물어요. 이유: 상한까지 합의가 안 되면 리뷰 횟수가 아니라 spec 정의가 문제예요.
   질문에는 이것들을 같이 보여줘요.
   - 남은 차단 목록
   - 차단마다 성격 (기계적 수정인지, 설계 변경인지)
   - 지금까지의 라운드 수

   선택지는 셋이에요.

   | 선택 | 명령 | 언제 |
   |---|---|---|
   | 이대로 진행 | 고친 뒤 `--override --reason "<사용자 결정>"` | 남은 차단이 오타, 링크, 이름 맞춤 같은 기계적 수정뿐일 때 |
   | 한 번 더 리뷰 | `--extend-round --reason "<사용자 결정>"` 뒤 `--snapshot` | 설계가 바뀌어 다시 봐야 할 때. 라운드가 **하나만** 열려요 |
   | spec 다시 정의 | 없음 (halt) | 라운드마다 새 지적이 나올 때. spec 의 범위나 결정을 다시 정해요 |

```bash
bash .ax/scripts/bash/spec-review.sh --spec "$SPEC" --override --reason "<사용자 결정 한 줄 — 무엇을 왜 받아들였나>" --json
bash .ax/scripts/bash/spec-review.sh --spec "$SPEC" --extend-round --reason "<사용자 결정 한 줄 — 왜 한 번 더 보나>" --json
```

   두 명령은 sha, 실행한 사람(git user.name), 시각, 사유를 파일에 남겨요. `review-override.md` 와 `review-extend.md` 는 커밋해요.
   - `--override` — `--status` 는 기록된 sha 가 지금 sha 와 같을 때만 pass 로 봐요. 본문을 또 고치면 승인이 풀려요.
   - `--extend-round` — 직전 스냅샷 다음 라운드 하나만 열어요.
   - 둘 다 상한 전에는 거부돼요.

   `--reason` 에는 사용자가 한 말을 적어요. 이 세션은 사용자에게 묻지 않고 두 명령을 실행하지 않아요. 바뀐 줄이 적어도
   마찬가지예요. 이유: 상한을 넘을지는 사용자가 정하는 일이에요.
5. `pass=true` 면 합본을 남기고 §3 으로:

```bash
bash .ax/scripts/bash/spec-review.sh --spec "$SPEC" --merge --json >/dev/null
```

   합의가 통과하면 보고 끝에 한 줄: `👉 phase 경계라 지금 `/compact` 하기 좋아요 — 인계 노트와 PreCompact 스냅샷이 작업 위치를 남겨 둬요`. 리뷰 두 벌이 컨텍스트에 쌓인 뒤라서요 — 한 번만, 강요하지 않아요.

### 통과 뒤의 오타·문구 — `--fixup`

통과한 뒤 spec.md 의 오타·문구·링크를 고치면 sha 가 어긋나 `pass=false` 로 돌아가요. 그걸로 리뷰어를
다시 띄우지 마세요:

```bash
bash .ax/scripts/bash/spec-review.sh --spec "$SPEC" --fixup --json | jq -r '.result.changed_lines, .next_step'
```

`--fixup` 은 둘 다 `진행` 인 스냅샷이 있을 때만 받아요. 결과의 `changed_lines`·`diff` 를 한 번 보고
**설계가 바뀐 거면 쓰지 않아요** — 그건 `--snapshot` 으로 새 라운드예요. 오타인지 설계인지는 이 세션의
판단이고, 판단이 서지 않으면 새 라운드 쪽이에요.

### tasks.md 가 생겼을 때 — `--stage tasks`

sha 는 spec.md + tasks.md 합산이라 `/spec-tasks` 뒤엔 반드시 어긋나요. 그건 spec 을 다시 보는 게 아니라
**분해를 보는** 라운드예요 — `--snapshot --stage tasks` 로 찍으면 라운드가 1 부터 다시 시작하고 상한은
2 예요.

tasks 단계에서 spec 단계로 되돌리는 `--snapshot --stage spec` 은 막혀 있어요. 이유: 라운드가 1 로 돌아가 상한이 무력해져요.
구현 중에 설계가 바뀌었으면, 이 세션은 위 질문으로 사용자의 결정을 받고 `--extend-round --stage spec --reason "<결정>"` 을
먼저 실행해요.

tasks 단계 리뷰도 둘 다 띄우되 브리프가 짧아요: 공통으로 "spec.md 는 통과한 그대로예요 — `--delta` 는 tasks.md 뿐이니
분해만 보세요". evaluator 는 컨텍스트 기준 분해인가 · `files:` 가 실제인가 · `[P]` 근거를, architect 는
task 순서가 의존 방향(빌드 그래프)과 맞는가 · 되돌리기 비싼 task 가 앞에 있는가만 봐요.

evaluator 를 띄우기 전에, 이 세션은 두 스크립트를 돌려 결과를 evaluator 브리프에 넣어요:

```bash
SCOPE=$(bash .ax/scripts/bash/rules-audit-scope.sh --spec "$SPEC" --from-tasks --json)
printf '%s\n' "$SCOPE" | jq -r '.result.rule_files[]?'          # 브리프: "룰·선례 대조 — 이 룰 파일을 읽어요"
LINT=$(bash .ax/scripts/bash/tasks-plan.sh --spec "$SPEC" --lint --json)
printf '%s\n' "$LINT" | jq -r '.result.lint[]? | "\(.task) — \(.reason)"'   # 브리프: "거부 경로가 없는 task"
```

이유: 계획 단계에서 task 가 만들 파일에 걸리는 룰을 아무도 대조하지 않으면, 구현이 끝난 뒤 G7 에서야 위반이 나와요.
`SCOPE` 가 skipped(미완료 task 에 `files:` 없음)면 브리프에 "files: 가 없어 룰 대조 생략" 이라고 적어요.

### 왜 이 규칙인가

- **리뷰어별 파일** — 한 파일에 둘이 쓰면 첫 줄 verdict 하나로 "둘 다 진행" 을 못 담고, 뒤에 쓰는
  쪽이 앞 절을 읽게 돼요
- **병렬·독립** — 독립은 "상대 파일을 못 본다" 로 성립해요. 순차는 독립에 아무것도 더해 주지 않고 시간만
  더해요
- **검토 범위 분리** — 같은 spec 을 같은 범위로 두 번 보면 같은 지적이 두 번 와요. 범위가 달라야 합의가 뜻이 있어요
- **sha 고정** — 리뷰 뒤에 spec 이 바뀌면 그 리뷰는 다른 문서에 대한 리뷰예요. 단 오타는 `--fixup` 으로
- **상한** — 상한은 비용과 과잉설계를 막는 선이에요. 품질이 수렴하는 지점은 아니에요. 리뷰어는 돌릴 때마다 지적을
  찾아요. 그래서 스크립트가 막고, 넘을지는 사용자가 정해요

## 3. 출력

### 통과 + tasks/AC 모두 0 (clean state)

```
✅ spec-validate 005-payment-refund-policy-change 통과

 📍 발견  NEEDS=0  placeholder=0  빈 섹션=0
 ◆  합의   L — architect 진행 · evaluator 진행 (round 1, sha 3f1a…)   ← required/optional 일 때만
 ◆  진행률  tasks 0/0  AC 0/0 (미시작)
 🎯 결과  tasks 진행 가능

 다음 단계
 tasks.md 분해 → 구현 (/spec-tasks → /spec-implement)
 L3 도메인이라 ADR 동반 권장 — "ADR 0006 작성 도와줘"
```

### 통과 + 진행률 미동기화 (visibility warning)

게이팅은 통과하지만 tasks/AC 미체크가 남아있는 상태. spec-implement 우회로 직접 commit 한 경우 또는 phase 가 끝나지 않은 정상 진행 중 상태.

```
✅ spec-validate 008-review-summary-safe-sync 통과 (with warnings)

 📍 발견  NEEDS=0  placeholder=0  빈 섹션=0
 ◆  진행률  tasks 6/11 (미체크 5건)  AC 5/10 (미체크 5건)
 🎯 결과  명료성 통과 — 진행률 미동기화 항목 검토

 ❗ 점검
  spec-implement 우회로 코드 commit 했다면 체크박스 동기화 누락이에요.
  최근 commit 의 변경 파일이 spec dir 외부인지 git log 로 확인 권장.

 다음 단계
 [a] tasks.md / spec.md §3 의 - [ ] 를 - [x] 로 갱신 (chore commit)
 [b] 정상 진행 중이면 다음 phase 진입 — spec-implement 호출
```

### 실패 (1건 이상)

```
❌ spec-validate 005-payment-refund-policy-change 보류

 📍 발견
  NEEDS CLARIFICATION    3 건 — spec.md
  placeholder `<...>`    2 건 — spec.md (§1.1, §7.5)
  빈 섹션                §3 성공 기준

 🎯 게이팅 모두 해결 후 재검사 필요

 ─ 다음 단계 ──────────────────────────────────────

 [a] ✅ 한 항목씩 같이 해결      [권장]
  제가 각 항목을 보여드리고 사용자 결정·도메인 전문가 확인 받아요.
  결정 후 spec/contracts 본문 자동 갱신 (NEEDS CLARIFICATION 제거).

 [b] 사용자가 직접 편집 후 다시 [check]
  파일 위치만 알려드릴게요. 직접 수정 후 "goax spec check 005" 재실행.

 [c] ❗ 보류 — 일단 다른 작업으로
  경고: L3 도메인이라 게이팅 통과 없인 plan/tasks 진행 시 후폭풍 큼.

 ▸ 답해주세요 [a] / [b] / [c]
```

### 리뷰 지적을 사용자에게 올릴 때

이 세션은 리뷰어 파일의 지적을 두 묶음으로 나눠 보여줘요.

- **직접 확인함** — 이 세션이 grep, read, 명령으로 다시 확인한 지적. 확인한 명령이나 `파일:줄` 을 같이 적어요.
- **리뷰어 주장** — 아직 확인하지 않은 지적. 리뷰어 이름을 붙여요.

설정값이나 정책을 권고할 때는 그 값이 어느 호출처(온라인 요청, 배치, 관리자 화면 …)에 적용되는지 같이 적어요.
이유: 리뷰어 주장을 확인 없이 사실처럼 옮기면 사용자는 어느 것을 믿을지 가릴 수 없어요. 호출처가 빠진 권고는 배치에 맞는 값이 온라인에 들어가요.

## 4. Triage 자동 게이팅 (참고)

`.ax/config.yml`의 `domain_risk`가 L2/L3인 도메인 작업이면, 이 게이트 통과 없이는 `triage` 결과가 "spec 미통과 — 진행 금지"로 변해요. spec-validate 가 통과해야 다음 skill (`/spec-tasks`, `/spec-implement`) 흐름이 풀려요.

## 절대 금지

- NEEDS CLARIFICATION을 임의로 "해결"로 처리 X — 사용자만 결정.
- 통과를 가짜로 만들지 않아요. 실패는 명확히 ❌.

## state.json 갱신

이 skill이 끝날 때 `.ax/state.json` 갱신 항목:
- current_task.spec_passed

갱신 방법: `update-state.sh --skill` (락 안에서 in-place). 실패해도 skill 본 작업은 영향 X (HUD는 부수효과).
```bash
bash .ax/scripts/bash/update-state.sh --skill spec-validate   # canonical(derived·hud 캐시) + last_skill·skill_calls 를 같은 락 안에서
```

## current-task.json 갱신 

명료성 통과 **그리고** 합의 리뷰 통과(필수일 때) 시 phase 진행, 미해소 시 blocked_by 기록 → 다음 skill (`spec-tasks` / `spec-implement`) 이 phase 보고 차단:

```bash
WORK_ID="${WORK_ID:-}"   # ← 이 대화에서 triage 가 연 작업 id 를 넣어요 (모르면 비워요 — 병렬 작업이 있으면 update-task 가 되물어요)
# 통과 — 명료성 + (required 면) spec-review pass
bash .ax/scripts/bash/update-task.sh --phase spec_checked ${WORK_ID:+--task "$WORK_ID"} --blocked-by '[]' --json
bash .ax/scripts/bash/update-state.sh >/dev/null 2>&1 || true     # HUD: spec ✓ › tasks ●

# 미해소 — blocked_by 에 위치/카테고리 기록 (합의 리뷰 미통과도 여기)
BLOCKED='["spec.md:42 NEEDS","spec.md:18 placeholder","review-spec: evaluator 보강 필요"]'
bash .ax/scripts/bash/update-task.sh --phase spec_blocked ${WORK_ID:+--task "$WORK_ID"} --blocked-by "$BLOCKED" --json
```
