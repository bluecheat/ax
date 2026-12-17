---
name: spec
description: "triage 가 M 이상으로 분류했거나 사용자가 spec 을 새로 쓰자고 할 때 써요 — 새 spec 디렉토리를 만들어요. 트리거: 'spec 만들어줘', '스펙 작성 시작', 'goax spec new <slug>', '/spec', tier 지정('--tier standard|full', '간단', '풀패키지'). 안 쓰는 경우: 이미 있는 spec 을 체크리스트로 쪼개기(spec-tasks), spec 명료성 확인·리뷰(spec-validate), 설계 결정 하나 남기기(adr), 아직 분류 전인 새 작업 요청(triage)."
---

# goax spec — 새 SDD 디렉토리 (tier-aware, script-backed)

> 별칭: `spec-new` (예: "goax spec new <slug>") — 같은 skill.

## 시작 전 필수
`.ax/spirit/values.md`, `tone.md` 따라요.

## 발동
- "spec 만들어줘 — payment-refund"
- "goax spec new payment-refund"
- "결제 환불 spec(스펙) 작성하자"

## 핵심 원칙 — tier-aware + script-backed

> 처음부터 spec / tasks / research / data-model / contracts / quickstart / checklists 다 만들지 않아요.
> triage의 size×risk 결과로 **딱 필요한 만큼**만 만들고, 결정론적 부분(ID·디렉토리·cp)은 `.ax/scripts/bash/`에 위임.

### Tier 매트릭스 (2 단계)

| Tier | 산출물 | 적용 size×risk |
|---|---|---|
| **standard** | `spec.md` + `tasks.md` (2) | S/M/L × L0~L2 및 M×L3 |
| **full** | + `research.md` + `data-model.md` + `quickstart.md` + `contracts/` + ADR | L × L3 / XL × * |

> `plan.md` 폐기 — 설계 결정·아키텍처·트레이드오프는 ADR (`.ax/docs/adr/<id>-*.md`) 로 기록.
> spec.md §7.5 Technical Context (스택·영향 모듈·적용 룰·진입 ADR) 가 *기술 컨텍스트* 자리예요.
> `basic` tier 폐기 — standard 가 최소 단위.

**Lazy 생성** — tier 와 무관, 필요 시 명시 추가:
```bash
add-spec-files.sh --spec <id-slug> --add checklists      # checklists/requirements.md
add-spec-files.sh --spec <id-slug> --add contracts       # contracts/{api.yaml, events.md}
```

자연어 매핑:
- "스펙만", "간단", "tasks까지" → `--tier standard`
- "풀패키지", "전부", "다 만들어" → `--tier full`
- 명시 없음 → `tier-from-state.sh`가 current-task.json 보고 자동 결정

## 1. 분석 — 스크립트로 위임

### 1.1 slug 결정
사용자가 명시 → 그대로. 안 하면 작업 설명에서 LLM이 의역해 영문 kebab-case 도출, 검증은 `slug-from-text.sh`로:

```bash
SLUG_RESULT=$(bash .ax/scripts/bash/slug-from-text.sh --json "payment refund policy change")
SLUG=$(printf '%s\n' "$SLUG_RESULT" | jq -r '.result.slug')
```

### 1.2 중복·관련 자료 확인 — `triage-search.sh` 위임

```bash
# 정확 슬러그는 바로 판정
ls -d .ax/docs/spec/*-${SLUG} 2>/dev/null

# 같은 도메인 자료 — 동의어 확장 + 본문 랭킹 + 스니펫을 한 번에.
# 도메인어 2~4개. **한글 그대로 넣으세요** (본문이 한국어면 한글이 제일 잘 맞아요).
KEYWORDS="환불 정산 refund"
SEARCH=$(bash .ax/scripts/bash/triage-search.sh --keywords "$KEYWORDS" --json)
printf '%s\n' "$SEARCH" | jq -r '.result.specs[] | "spec \(.score)\t\(.path)"'
printf '%s\n' "$SEARCH" | jq -r '.result.adrs[]  | "adr  \(.score)\t\(.path)"'
```

직접 `grep` 하지 마세요 — 슬러그엔 없고 본문에만 있는 spec 을 놓쳐요.
`snippets` 로 연관성을 먼저 판단하고, 정말 관련 있는 것만 본문을 Read 하세요.

발견 시 사용자에게 알림: "기존 spec 2026-09-02-7c1e-payment-coupon-stack 과 관련 있어 보여요. 새 spec 으로 갈까요, 거기에 추가 (`/spec-tasks payment-coupon-stack` 또는 ADR 신규) 할까요?" — `--spec` 은 ID 앞부분·난수·slug 어느 쪽으로도 찾아요.

### 1.3 ID — 미리 계산하지 않아요

spec ID 는 날짜+난수(`YYYY-MM-DD-<4hex>`)라 §3 의 `init-spec-dir.sh` 가 예약하면서 뽑아요. 순번이 아니라서
다른 브랜치·PR 스택의 spec 과 겹치지 않아요. 옛 순번(`NNN-slug/`) spec 은 그대로 읽어요.

### 1.4 Tier 결정 — `tier-from-state.sh`

```bash
TIER_RESULT=$(bash .ax/scripts/bash/tier-from-state.sh --json)
TIER=$(printf '%s\n' "$TIER_RESULT" | jq -r '.result.tier')
REASON=$(printf '%s\n' "$TIER_RESULT" | jq -r '.result.reason')
```

