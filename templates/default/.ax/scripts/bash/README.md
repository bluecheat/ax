# `.ax/scripts/bash/` — goax 결정론적 작업 스크립트 

> 핵심 사상: **결정론적인 일은 스크립트가, 판단·인터랙션은 LLM이.**
> SDD 원칙(scripts 분리 + `--json` 출력으로 결정론·재현성 확보). 모든 스크립트가 --json/--dry-run/--help 표준을 따라요.

## 스크립트 목록

| 스크립트 | 용도 | 호출하는 skill |
|---|---|---|
| `common.sh` | 공통 함수의 입구예요. 출력·세션·훅 프로필·프로젝트 루트 함수를 두고, 나머지는 `lib/` 에서 불러와요 — `secrets` · `shellscan` · `paths` · `rules` · `state` · `lock` · `ids`. 스크립트는 `common.sh` 하나만 source 해요. 함수 목록 (find_project_root, json_output, [goax] log, `goax_inject_fresh` 세션 내 중복 주입 제거, `goax_lock`/`goax_unlock`/`goax_unlock_all` 원장 락, `goax_mktemp` 폴백 임시 파일, `goax_git_hook_path` git 없이도 도는 훅 경로, `goax_resolve_spec` `--spec` 축약 해석, `goax_tasks_parse` tasks.md 실행 그래프(`의존:` 포함 — tasks-plan·mark-task --next 공용), `goax_secret_rules`/`goax_secret_patterns`/`goax_secret_scan_file`/`redact_secrets` 시크릿 패턴 SSOT — 검출과 마스킹이 같은 표에서 나와요 (검출은 kv-detect 전에 TS·Kotlin·Swift 타입 자리를 지워요), `goax_hook_enabled`/`goax_hook_profile` 훅 끄기·프로필, `goax_session_mark`/`goax_session_marked`/`goax_session_count` 세션 마커, `goax_shell_scan` 따옴표·heredoc 을 셸처럼 읽는 명령 판정(bypass·destructive), `goax_module_rules_matching`·`goax_imported_paths` 주입 훅과 게이트가 공유하는 룰 매칭, `goax_doc_id`/`goax_doc_key`/`goax_doc_sort` spec·ADR ID, `goax_runtime_seed`/`goax_runtime_template` 런타임 상태 파일이 없으면(새 워크트리·클론) 설치본 템플릿으로 만들기) | (sourced by all) |
| `detect-model.sh` | 지금 돌고 있는 모델 식별 — override → `$GOAX_MODEL` → transcript 스캔 → unknown | (진단·로깅용) |
| `agent-model.sh` | goax 서브에이전트를 띄울 때 넘길 `model` — `config.yml` 의 `agent_models` 를 읽어 값이 있으면 그 모델, 없으면 null(넘기지 않음 → 에이전트 정의 기본값). 모를 값(`inherit` 포함)·모를 이름·한 줄 `{…}` 형식은 경고 후 무시 | `spec-validate`, `spec-implement`, `screen` |
| `next-spec-num.sh` | 새 spec/ADR ID 발급 — `YYYY-MM-DD-<4hex>` (`--kind spec\|adr`, `--reserve --slug` 로 실물까지 O_EXCL 생성). 순번이 아니라 브랜치끼리 안 겹쳐요. `--check-duplicates` 는 옛 순번(`NNN`/`NNNN`) 중복 진단 | `spec`, `adr`, `doctor` |
| `tier-from-state.sh` | current-task.json + config.yml → tier 결정 + evaluator 필수 여부 + spec_review 필수 여부(Size 축만) (`--reset` 는 `reset-task.sh` 경유) | `spec`, `tasks-gate.sh`, `spec-review.sh`, `update-state.sh` |
| `update-task.sh` | `current-task.json` 의 task 필드를 **락 안에서 in-place** 갱신 — 작업별 원본은 `.ax/tasks/<task_id>.json` (`--task <id>` 면 그 작업만 · 지금 작업이 아니면 current-task.json 은 그대로 · `--activate` 로 지금 작업 전환 · `--start --follow-up <spec>` 로 끝난 spec 의 후속 작업을 spec_* 이어받아 열기) — `--phase <p>` · `--set task_id\|description\|size\|risk\|domain\|spec_id\|spec_dir\|spec_tier\|friction\|plan_doc=<v>` (`plan_doc` = 외부 계획 문서 경로 — spec 의 "원 계획") · `--blocked-by '<json>'` · `--merge-intent '<json>'` · `--start`. enum(size·risk·spec_tier·phase) 검증 실패면 아무것도 안 씀. SKILL.md 의 인라인 jq 를 대체 — 인라인은 무락이라 `handoff` 를 잃어요 | `triage`, `spec`, `spec-validate`, `spec-tasks`, `spec-implement` |
| `init-spec-dir.sh` | tier별 selective spec 디렉토리 생성 | `spec` |
| `add-spec-files.sh` | 기존 spec에 tasks/research 등 점진 추가 | `spec-tasks`, `spec --add` |
| `slug-from-text.sh` | 영문 텍스트 → kebab-case 정규화·검증 | `spec` |
| `check-templates-drift.sh` | `_templates/.origin` ↔ 현재 sha 비교 | `doctor` |
| `check-manifest-install.sh` | MANIFEST 출고분 ↔ 사용자 프로젝트 파일 단위 비교 (missing + drift) | `doctor` |
| `check-rule-enforcement.sh` | 룰의 `enforced_by`/`enforced_kind` invariant(I1~I6) 검증 | `doctor` |
| `check-sensor-liveness.sh` | Sensors 장치 생사 검증 (C1 grep 스캐폴드 · C2 git hook · C3 차단 능력 0 · C4 세션 루트 이탈) | `doctor` |
| `check-spec-clarity.sh` | spec.md 명료성 게이팅(NEEDS CLARIFICATION/placeholder/빈 섹션) + tasks·AC 진행률 visibility + 출처 없는 포함 항목 경고 | `spec-validate` |
| `promote-mistake.sh` | mistake → spirit rule 승격 (후보·적용·archive). `--apply --file <mistake>` 는 그 파일만 마킹 | `audit`, `rule` |
| `rule-lint.sh` | 룰 작성 기준 검사 — rule 모드(룰 블록마다 세션 흔적·비유·`·` 나열·길이·예시 수·ADR 문단·산문 검출 패턴·goax 지시)와 prose 모드(skill·agent 문서). `--changed` 는 git diff 범위만. 판정 없이 줄 번호 지적만, 예외는 `sensors.rule_lint_allow` | `rule`, `doctor`, `post-edit/rule-lint.sh` |
| `rule-draft.sh` | 새 룰에 필요한 사실 — 대상 파일·다음 SP 번호·제목이 겹치는 기존 룰·mistake 의 경로와 패턴 초안·grep/human 판정. 파일을 쓰지 않음 | `rule` |
| `rules-budget.sh` | 룰 분량 — 상시 로드(`goax_always_loaded`)·파일별 줄/바이트/펜스 비율·편집당 Read 바이트 p50/p90/max, 기준 초과는 `over_budget[]` | `rule`(압축), `doctor` |
| `rules-compress.sh` | 압축 가드 — `--snapshot`(`.ax/.rules-snapshot/` 사본) · `--verify`(SP ID·순서, frontmatter, 검출 패턴, 패턴 룰 예시, 프로브 ok, adr 링크가 그대로인지. 위반이면 exit 1) · `--clear` | `rule`(압축) |
| `init-mistake-file.sh` | mistake 파일 skeleton 생성 (template cp + frontmatter 치환) | `mistake`, `audit` |
| `install-git-hooks.sh` | `.ax/hooks/pre-commit/*.sh` chain 을 git pre-commit wrapper 로 설치 (모든 환경 기본 — 사람 터미널 커밋 커버) | `up`, `onboarding` |
| `register-spirit-hook.sh` | `.claude/settings.json` 에 spirit-rules-inject hook idempotent 등록 | `doctor` |
| `reset-task.sh` | 작업 완료 후 `current-task.json` → phase=idle 리셋 (`tier-from-state.sh --reset` 위임). 그 작업의 `.ax/tasks/<id>.json` 은 지워요 · `--task <id>` 가 지금 작업이 아니면 그 파일만. `handoff` 는 남기고, 파일이 없으면 만들지 않고 exit 1 | `spec-implement` |
| `session-brief.sh` | 세션 첫머리 브리핑 — 진행 중 task · 인계 노트(now·next·open 앞 3개) · 설치본 < 플러그인 버전 · 밀린 audit · 같은 category 실수 재발. 말할 게 없으면 빈 출력, 글자 상한 `--max-chars`(기본 1200). `--snapshot --session <sid>` 는 압축 직전 사실(브랜치·HEAD·바뀐 파일·tasks 진행률)을 적고, `--after-compact` 가 한 번 앞에 붙여요 | SessionStart 훅 `session-start/session-brief.sh`, PreCompact 훅 `pre-compact/snapshot.sh` |
| `update-state.sh` | `.ax/` 실측 → `.ax/state.json` (layers/cross_cut/sensors_mode + HUD 캐시 `hud.{plugin_version,review_required,cached_at}`) 갱신. `--skill <name>` 이 `last_skill`·`skill_calls+=1` 을, `--last-mistake <file>` 이 `last_mistake_file` 을 **같은 락·같은 쓰기** 안에서 찍어요 — SKILL.md 가 state.json 을 인라인 jq 로 쓰면 안 돼요 (smoke 가 막아요) | 모든 skill 의 마무리 (`--skill <자기 이름>`) |
| `triage-search.sh` | KEYWORDS 로 6 군데(specs/adrs/mistakes/rules/modules/imported) 검색 + 동의어 확장 + 매칭수 랭킹 + 스니펫 + 도메인 boost | `triage` |
| `build-memory.sh` | `.ax/` 상태 → `.ax/MEMORY.md` 한 줄 포인터 인덱스 재생성 (triage 가 먼저 read) | `triage` |
| `status-note.sh` | 세션 간 인계 노트 — `.ax/current-task.json` 의 `handoff` — `--show/--init/--add/--done/--set <now|next|open|renamed>`. 형식 고정 · 40개 항목 상한 · 끝난 항목은 지움 · jq 필수(없으면 exit 2) | `triage`(읽기), `spec-implement`, `zero`, `onboarding` |
| `spirit-lint.sh` | Spirit 무결성 — 필수 파일 · frontmatter · `## SP-CAT-NNN:` 헤더 형식 · 토큰 중복(spirit ↔ modules) · placeholder. 자동 수정 없음 | `doctor` ("spirit 점검") |
| `rules-index.sh` | 룰 통합 인덱스 — Constitution(🔴/🟡/🔵 시그널 라인) + Spirit + Module 의 `SP-*` 를 한 목록으로. `--level/--source/--category/--find` | `doctor` ("rules 보여줘"), `/goax` |
| `doctor-scan.sh` | doctor 의 인라인 진단 셋 — 마이그레이션 잔재(`.ax/docs/STATUS.md` 잔재 통지 포함) · template 기준 hook 등록(파일 + **이벤트 키**) · 문서↔실제 메커니즘 · **도달 지도**(룰 소스별 배관 생사) · **인계 노트 기한**(`current-task.json` `handoff` `- [ ] YYYY-MM-DD`, I3 규칙) | `doctor` |
| `constitution-apply.sh` | onboarding Q5 의 Constitution 블록 적용 — `--block` prepend(기존 본문 `---` 아래 보존) · `--scan-duplicates` · `--drop-exact`(사용자 [a] 뒤에만) · `--append-index` | `onboarding` |
| `tasks-plan.sh` | tasks.md → ready / blocked / parallel + `[P]` 파일 겹침 violations. 항목별 승격 — wave(배리어) 없음, 자동 실행 없음. `--lint` 는 입력을 거르는 미완료 task(파서 · upsert · 조건부 갱신 · 검증 로직)의 `검증:` 에 거부 경로가 없으면 `lint[]` 로 알려요 | `lane`, `spec-implement`, `spec-tasks`, `spec-validate` |
| `tasks-gate.sh` | spec 완료 게이트 G1~G8 — 미완료 · AC 커버리지 · orphan · 유실 · 레인 원장 · evaluator verdict(`review.md`) · 룰 대조 verdict(`review-rules.md`) · 전체 검증 기록(`verify.json`) | `spec-implement`, `lane`, pre-commit hook |
| `lanes-hotfiles.sh` | tasks.md 에서 핫 파일(여러 미완료 task 가 쓰는 파일) + `files:` 누락 task 추출 | `lane` |
| `spec-review.sh` | spec 합의 리뷰 원장 — `--snapshot`(sha 고정·라운드) / `--status`(리뷰어별 `review-spec.{architect,evaluator}.md` 의 verdict·sha 집계 → pass) / `--merge`(합본) / `--override --reason`(상한 도달 뒤 사용자 승인을 지금 sha 에 기록 — `review-override.md`) / `--extend-round --reason`(상한 뒤 라운드 하나를 사용자 결정으로 열기 — `review-extend.md`). 상한을 넘는 `--snapshot` 은 exit 1. 필수 여부는 Size 축만. 리뷰 파일 셋째 줄 `model:` 을 `--status` 가 리뷰어별로 읽어요 | `spec-validate` |
| `rules-audit-scope.sh` | 룰 대조(G7) 범위 — 변경 파일마다 걸린 spirit·모듈 룰(편집 훅과 같은 매칭 함수) · 상시 룰(Constitution · `paths:` 없는 spirit 룰, 그리고 `config.yml` 의 `extra_rule_files` 중 있는 파일. 없는 경로는 warnings) · 새 파일. rules-auditor 브리프의 입력. `--from-tasks` 는 구현 전 spec 리뷰용 — 미완료 task 의 `files:` 로 룰을 매칭해 evaluator(spec 모드) 브리프에 넣어요 | `spec-implement`, `spec-validate` |
| `lanes-dispatch.sh` | 레인 디스패치 원장 — `--assign / --dispatch <레인 \| T010,T011> / --report <레인 \| T010,T011> / --status`. tasks.md 의 `레인:`·`디스패치:`·`보고:` 필드를 쓰고, 파일 소유 충돌이면 dispatch 거부. `--stack-files [--path]` 는 이번 스택에서 바뀐 파일만, `--dispatch` 는 스택 밖 기존 파일을 `outside_stack` 로 | `lane`, `spec-implement` |
| `mark-task.sh` | tasks.md 체크박스를 켜요 — `--task T013[,T014] [--state x\|~]` · `--next`(펜스 밖에서 `의존:` 이 전부 `[x]`·`[~]` 인 첫 미완료 — 전부 막혔으면 warning + `blocked_tasks`). 줄 **앞** ID 만 매칭(본문 언급 무시), 코드 펜스 건너뜀, `tasks.md.lock`, 쓰기 전후 `[x]` 개수 검증. 여러 ID 는 트랜잭션(하나라도 없으면 무변경) | `spec-implement` |
| `zero-init.sh` | 0→1 첫날 팩 설치 (룰은 라이브 `spirit/rules/`, 템플릿은 `_templates/zero/`) — 덮어쓰지 않고 SP 토큰 충돌만 경고 | `zero` |
| `zero-domain-risk.sh` | `config.yml` 의 `domain_risk` 블록 통째 교체 (`--show/--set/--default`) — 출고 예시 키가 남으면 triage 가 영원히 default_risk 로 흘러요 | `zero` |
| `zero-probe.sh` | 네거티브 프로브 — 일부러 위반을 만들어 차단이 실제로 도는지 확인 | `zero` |
| `zero-verify.sh` | `config.yml commands` 를 파이프 없이 실행하고 증거 블록 생성 — 안 돌린 게이트도 보고 (하나도 안 돌면 exit 2). `--record <spec>` 은 `<spec>/verify.json`(작업 트리 지문 포함)에 남겨 G8 이 읽어요 | `zero`, `spec-implement` |
| `zero-ablation.sh` | 산문 룰 전체를 끄고 무엇이 깨지는지 재는 ablation (`--off/--on/--status`) — `--on` 이 회차를 기록하고 다음 기한(+180일)을 인계 노트 `next` 에 체크박스로 (doctor 가 추적) | `zero`, `doctor` |
| `zero-guard-bash.sh` | **(`.ax/hooks/pre-bash/` 에 설치 — 이 디렉터리 밖)** pre-bash 가드: `git add -A` 차단(exit 2) · 검증 명령 파이프 경고. hook 규약이라 `--json` 표준 밖이에요 | (hook) |
| `ade-settings.sh` | `.claude/settings.json` 의 goax 훅을 템플릿에서 생성 (ADE 루트는 `goax_ade_root` — `--ade-root` → config `ade_root` → git 최상위) — 모노레포면 ADE 루트(저장소 루트)에 `env CLAUDE_PROJECT_DIR=…/<rel>` 형식으로, 단일 저장소면 프로젝트 settings 에 템플릿 그대로. `--check`(누락·잔재) · `--apply`(goax 훅 명령만 교체, 사용자 훅·permissions·statusLine 보존, 락, 백업 파일 없음). `.ax/settings.json.suggested` 머지도 이걸로 — `jq '*'` 는 배열을 통째로 바꿔요 | `doctor`, `vendor`, `up`, `onboarding` |
| `design-caps.sh` | 화면 작업에 쓸 도구를 슬롯(tokens·components·reference·render·measure)별로 찾아요 — 프로젝트 토큰·테마 파일 · components.json · Storybook, 설정에 등록된 MCP 서버 **이름**(비밀값은 안 읽어요), agent-browser·playwright·simctl·adb, Pillow. 없어도 screen skill 은 내장 지식으로 끝까지 돌아요 | `screen` |
| `screen-measure.sh` | 스크린샷 원본을 논리 폭으로 나눠 스캔라인 구간을 pt 로 재요(`--x`/`--y`) · 전후 픽셀 diff(`--diff`, 상태바 잘라내기). python3+Pillow 없으면 exit 2 — 그땐 "실측 아님" | `screen`, `screen-designer` |
| `screen-report-check.sh` | screen-designer 리포트를 판정 전에 결정론으로 검사해요 — 첫 줄 `verdict:` 형식 · `통과` 면 실제로 있는 스크린샷 · 게이트 표 측정값 빈 칸 0 · ❌ 0, `실측 아님` 이면 ❌ 를 적을 미해결 절. skill 은 이 JSON 만 읽어요 | `screen`, `spec-implement` |
| `detect-stack.sh` | 프로젝트가 **선언한** 진입점(package.json scripts·lockfile · Makefile/justfile/Taskfile 타깃 · gradlew/mvnw · 언어 매니페스트와 거기 선언된 도구)에서 `commands.*` · `commands.lint_file` 후보와 모노레포 신호를 뽑아요. 추측하지 않아요 — 모르는 생태계는 후보가 비어요 | `onboarding`, `zero` |
| `config-set.sh` | `.ax/config.yml` 의 `<섹션>.<키>` 또는 최상위 스칼라(`ade_root`) 한 값을 락 안에서 — 스칼라 설정 · `--add`(블록 리스트에 한 줄, 중복이면 그대로) · `--clear`. 없는 키는 만들지 않아요 | `onboarding`, `zero` |
| `config-merge.sh` | 템플릿에만 있는 config.yml 키(최상위 · 섹션 아래 2칸)를 바로 위 주석과 함께 기본값으로 더해요. 이미 있는 값과 `domain_risk` 는 그대로, `<config.yml>.lock` 안에서, 백업 없음 | `provision.sh`(`/up` 재실행) |
| `vendor-skills.sh` | goax skill/command/agent 를 저장소에 동봉(`--plugin-dir` cp) — 모노레포처럼 ADE 루트 ≠ 프로젝트 루트일 때 `.goax-root` 포인터도 씀. `--check` 로 동봉본 ↔ plugin 버전 비교만. ADE 루트는 `goax_ade_root`(`--ade-root` → config `ade_root` → git 최상위), ade-settings 와 같아요 | `vendor`, `doctor` |

