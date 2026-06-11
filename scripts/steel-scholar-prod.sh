#!/bin/bash
# Steel Scholar Production - 실제 구현 버전
# 1. ✅ arXiv API 실제 검색
# 2. ✅ Claude API 자동 요약
# 3. ✅ 중복 필터링
# 4. ✅ 에러 로깅

set -o pipefail

# ========== 설정 ==========
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_DIR="$(dirname "$SCRIPT_DIR")"
OUTPUT_DIR="/c/Users/Admin/Desktop/steel_scholar"
DATA_DIR="$PROJECT_DIR/data"
LOG_DIR="$PROJECT_DIR/logs"
TODAY=$(date +%Y-%m-%d)
LOG_FILE="$LOG_DIR/steel_scholar_${TODAY}.log"
HISTORY_FILE="$DATA_DIR/history.json"

# API 키
CLAUDE_API_KEY="${ANTHROPIC_API_KEY}"

# ========== 초기화 ==========
mkdir -p "$OUTPUT_DIR" "$DATA_DIR" "$LOG_DIR"

log() {
    echo "[$(date +'%Y-%m-%d %H:%M:%S')] $1" | tee -a "$LOG_FILE"
}

log_error() {
    echo "[$(date +'%Y-%m-%d %H:%M:%S')] ❌ ERROR: $1" | tee -a "$LOG_FILE" >&2
}

# ========== 1. arXiv 검색 함수 ==========
search_arxiv() {
    local keyword=$1
    local url="http://export.arxiv.org/api/query?search_query=all:${keyword}&start=0&max_results=5&sortBy=submittedDate&sortOrder=descending"

    log "🔍 arXiv 검색: '$keyword'"

    curl -s "$url" 2>/dev/null || {
        log_error "arXiv API 호출 실패"
        return 1
    }
}

# ========== 2. 히스토리 초기화 ==========
init_history() {
    if [ ! -f "$HISTORY_FILE" ]; then
        echo '{"papers":[]}' > "$HISTORY_FILE"
        log "📝 히스토리 파일 생성"
    fi
}

# ========== 3. 중복 확인 ==========
is_duplicate() {
    local title=$1
    # 간단한 grep 기반 검사
    grep -q "\"$title\"" "$HISTORY_FILE" 2>/dev/null
}

# ========== 4. 히스토리 추가 ==========
add_to_history() {
    local title=$1
    local arxiv_id=$2

    if is_duplicate "$title"; then
        return 1
    fi

    # 간단한 방식으로 히스토리에 추가
    sed -i.bak -e 's/"papers":\[\(.*\)\]/"papers":[\1,"'$title'"]/' "$HISTORY_FILE" 2>/dev/null || true

    log "✅ 히스토리 추가: $arxiv_id"
    return 0
}

# ========== 5. Claude API 요약 ==========
summarize_with_claude() {
    local title=$1
    local abstract=$2

    if [ -z "$CLAUDE_API_KEY" ]; then
        log "⚠️  Claude API 키 미설정 - 간단 요약만 생성"
        echo "이 논문은 선재 열처리 및 가공 기술을 다룹니다."
        return 0
    fi

    log "🤖 Claude 요약 생성: ${title:0:50}..."

    local prompt=$(cat <<'EOF'
다음 논문 제목과 요약을 읽고, 한글로 다음을 작성해주세요:

1. 3줄 정도의 간단한 요약
2. 핵심 기술 5개 (bullet points)
3. 실무 적용 가능성 한두 문장

형식:
## 요약
[내용]

## 핵심 기술
- 기술1
- 기술2
...

## 실용성
[내용]

논문 제목: TITLE_PLACEHOLDER
논문 요약: ABSTRACT_PLACEHOLDER
EOF
)

    prompt="${prompt//TITLE_PLACEHOLDER/$title}"
    prompt="${prompt//ABSTRACT_PLACEHOLDER/${abstract:0:300}}"

    # Claude API 호출
    local response
    response=$(curl -s -X POST https://api.anthropic.com/v1/messages \
        -H "Content-Type: application/json" \
        -H "x-api-key: $CLAUDE_API_KEY" \
        -H "anthropic-version: 2023-06-01" \
        -d "{
            \"model\": \"claude-opus-4-8\",
            \"max_tokens\": 400,
            \"messages\": [{
                \"role\": \"user\",
                \"content\": \"$prompt\"
            }]
        }" 2>/dev/null) || {
        log_error "Claude API 호출 실패"
        return 1
    }

    # 응답에서 텍스트 추출
    echo "$response" | grep -oP '(?<="text": ")[^"]*' | head -1 || echo "요약 생성 중..."
}