사용자가 `--tier` 명시했으면 override:
```bash
TIER_RESULT=$(bash .ax/scripts/bash/tier-from-state.sh --json --size L --risk L3)
```

## 2. 출력 (옵션 제시)

```
◆  spec (생성 대상)

 📍 발견
  slug   payment-refund-policy-change
  ID     생성 시 발급 (YYYY-MM-DD-<4hex>)
  도메인 매칭 payment → L3 (config.yml)
  tier 권장 full (이유: L × L3 — full SDD + ADR)

 🎯 목표 .ax/docs/spec/<id>-payment-refund-policy-change/

 ─ 옵션 ──────────────────────────────────────────

 [a] ✅ tier=full (권장 — L×L3)     [권장]
  산출물 5 파일 + ADR — spec/tasks/research/data-model/quickstart + docs/adr/<id>-*.md

 [b] tier=standard (2 파일 — spec/tasks)
  설계 결정은 별도 ADR 로 기록. 나중에 research/data-model 등은 add-spec-files.sh 로 점진 추가.

 [c] 다른 slug 로 / 취소

 ▸ 답해주세요 [a] / [b] / [c]
```

## 3. 적용 — `init-spec-dir.sh` 호출

```bash
RESULT=$(bash .ax/scripts/bash/init-spec-dir.sh \
   --json --tier "$TIER" --slug "$SLUG")

# 검증
STATUS=$(printf '%s\n' "$RESULT" | jq -r '.status')
if [ "$STATUS" != "ok" ]; then
 printf '%s\n' "$RESULT" | jq -r '.errors | join("\n")'
 exit 1
fi

SPEC_DIR=$(printf '%s\n' "$RESULT" | jq -r '.result.spec_dir')
SPEC_ID=$(printf '%s\n' "$RESULT" | jq -r '.result.spec_id')
FILES=$(printf '%s\n' "$RESULT" | jq -r '.result.files | join(", ")')
NEXT_STEP=$(printf '%s\n' "$RESULT" | jq -r '.next_step')
```

`init-spec-dir.sh`가 알아서:
- 디렉토리 생성
- tier별 selective cp (`_templates/`에서)
- `.tier` 메모 작성

## 3.5. current-task.json 갱신

```bash
WORK_ID="${WORK_ID:-}"   # ← 이 대화에서 triage 가 연 작업 id 를 넣어요 (모르면 비워요 — 병렬 작업이 있으면 update-task 가 되물어요)
bash .ax/scripts/bash/update-task.sh --phase spec ${WORK_ID:+--task "$WORK_ID"} \
 --set "spec_id=$SPEC_ID" --set "spec_dir=$SPEC_DIR" --set "spec_tier=$TIER" --json
```

`current-task.json` 의 `plan_doc` 이 있으면 spec.md §0 메타의 `원 계획` 칸에 그 경로를 적어요 (없으면 `없음`).
외부 계획은 입력이지 SSOT 가 아니에요 — 요구·AC 는 spec.md 로 옮겨 적고, 계획 문서와 다르면 spec 이 우선해요.
계획 문서나 코디네이터 지시서에서 온 항목이 사용자 요청에 없으면 §1.3 에 `**제안(사용자 확인 필요)**` 로 적어요.
이유: 지시서를 받은 쪽에게는 지시서가 곧 요청이라, 여기서 표시하지 않으면 뒤 단계 어디서도 요청 밖 항목을 거르지 못해요.

## 4. ✅ 메시지

```
✅ spec 2026-09-25-a3f1-payment-refund-policy-change 생성 (tier=full, 5 파일 + ADR 권장)
✅ current-task.json 갱신: phase=spec, spec_id=2026-09-25-a3f1

📍 다음 단계
 1. spec.md 작성 — 문제 정의 + NEEDS CLARIFICATION 명시 + §1.3 포함 항목마다 출처 + §7.5 Technical Context
 2. "/spec-validate" — 게이팅 통과 (NEEDS / placeholder / 빈 섹션) + L/XL 은 합의 리뷰 (architect·evaluator 병렬, M 은 "--consensus")
 3. "/spec-tasks" → "/spec-implement"
 4. (L3 도메인이라) "/adr 작성" 권장 — 설계 결정 기록
```

## 5. `--add` 옵션 — 점진 확장

기존 spec 에 tasks/research 추가:
```
"spec 005에 tasks 추가해줘"
```

→ 명시적 명령 `/spec-tasks` 사용 권장 (단계별 가이드 제공).
또는 직접 `add-spec-files.sh`:
```bash
bash .ax/scripts/bash/add-spec-files.sh --json --spec payment-refund --add tasks
```

> `--add plan` 은 폐기됐어요 — 설계 결정은 `/adr` 로.

## 절대 금지

- 사용자 동의 없이 기존 spec 디렉토리 덮어쓰지 않아요.
- spec.md 본문을 자동 채우지 않아요. 사용자가 도메인을 알아요.
- 처음부터 5 파일 다 깔지 않아요 — 항상 tier-aware
- 결정론 부분(ID·sha·cp)을 LLM이 직접 처리 X — 스크립트 위임
- slug 추출이 모호하면 `[c]` 옵션으로 사용자에게 명시 요청.
- `tier=basic` 사용자가 명시해도 거부 — 폐기된 tier. standard 권유.
- `plan.md` 작성 가이드 X — 설계 결정은 ADR 로 위임.

## state.json 갱신

```bash
bash .ax/scripts/bash/update-state.sh --skill spec   # canonical(derived·hud 캐시) + last_skill·skill_calls 를 같은 락 안에서
```