## 표준 (모든 스크립트 공통)

- shebang: `#!/usr/bin/env bash`
- `set -euo pipefail`
- 옵션: `--json` (기계 출력), `--dry-run` (쓰는 스크립트는 무엇을 바꿀지만 보여주고, 읽기 전용은 no-op 으로 받아요), `--help/-h` — `--help` 는 `goax_help "${BASH_SOURCE[0]}"` 로 헤더 주석 블록을 그대로 찍어요 (줄 번호 `sed -n '2,NNp'` 금지 — 헤더가 자라면 `Exit:` 계약이 잘려요, smoke 가 잡아요)
- stderr: `[goax]` prefix 로그·경고
- stdout: `--json` 시 JSON, 아니면 사용자 친화 텍스트
- exit code: `0` ok(경고 있어도 ok), `1` error(`--strict` 위반 포함), `2` skipped (대상 없음 · graceful degradation)
- 임시 파일은 맨 `$(mktemp)` 대신 `goax_mktemp [-d] "$ROOT"` — `mktemp` 가 죽으면 `.ax/.session/tmp/` 로 폴백하고, 그것도 안 되면 1 을 돌려줘요. 호출자는 `|| { goax_tmp_error; exit "$EXIT_ERROR"; }` 로 받아요 (헬퍼 안에서 exit 하면 `$(...)` 서브셸만 끝나요) (`$(...)` 안이라 헬퍼는 stderr 에만 사유를 적어요). 실측: `claude plugin eval` 샌드박스는 `$TMPDIR` 쓰기를 막는데, `check-rule-enforcement.sh` 가 빈 경로로 계속 가 룰 0건 검사 → "all invariants pass" 를 찍었어요. 인프라 실패는 error 여야지 초록불이면 안 돼요 (smoke §48 이 맨 mktemp 를 잡아요)
- git hook 경로는 맨 `git rev-parse --git-path` 대신 `goax_git_hook_path "$ROOT" pre-commit` — git 이 못 돌면 `.git`(디렉토리·`gitdir:` 포인터)과 `.git/config` 의 `core.hooksPath` 를 직접 읽어요. 실측: 샌드박스에서 `/usr/bin/git` xcrun 셔틀이 죽어 C2 가 "미설치" 오탐, I6 가 프로젝트 훅을 못 봤어요 (smoke §49)

