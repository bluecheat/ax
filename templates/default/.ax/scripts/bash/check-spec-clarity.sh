#!/usr/bin/env bash
# .ax/scripts/bash/check-spec-clarity.sh — spec.md 명료성 게이팅 + 진행률 visibility
#
# Usage:
#   bash check-spec-clarity.sh --spec <id-slug> [--json] [--help]
#   bash check-spec-clarity.sh --file <path>     [--json] [--help]
#
# 검사 항목 (게이팅 — fail 시 진행 차단):
#   1. 미해결 마커 `**NEEDS CLARIFICATION**` 잔존 → fail
#      (마커 형식만 — 산문에서 이름을 언급하는 건 안 잡아요)
#   2. placeholder `<...>` 본문 잔존        → fail
#      (표 셀 `^|` · URL `<http...>` · 이메일 · code fence ``` · 인라인 코드 `…` 화이트리스트)
#      걸린 줄은 result.placeholder_lines 에 "줄번호: 본문" 으로 그대로 보여줘요 — 몇 건인지만 알면 찾으러 다녀요
#   3. 필수 섹션 본문 1 라인 이상           → fail
#      (§1.1 한 줄 정의, §3 성공 기준, §4 사용자 시나리오)
#
# 진행률 visibility (게이팅 X — 사용자 인지용):
#   4. tasks.md 의 - [ ] / - [x] 비율 (있으면)
#   5. spec.md §3 (성공 기준) AC 의 - [ ] / - [x] 비율
#
# 4·5 는 spec-implement 우회로 코드 commit 했을 때 체크박스 동기화 누락을
# 즉시 노출. status 에 영향 X (warning 으로 표시).
#
# 포함 항목 출처 (경고 — 게이팅 X):
#   6. `- 포함:` 줄(체크박스, 굵게 허용)마다 `(요청: …)` 이나 `(제안: …)` 가 있는지 봐요.
#      `포함:` 뒤가 비어 있으면 그 아래 더 들여쓴 목록 줄을 항목으로 봐요.
#      없는 줄은 result.unsourced_includes 에 "줄번호: 본문" 으로 싣고 warnings 에 한 줄 남겨요. status 는 그대로예요.
#      이유: 옛 spec 은 출처 없이 써 왔어요. 경고로 두어야 진행 중인 spec 이 갑자기 막히지 않아요.
#
# Output (--json):
#   {"status":"ok"|"error",
#    "result":{"file":"...", "needs_clarification":N, "placeholders":N,
#              "placeholder_lines":["12: 담당: <이름>", ...],
#              "empty_sections":[...],
#              "unsourced_includes":["33: - [ ] 포함: 캐시 계층", ...],
#              "tasks_progress":{"total":N,"completed":N,"open":N},
#              "ac_progress":{"total":N,"completed":N,"open":N}},
#    "next_step":"...",
#    "warnings":[...],
#    "errors":[...]}
#
# Exit: 0 ok | 1 fail | 2 skipped

set -euo pipefail

SCRIPT_DIR="$(CDPATH="" cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=common.sh
source "$SCRIPT_DIR/common.sh"

JSON_MODE=false
SHOW_HELP=false
SPEC=""
FILE=""

while [ $# -gt 0 ]; do
    case "$1" in
        --json)    JSON_MODE=true ;;
        --dry-run) : ;;                 # 읽기 전용이라 no-op (인터페이스 통일)
        --help|-h) SHOW_HELP=true ;;
        --spec)    shift; SPEC="${1:-}" ;;
        --file)    shift; FILE="${1:-}" ;;
        *) goax_error "unknown option: $1"; exit "$EXIT_ERROR" ;;
    esac
    shift
done

if [ "$SHOW_HELP" = true ]; then
    goax_help "${BASH_SOURCE[0]}"
    exit "$EXIT_OK"
fi

# 대상 파일 결정
if [ -n "$FILE" ]; then
    TARGET="$FILE"