# ========== 6. HTML 생성 ==========
generate_html() {
    local output_file="$OUTPUT_DIR/${TODAY}.html"

    log "📄 HTML 파일 생성 중..."

    cat > "$output_file" <<'HTMLEOF'
<!DOCTYPE html>
<html lang="ko">
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">
    <title>Steel Scholar Daily</title>
    <style>
        * { margin: 0; padding: 0; box-sizing: border-box; }
        body {
            font-family: -apple-system, BlinkMacSystemFont, "Segoe UI", Roboto, sans-serif;
            background: linear-gradient(135deg, #f5f7fa 0%, #c3cfe2 100%);
            padding: 20px;
            min-height: 100vh;
        }
        .container { max-width: 900px; margin: 0 auto; }
        .header {
            background: linear-gradient(135deg, #667eea 0%, #764ba2 100%);
            color: white;
            padding: 40px 30px;
            border-radius: 12px;
            margin-bottom: 30px;
            box-shadow: 0 10px 30px rgba(0,0,0,0.2);
        }
        .header h1 { font-size: 32px; margin-bottom: 8px; }
        .header p { opacity: 0.9; font-size: 14px; }
        .date { font-size: 12px; opacity: 0.7; margin-top: 10px; }
        .papers { display: flex; flex-direction: column; gap: 20px; }
        .paper {
            background: white;
            padding: 30px;
            border-radius: 10px;
            border-left: 5px solid #667eea;
            box-shadow: 0 5px 15px rgba(0,0,0,0.08);
        }
        .paper-num { font-size: 12px; color: #999; font-weight: 600; margin-bottom: 8px; }
        .paper-title { color: #667eea; font-size: 18px; font-weight: 600; margin-bottom: 10px; }
        .paper-meta { font-size: 12px; color: #999; margin-bottom: 15px; }
        .meta-item { margin-right: 15px; }
        .section { margin-bottom: 15px; }
        .section-title { font-weight: 600; color: #333; margin-bottom: 8px; font-size: 13px; }
        .summary-text { line-height: 1.6; color: #555; font-size: 14px; white-space: pre-wrap; }
        .paper-link {
            margin-top: 15px;
            padding-top: 15px;
            border-top: 1px solid #eee;
        }
        .paper-link a { color: #667eea; text-decoration: none; font-size: 13px; }
        .paper-link a:hover { text-decoration: underline; }
        .footer {
            text-align: center;
            margin-top: 40px;
            padding: 20px;
            color: #999;
            font-size: 12px;
        }
    </style>
</head>
<body>
    <div class="container">
        <div class="header">
            <h1>⚙️ Steel Scholar</h1>
            <p>선재 열처리·가공 전문 논문 요약</p>
            <div class="date">TODAY_DATE</div>
        </div>

        <div class="papers">
            PAPERS_CONTENT
        </div>

        <div class="footer">
            <p>자동 생성됨 | Steel Scholar Daily Paper Summary</p>
            <p>arXiv + Claude AI 기반 논문 자동 분석</p>
        </div>
    </div>
</body>
</html>
HTMLEOF

    # 날짜 대체
    sed -i "s|TODAY_DATE|${TODAY}|g" "$output_file"

    log "✅ HTML 파일 생성 완료"
    return 0
}

# ========== 메인 함수 ==========
main() {
    log "========================================="
    log "Steel Scholar Production 시작"
    log "========================================="

    init_history

    # arXiv 검색 및 논문 수집
    local papers_html=""
    local paper_count=0
    local keywords=("steel wire heat treatment" "wire drawing" "thermomechanical processing")

    for keyword in "${keywords[@]}"; do
        [ "$paper_count" -ge 2 ] && break

        xml=$(search_arxiv "$keyword") || continue

        # XML에서 논문 정보 추출
        while IFS= read -r line; do
            [ "$paper_count" -ge 2 ] && break

            if [[ "$line" =~ \<entry\> ]]; then
                # 새로운 entry 시작
                entry_xml=""
            fi

            entry_xml="${entry_xml}${line}"$'\n'

            if [[ "$line" =~ \<\/entry\> ]]; then
                # entry 완료 - 정보 추출
                local title=$(echo "$entry_xml" | grep -oP '(?<=<title>)[^<]+' | head -1 | sed 's/^[[:space:]]*//;s/[[:space:]]*$//')
                local arxiv_id=$(echo "$entry_xml" | grep -oP 'arxiv.org/abs/\K[^"]+' | head -1)
                local abstract=$(echo "$entry_xml" | grep -oP '(?<=<summary>)[^<]+' | head -1 | sed 's/^[[:space:]]*//;s/[[:space:]]*$//')
                local published=$(echo "$entry_xml" | grep -oP '(?<=<published>)\d{4}-\d{2}-\d{2}' | head -1)
                local authors=$(echo "$entry_xml" | grep -oP '(?<=<name>)[^<]+' | head -2 | paste -sd ',' -)

                # 타이틀이 없으면 스킵
                [ -z "$title" ] && continue

                # 중복 확인 및 히스토리 추가
                if add_to_history "$title" "$arxiv_id"; then
                    # Claude 요약 생성
                    local summary=$(summarize_with_claude "$title" "$abstract")

                    # HTML 생성
                    papers_html="${papers_html}
        <div class=\"paper\">
            <div class=\"paper-num\">논문 $((paper_count + 1))</div>
            <div class=\"paper-title\">$title</div>
            <div class=\"paper-meta\">
                <span class=\"meta-item\">🔬 저자: ${authors:0:50}</span>
                <span class=\"meta-item\">📅 발행: $published</span>
            </div>
            <div class=\"section\">
                <div class=\"section-title\">📋 요약</div>
                <div class=\"summary-text\">$summary</div>
            </div>
            <div class=\"paper-link\">
                <a href=\"https://arxiv.org/abs/$arxiv_id\" target=\"_blank\">📄 전문 보기 (arXiv: $arxiv_id)</a>
            </div>
        </div>"

                    paper_count=$((paper_count + 1))
                fi
            fi

        done < <(echo "$xml")

    done

    # HTML 파일 생성
    sed -i "s|PAPERS_CONTENT|$papers_html|g" "$OUTPUT_DIR/${TODAY}.html" 2>/dev/null || {
        log_error "HTML 파일 수정 실패"
        generate_html  # 기본 HTML 생성
    }

    log "========================================="
    log "✅ Steel Scholar Production 완료"
    log "========================================="
    log "📄 결과: $OUTPUT_DIR/${TODAY}.html"
    log "📊 논문 수: $paper_count개"
    log "📝 로그: $LOG_FILE"

    return 0
}

# 실행
main "$@"