### 의도적 편차 (documented deviation)

아래 스크립트는 `-e`(errexit) 를 뺐어요 — grep 이 매칭 0건일 때 exit 1 을 반환하는 파이프라인에
의존(`... | grep ... | wc -l` 류)하고 있어서, `-e` 를 켜면 "매칭 없음"이 스크립트 조기 종료로
오작동해요. 각 자리에서 `|| true` 로 개별 guard 하는 대신 스크립트 전체에서 `-e` 를 뺀 선택:

- `set -u` 만: `build-memory.sh`, `update-state.sh`
- `set -uo pipefail`: `check-rule-enforcement.sh`, `check-sensor-liveness.sh`, `detect-model.sh`, `doctor-scan.sh`, `init-mistake-file.sh`, `install-git-hooks.sh`, `rule-draft.sh`, `rule-lint.sh`, `rules-budget.sh`, `rules-compress.sh`, `rules-index.sh`, `spirit-lint.sh`, `tasks-gate.sh`, `tasks-plan.sh`, `vendor-skills.sh`, `zero-probe.sh`

나머지 스크립트는 모두 `set -euo pipefail`. (목록이 실제와 갈리면 신뢰할 수 없으니, 바뀔 때마다
`grep -l '^set -[a-z]*$' *.sh` 로 재확인하고 이 목록을 갱신해요.)