elif [ -n "$SPEC" ]; then
    PROJECT_ROOT=$(find_project_root) || exit "$EXIT_ERROR"
    # --spec 해석은 공통 규칙 — 여럿이면 첫 번째를 조용히 고르지 않고 멈춰요 (새 ID 는 날짜 앞부분이 겹쳐요)
    RESOLVED=$(goax_resolve_spec "$SPEC" "$PROJECT_ROOT/.ax/docs/spec") && RC=0 || RC=$?
    if [ "$RC" -eq 2 ]; then
        if [ "$JSON_MODE" = true ]; then json_error "--spec '$SPEC' 이 여러 spec 에 걸려요: ${GOAX_SPEC_CANDIDATES} — 하나를 정확히 적으세요"; fi
        goax_error "--spec '$SPEC' 이 여러 spec 에 걸려요: ${GOAX_SPEC_CANDIDATES}"; exit "$EXIT_ERROR"
    fi
    [ "$RC" -eq 0 ] && SPEC="$RESOLVED"
    TARGET="$PROJECT_ROOT/.ax/docs/spec/$SPEC/spec.md"
else
    if [ "$JSON_MODE" = true ]; then
        json_error "--spec or --file required"
    else
        goax_error "--spec or --file required"
        exit "$EXIT_ERROR"
    fi
fi

if [ ! -f "$TARGET" ]; then
    if [ "$JSON_MODE" = true ]; then
        json_error "파일이 없어요: $TARGET — spec 목록은 ls .ax/docs/spec/ · --spec <id> 로 주면 그 spec.md 를 찾아요"
    else
        goax_error "파일이 없어요: $TARGET — spec 목록은 ls .ax/docs/spec/ · --spec <id> 로 주면 그 spec.md 를 찾아요"
        exit "$EXIT_ERROR"
    fi
fi

# code fence 라인과 인라인 코드 `…` 를 지운 본문을 임시 파일로 — `<패턴>` 같은 코드 인용은 placeholder 가 아니에요
# --file 모드는 PROJECT_ROOT 가 비어 있어요 — 헬퍼가 스스로 루트를 찾아요
TMP_BODY=$(goax_mktemp "${PROJECT_ROOT:-}") || { goax_tmp_error; exit "$EXIT_ERROR"; }
trap 'rm -f "$TMP_BODY"' EXIT
awk '
    /^```/ { in_fence = !in_fence; print ""; next }
    { if (in_fence) { print "" } else { gsub(/`[^`]*`/, "``"); print } }
' "$TARGET" > "$TMP_BODY"

# 1. NEEDS CLARIFICATION 검사
# 마커 형식 `**NEEDS CLARIFICATION**` 만 — 템플릿 헤더·안내문이 이름을 산문으로
# 언급하는 걸 마커로 세면 "성실히 채운 spec" 이 통과할 수 없어요.
NEEDS_LINES=$(grep -nE '\*\*NEEDS CLARIFICATION\*\*' "$TMP_BODY" 2>/dev/null || true)
if [ -z "$NEEDS_LINES" ]; then
    NEEDS_COUNT=0
else
    NEEDS_COUNT=$(printf '%s\n' "$NEEDS_LINES" | wc -l | tr -d ' ')
fi

# 2. placeholder `<...>` 검사 — 표 row · URL · 이메일 제외
# 문자 클래스에 한글 범위(`[가-힣…]`)를 쓰지 않아요 — GNU grep 은 C.UTF-8 에서 그 범위를
# "Invalid collation character" 로 거부하고, 2>/dev/null 에 삼켜져 placeholder 가 0건으로 보였어요
# (macOS BSD grep 은 통과라 CI 의 ubuntu 에서만 드러났어요). 부정 클래스는 로케일과 무관해요.
PLACEHOLDER_LINES=$(grep -nE "<[^<>=\"'()]+>" "$TMP_BODY" 2>/dev/null \
    | grep -vE "^[0-9]+:[[:space:]]*\|" \
    | grep -vE "<https?://" \
    | grep -vE "<[A-Za-z][A-Za-z0-9.+-]*@" \
    || true)
if [ -z "$PLACEHOLDER_LINES" ]; then
    PLACEHOLDER_COUNT=0
else
    PLACEHOLDER_COUNT=$(printf '%s\n' "$PLACEHOLDER_LINES" | wc -l | tr -d ' ')