## `--json` 출력 스키마

```json
{
 "status": "ok" | "warning" | "error" | "skipped",
 "result": { ... },
 "next_step": "string (사용자에게 보여줄 다음 액션)",
 "warnings": ["string", ...],
 "errors": ["string", ...]
}
```

`warning` — 대상은 정상 처리됐지만 사용자가 봐야 할 게 있을 때(예: `check-rule-enforcement.sh`
위반 존재, `lanes-dispatch.sh` 원장 불일치). `error`/`skipped` 와
달리 **exit code 는 `0`** 이에요 — caller 가 exit 만 보고 넘어가면 이 신호를 놓쳐요, `status` 를
같이 봐야 해요. `warning` 을 emit 하는 스크립트: `check-manifest-install.sh`, `check-rule-enforcement.sh`,
`check-sensor-liveness.sh`, `constitution-apply.sh`, `doctor-scan.sh`, `lanes-dispatch.sh`,
`lanes-hotfiles.sh`, `mark-task.sh`(`--next` 전부 의존에 막힘), `rules-index.sh`, `spec-review.sh`, `spirit-lint.sh`, `status-note.sh`,
`tasks-gate.sh`, `tasks-plan.sh`, `zero-ablation.sh`.

`--json` 의 stdout 은 **이 envelope 한 줄뿐**이에요 — 오류여도 같아요 (`goax_error` 가 `JSON_MODE=true` 거나 인자에 `--json` 이 있으면 envelope 으로
찍어요 — 파서가 `--json` 에 닿기 전의 오류도요). 사람용 로그는 stderr 로. 라벨 같은 값엔 줄바꿈을 넣지 않아요(줄 배열로) — 보고에 그대로 붙이는 내용 필드
(`zero-verify.sh` 의 `evidence`)만 예외예요. smoke 가 설치본에서 모든 스크립트를 `--json --dry-run` 으로 돌려 한 줄 ·
유효한 JSON · 줄바꿈 든 문자열 없음 · 설치본 파일 불변을 확인해요.

LLM(SKILL.md)이 이 JSON을 받아 사용자에게 ✓ 메시지 출력. 결정론 부분(번호, 경로, sha)은 LLM이 재해석하지 않음 — script가 SSOT.

## 쓰기 규약 — 여러 세션이 같은 파일을 건드릴 때

`tasks.md`·`state.json`·`current-task.json`·`.claude/settings.json`·`AGENTS.md`·`.ax/config.yml` 처럼 여러
스크립트·여러 세션이 같은 파일을 `read → 가공 → tmp.$$ → mv` 하는 자리는 **락 없이는 동시 쓰기에서
갱신이 유실돼요** (읽은 뒤 서로를 못 보고 덮어써요). `common.sh` 의 헬퍼로 감싸요:

```bash
LOCK="<대상 절대경로>.lock"
goax_lock "$LOCK" "${GOAX_LOCK_TIMEOUT:-10}" || fail "다른 프로세스가 <대상> 을 쓰는 중이에요 — 잠시 뒤 다시 해요"
# ... 멱등 프로브 · 읽고 바꾸고 tmp 에 쓰고 mv ...
goax_unlock "$LOCK"
```

**락 창은 `mv` 가 아니라 "이 실행이 파일을 바꿀지 말지를 정하는 첫 읽기" 부터예요.** 멱등
`grep -q`(이미 등록됐나 · 이미 적용됐나)를 락 밖에 두면 두 프로세스가 둘 다 "아직 없다" 를 읽고
둘 다 써요 — 실측: `zero-init.sh` 5개 동시 실행이 같은 훅을 3번 등록했어요.