fi
# 걸린 줄을 "줄번호: 본문" 으로 — 앞뒤 공백을 떼고 길면 낱말 경계에서 잘라요 (JSON 에 통째로 싣기엔 길어요).
# 자르는 건 `cut -c` 가 아니라 공용 clip() 이에요 — GNU cut 의 -c 는 바이트라 한글을 반으로 가르고,
# 깨진 바이트가 이 JSON 문자열에 들어가면 호출부의 jq 가 통째로 죽어요 (실측: ubuntu C·C.UTF-8 둘 다 BROKEN).
PLACEHOLDER_SHOWN=()
if [ "$PLACEHOLDER_COUNT" -gt 0 ]; then
    while IFS= read -r line; do
        [ -n "$line" ] || continue
        PLACEHOLDER_SHOWN+=("$line")
    done <<EOF
$(printf '%s\n' "$PLACEHOLDER_LINES" | awk "$GOAX_AWK_CLIP"'
    {
        ln = $0;   sub(/:.*/, "", ln)
        body = $0; sub(/^[0-9]+:/, "", body)
        gsub(/^[ \t]+/, "", body); gsub(/[ \t]+$/, "", body)
        print ln ": " clip(body, 120)
    }')
EOF
fi

# 3. 필수 섹션 본문 검사 (§1.1, §3, §4)
# 본문 = 다음 `## ` 또는 `### ` 가 나오기 전까지의 비어있지 않은 라인
EMPTY_SECTIONS=()

check_section_body() {
    local section_re="$1"
    local label="$2"
    local count
    count=$(awk -v re="$section_re" '
        $0 ~ re { in_sec=1; next }
        in_sec && /^(## |### )/ { in_sec=0 }
        in_sec && /^---$/ { next }
        in_sec && NF { print }
    ' "$TMP_BODY" | grep -cvE "^[[:space:]]*$" || true)
    if [ "${count:-0}" -lt 1 ]; then
        EMPTY_SECTIONS+=("$label")
    fi
}

check_section_body '^### 1\.1' "§1.1 한 줄 정의"
check_section_body '^## 3\.' "§3 성공 기준"
check_section_body '^## 4\.' "§4 사용자 시나리오"

# 4. tasks.md 진행률 (visibility — 게이팅 X)
TASKS_FILE="$(dirname "$TARGET")/tasks.md"
TASKS_TOTAL=0
TASKS_COMPLETED=0
TASKS_OPEN=0
if [ -f "$TASKS_FILE" ]; then
    # code fence 안의 형식 설명 (`- [ ] T001 …`) 은 실 task 가 아니에요 — 걷어내고 세요
    TASKS_BODY=$(awk '
        /^[[:space:]]*```/ { fence = !fence; next }
        fence { next }
        { print }
    ' "$TASKS_FILE")
    TASKS_COMPLETED=$(printf '%s\n' "$TASKS_BODY" | grep -cE '^- \[x\]' 2>/dev/null || true)
    TASKS_OPEN=$(printf '%s\n' "$TASKS_BODY" | grep -cE '^- \[ \]' 2>/dev/null || true)
    TASKS_TOTAL=$((TASKS_COMPLETED + TASKS_OPEN))
fi

# 5. AC (성공 기준) 진행률 (visibility — 게이팅 X)
# spec.md §3 안의 - [ ] / - [x] 만 추출 — 다른 섹션의 체크박스는 무시
AC_TOTAL=0
AC_COMPLETED=0
AC_OPEN=0
AC_BODY=$(awk '
    /^## 3\./ { in_sec=1; next }
    in_sec && /^## / { in_sec=0 }
    in_sec { print }
' "$TMP_BODY")
if [ -n "$AC_BODY" ]; then
    AC_COMPLETED=$(printf '%s\n' "$AC_BODY" | grep -cE '^- \[x\]' 2>/dev/null || true)
    AC_OPEN=$(printf '%s\n' "$AC_BODY" | grep -cE '^- \[ \]' 2>/dev/null || true)
    AC_TOTAL=$((AC_COMPLETED + AC_OPEN))
fi

# 6. 포함 항목 출처 (경고 — 게이팅 X)
# `포함:` 뒤가 비면 그 줄은 묶음 머리예요 — 아래에 더 들여쓴 목록 줄을 항목으로 봐요. 빈 줄은 묶음을 끝내지 않아요.
UNSOURCED_SHOWN=()
while IFS= read -r line; do
    [ -n "$line" ] || continue
    UNSOURCED_SHOWN+=("$line")
done <<EOF
$(awk "$GOAX_AWK_CLIP"'
    function ind(s) { match(s, /[^ \t]/); return RSTART - 1 }
    function sourced(s) { return s ~ /\((요청|제안)[ \t]*:/ }
    function show(n, s) { gsub(/\t/, " ", s); gsub(/^[ \t]+/, "", s); gsub(/[ \t]+$/, "", s); print n ": " clip(s, 120) }
    BEGIN { head = -1 }
    {
        if (head >= 0) {
            if ($0 ~ /^[ \t]*$/) next
            if ($0 ~ /^[ \t]*[-*+][ \t]/ && ind($0) > head) { if (!sourced($0)) show(NR, $0); next }
            head = -1
        }
        if ($0 ~ /^[ \t]*[-*+][ \t]+(\[[ xX~]\][ \t]+)?(\*\*)?포함(\*\*)?[ \t]*:/) {
            rest = $0; sub(/포함(\*\*)?[ \t]*:(\*\*)?/, "", rest); sub(/^[ \t]*[-*+][ \t]+(\[[ xX~]\][ \t]+)?(\*\*)?/, "", rest)
            if (rest ~ /^[ \t]*$/) { head = ind($0); next }
            if (!sourced($0)) show(NR, $0)
        }
    }' "$TMP_BODY")
EOF
UNSOURCED_COUNT=${#UNSOURCED_SHOWN[@]}

# 결과 집계
ERRORS=()
[ "$NEEDS_COUNT" -gt 0 ] && ERRORS+=("NEEDS CLARIFICATION 잔존: ${NEEDS_COUNT}건")
[ "$PLACEHOLDER_COUNT" -gt 0 ] && ERRORS+=("placeholder 잔존: ${PLACEHOLDER_COUNT}건")
[ ${#EMPTY_SECTIONS[@]} -gt 0 ] && ERRORS+=("빈 섹션: ${EMPTY_SECTIONS[*]}")

# warnings — 진행률 visibility (게이팅 영향 X)
WARNINGS=()
if [ "$TASKS_TOTAL" -gt 0 ] && [ "$TASKS_OPEN" -gt 0 ]; then
    WARNINGS+=("tasks 진행률: ${TASKS_COMPLETED}/${TASKS_TOTAL} (미체크 ${TASKS_OPEN}건)")
fi
if [ "$AC_TOTAL" -gt 0 ] && [ "$AC_OPEN" -gt 0 ]; then
    WARNINGS+=("AC 진행률: ${AC_COMPLETED}/${AC_TOTAL} (미체크 ${AC_OPEN}건)")
fi
if [ "$UNSOURCED_COUNT" -gt 0 ]; then
    WARNINGS+=("출처 없는 포함 항목: ${UNSOURCED_COUNT}건 — 줄 끝에 (요청: 사용자 원래 말 인용) 이나 (제안: 사용자 확인 필요) 를 붙여요")
fi

STATUS="ok"
NEXT_STEP="spec.md 명료성 통과 — plan/tasks 진행 가능"
if [ ${#ERRORS[@]} -gt 0 ]; then
    STATUS="error"
    NEXT_STEP="errors 항목 해소 후 재검사"
elif [ "$UNSOURCED_COUNT" -gt 0 ]; then
    NEXT_STEP="명료성 통과 — 출처 없는 포함 항목을 사용자에게 보여주고, 사용자가 한 말이면 요청, 아니면 제안으로 적어요"
elif [ ${#WARNINGS[@]} -gt 0 ]; then
    NEXT_STEP="명료성 통과 — 진행률 미동기화 항목 검토 (spec-implement 우회 여부)"
fi

# JSON 출력
if [ "$JSON_MODE" = true ]; then
    # empty_sections array
    if [ ${#EMPTY_SECTIONS[@]} -eq 0 ]; then
        empty_json="[]"
    else
        empty_json="["
        first=true
        for s in "${EMPTY_SECTIONS[@]}"; do
            [ "$first" = true ] || empty_json+=","
            empty_json+="\"$(printf '%s' "$s" | sed 's/"/\\"/g')\""
            first=false
        done
        empty_json+="]"
    fi

    # warnings array
    if [ ${#WARNINGS[@]} -eq 0 ]; then
        warnings_json="[]"
    else
        warnings_json="["
        first=true
        for w in "${WARNINGS[@]}"; do
            [ "$first" = true ] || warnings_json+=","
            warnings_json+="\"$(printf '%s' "$w" | sed 's/"/\\"/g')\""
            first=false
        done
        warnings_json+="]"
    fi

    placeholder_json="["
    first=true
    for pl in ${PLACEHOLDER_SHOWN[@]+"${PLACEHOLDER_SHOWN[@]}"}; do
        [ "$first" = true ] || placeholder_json+=","
        placeholder_json+="\"$(printf '%s' "$pl" | sed 's/\\/\\\\/g; s/"/\\"/g')\""
        first=false
    done
    placeholder_json+="]"

    unsourced_json="["
    first=true
    for ul in ${UNSOURCED_SHOWN[@]+"${UNSOURCED_SHOWN[@]}"}; do
        [ "$first" = true ] || unsourced_json+=","
        unsourced_json+="\"$(printf '%s' "$ul" | sed 's/\\/\\\\/g; s/"/\\"/g')\""
        first=false
    done
    unsourced_json+="]"

    RESULT=$(printf '{"file":"%s","needs_clarification":%s,"placeholders":%s,"placeholder_lines":%s,"empty_sections":%s,"unsourced_includes":%s,"tasks_progress":{"total":%s,"completed":%s,"open":%s},"ac_progress":{"total":%s,"completed":%s,"open":%s}}' \
                    "$TARGET" "$NEEDS_COUNT" "$PLACEHOLDER_COUNT" "$placeholder_json" "$empty_json" "$unsourced_json" \
                    "$TASKS_TOTAL" "$TASKS_COMPLETED" "$TASKS_OPEN" \
                    "$AC_TOTAL" "$AC_COMPLETED" "$AC_OPEN")

    if [ "$STATUS" = "ok" ]; then
        printf '{"status":"ok","result":%s,"next_step":"%s","warnings":%s}\n' \
               "$RESULT" "$NEXT_STEP" "$warnings_json"
    else
        # errors array
        errors_json="["
        first=true
        for e in "${ERRORS[@]}"; do
            [ "$first" = true ] || errors_json+=","
            errors_json+="\"$(printf '%s' "$e" | sed 's/"/\\"/g')\""
            first=false
        done
        errors_json+="]"
        printf '{"status":"error","result":%s,"next_step":"%s","warnings":%s,"errors":%s}\n' \
               "$RESULT" "$NEXT_STEP" "$warnings_json" "$errors_json"
        exit "$EXIT_ERROR"
    fi
else
    if [ "$STATUS" = "ok" ]; then
        goax_log "✓ $TARGET — 명료성 통과 (NEEDS=0, placeholders=0, 빈 섹션 없음)"
        if [ ${#WARNINGS[@]} -gt 0 ]; then
            for w in "${WARNINGS[@]}"; do
                goax_warn "$w"
            done
        fi
        for ul in ${UNSOURCED_SHOWN[@]+"${UNSOURCED_SHOWN[@]}"}; do
            printf '      %s\n' "$ul" >&2
        done
    else
        goax_error "✗ $TARGET — 명료성 미통과"
        for e in "${ERRORS[@]}"; do
            printf '  - %s\n' "$e" >&2
        done
        for pl in ${PLACEHOLDER_SHOWN[@]+"${PLACEHOLDER_SHOWN[@]}"}; do
            printf '      %s\n' "$pl" >&2
        done
        if [ ${#WARNINGS[@]} -gt 0 ]; then
            for w in "${WARNINGS[@]}"; do
                goax_warn "$w"
            done
        fi
        for ul in ${UNSOURCED_SHOWN[@]+"${UNSOURCED_SHOWN[@]}"}; do
            printf '      %s\n' "$ul" >&2
        done
        exit "$EXIT_ERROR"
    fi
fi