**락 단위는 스크립트가 아니라 대상 파일이에요.** `constitution-apply.sh` 는 prepend·drop·
`--append-index` 세 모드가 같은 `<대상>.lock` 을 잡아요. `state.json`(`update-state.sh` ↔
`tasks-gate.sh`) · `.claude/settings.json`(`register-spirit-hook.sh` ↔ `zero-init.sh`) 처럼 두
스크립트가 같은 파일을 쓰면 락 경로 문자열을 **글자 그대로 맞춰야** 서로를 막아요 — 다른 이름이면
락이 두 개가 돼서 무의미해요. 경로는 **절대경로**여야 해요 — 프로젝트 루트로 `cd` 한 스크립트는
대상이 상대 경로라 `goax_normalize_path "$TARGET" "$PROJECT_ROOT"` 로 절대화해요.

**`--dry-run` 은 락을 안 잡고 아무것도 안 써요.** 락 디렉토리 자체가 부작용이에요. dry-run 분기
*앞에서* `ensure_file` 같은 헬퍼를 부르면 dry-run 이 여전히 파일을 만들어요 — 그런 호출은 분기
뒤로 옮겨요.

`goax_lock` 은 `mkdir` 원자성으로 락을 잡고(0.05→0.2s 폴링, 2번째 인자가 타임아웃 · 기본 10s),
기록된 PID 가 죽었으면(5초 뒤부터), 또는 PID 파일이 없는 락이 `GOAX_LOCK_STALE`(60초)을 넘겼으면 stale 로 보고 회수해요. **살아 있는 홀더는 아무리 오래 잡고 있어도 안 뺏어요** — 대기자는 타임아웃(`GOAX_LOCK_TIMEOUT`, 기본 10초)까지 기다리다 exit 1 이에요. 대기가 길어 곤란한 자리
(테스트 등)는 `GOAX_LOCK_TIMEOUT=1` 로 줄여요. 획득 실패는 무한 대기가 아니라 exit 1 +
`--json` 이면 `{"status":"error"}` 봉투예요. `EXIT`/`INT`/`TERM` trap 으로 자동 해제돼요
— **단, 스크립트가 이미 자기 trap 을 걸어뒀으면 그 trap 이 덮어써져요.** 그런 스크립트
(`check-spec-clarity.sh`, `check-rule-enforcement.sh`, `promote-mistake.sh` 처럼 `trap ... EXIT` 가
있는 경우)는 자기 trap 안에서 `goax_unlock_all` 을 같이 호출해요.

`--spec` 인자를 받는 스크립트는 축약(`--spec 001`)을 각자 다르게 풀지 말고 `goax_resolve_spec`
(정확 일치 → prefix 1개 → 실패/모호)을 써요. 후보가 여럿이면 `GOAX_SPEC_CANDIDATES` 에 담겨요.

**로케일 — `[a-z]`/`[A-Z]` 브래킷을 새로 쓰지 마세요.** en_US.UTF-8 collation 에서 `[a-z]` 는
정렬 순서(aAbB…zZ) 때문에 대문자까지 삼켜요 — 실측: `case "$x" in [a-z]*)` 가 `Payment` 를
통과시켰어요. `[[:lower:]]`·`[[:upper:]]`·`[[:alnum:]]` 를 쓰거나, 옛 코드를 못 고치는 자리는
`common.sh` 최상단의 `export LC_COLLATE=C` 가 안전망이에요 (이미 있는 export — 새로 추가할 필요
없음, 브래킷을 새로 안 쓰면 충분해요).
- 문자 클래스에 한글 **범위**(`[가-힣]`)를 쓰지 않아요 — GNU grep 은 C.UTF-8 에서 "Invalid collation character" 로 거부해요(BSD grep 은 통과라 리눅스 CI 에서만 드러나요). 부정 클래스(`[^<>]`)나 POSIX 클래스로 써요.
- awk 에서 `substr`/`length` 로 문자열을 직접 자르지 않아요 — macOS 기본 awk(BWK)는 바이트 단위라 한글 한 글자를 반으로 가르고, 다음 정규식이 `towc: multibyte conversion failure` 로 awk 전체를 죽여요(리눅스는 gawk 가 문자 단위, mawk 는 towc 검사가 없어 둘 다 안 죽어요 — macOS 에서만 터지고, 긴 한글 픽스처 없이는 CI 에서도 안 드러나요). `common.sh` 의 `GOAX_AWK_CLIP`(`clip(s, n)`, 낱말 경계로만 자름)을 써요.

**`tasks.md` 를 파싱하는 스크립트는 코드펜스를 건너뛰어요.** `_templates/spec/tasks.md` 자체가
형식 설명 예시(`- [ ] T001 [P] [AC2] …`)를 코드펜스 안에 담고 있어서, 펜스를 안 보면 그 예시 줄이
실제 task 로 세여요. awk 파서는 이 3줄로 펜스를 건너뛰어요:
```awk
/^[[:space:]]*```/ { fence = !fence; next }
fence { next }
```

## graceful degradation

외부 도구(jq, shasum 등)가 없어도 스크립트는 죽지 않고 `--json`이면 `status:skipped`로 응답해요. caller가 fallback 처리.

## 설계 원칙 (왜 이렇게 만들었나)

1. **LLM 선의 의존 제거**까지 마크다운에 박힌 bash를 LLM이 매번 재해석. 동일 작업이 매번 다르게 실행될 위험. 스크립트로 분리 = 결정론
2. **데이터 흐름 SSOT** — `.ax/current-task.json`이 triage→spec→audit 사이 컨텍스트 전달 + 세션 간 인계(handoff)
3. **빠른 실행** — bash 한 번 호출이 LLM 재추론보다 100× 빠름
4. **테스트 가능** — `tests/smoke.sh`가 `bash -n` + `--help` + `--json` syntax 검증
5. **단일 OS** — bash만, PowerShell pair 없음 (Linux/macOS only)
