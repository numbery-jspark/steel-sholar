#!/bin/bash
# Steel Scholar - 실제 arXiv 검색 버전
# 1. ✅ arXiv API 실제 검색
# 2. ✅ 중복 필터링
# 3. ✅ HTML 생성

# ========== 설정 ==========
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_DIR="$(dirname "$SCRIPT_DIR")"
OUTPUT_DIR="/c/Users/Admin/Desktop/steel_scholar"
DATA_DIR="$PROJECT_DIR/data"
LOG_DIR="$PROJECT_DIR/logs"
TODAY=$(date +%Y-%m-%d)
LOG_FILE="$LOG_DIR/steel_scholar_${TODAY}.log"
HISTORY_FILE="$DATA_DIR/history.json"
TEMP_XML="$DATA_DIR/arxiv_response.xml"

mkdir -p "$OUTPUT_DIR" "$DATA_DIR" "$LOG_DIR"

# ========== 로깅 ==========
log() {
    echo "[$(date +'%H:%M:%S')] $1" | tee -a "$LOG_FILE"
}

# ========== 초기화 ==========
init_history() {
    if [ ! -f "$HISTORY_FILE" ]; then
        echo '[]' > "$HISTORY_FILE"
        log "📝 히스토리 파일 생성"
    fi
}

# ========== 중복 확인 ==========
is_new_paper() {
    local title=$1
    grep -F "\"$title\"" "$HISTORY_FILE" >/dev/null 2>&1
    [ $? -ne 0 ]
}

# ========== 히스토리 추가 ==========
add_to_history() {
    local title=$1
    local arxiv_id=$2
    echo "{\"title\":\"$title\",\"arxiv_id\":\"$arxiv_id\",\"date\":\"$TODAY\"}" >> "$HISTORY_FILE"
}

# ========== arXiv 실제 검색 ==========
fetch_arxiv_papers() {
    local keyword=$1
    local url="http://export.arxiv.org/api/query?search_query=all:${keyword// /+}&start=0&max_results=10&sortBy=submittedDate&sortOrder=descending"

    log "🔍 arXiv 검색: '$keyword'"

    curl -s "$url" > "$TEMP_XML" 2>/dev/null

    if [ ! -s "$TEMP_XML" ]; then
        log "❌ arXiv API 응답 없음"
        return 1
    fi

    return 0
}

# ========== XML 파싱 ==========
parse_papers() {
    local paper_count=0
    local papers_html=""

    # entry 태그 추출
    while IFS= read -r line; do
        if [[ "$line" =~ \<entry\> ]]; then
            entry_start=1
            entry_xml=""
        fi

        if [ "$entry_start" = "1" ]; then
            entry_xml="${entry_xml}${line}"$'\n'
        fi

        if [[ "$line" =~ \<\/entry\> ]]; then
            entry_start=0

            # 제목 추출
            title=$(echo "$entry_xml" | grep -oP '(?<=<title>)[^<]+' | head -1 | sed 's/^[[:space:]]*//;s/[[:space:]]*$//' | sed 's/arXiv://')
            [ -z "$title" ] && continue

            # arxiv_id 추출
            arxiv_id=$(echo "$entry_xml" | grep -oP 'arxiv.org/abs/\K[^"<]+' | head -1)
            [ -z "$arxiv_id" ] && continue

            # 저자 추출
            authors=$(echo "$entry_xml" | grep -oP '(?<=<name>)[^<]+' | head -2 | paste -sd ',' - | sed 's/,/ · /g')

            # 요약 추출
            summary=$(echo "$entry_xml" | grep -oP '(?<=<summary>)[^<]+' | sed 's/^[[:space:]]*//;s/[[:space:]]*$//' | head -c 400)

            # 발행일 추출
            published=$(echo "$entry_xml" | grep -oP '(?<=<published>)\d{4}-\d{2}-\d{2}' | head -1)

            # 신규 논문 확인
            if is_new_paper "$title"; then
                log "✅ 신규 논문 발견: ${title:0:60}..."
                add_to_history "$title" "$arxiv_id"

                # HTML 카드 생성
                papers_html="${papers_html}
            <div class=\"paper\">
                <div class=\"paper-num\">논문 $((paper_count + 1))</div>
                <div class=\"paper-title\">$title</div>
                <div class=\"paper-meta\">
                    <span class=\"meta-item\">🔬 저자: $authors</span>
                    <span class=\"meta-item\">📅 발행: $published</span>
                </div>
                <div class=\"section\">
                    <div class=\"section-title\">📋 논문 요약</div>
                    <div class=\"summary-text\">$summary</div>
                </div>
                <div class=\"paper-link\">
                    <a href=\"https://arxiv.org/abs/$arxiv_id\" target=\"_blank\">📄 arXiv에서 보기 ($arxiv_id)</a>
                </div>
            </div>"

                paper_count=$((paper_count + 1))
                [ "$paper_count" -ge 2 ] && break
            else
                log "⏭️  중복 논문: ${title:0:60}..."
            fi
        fi

    done < "$TEMP_XML"

    echo "$papers_html"
}

# ========== HTML 생성 ==========
generate_html() {
    local papers_html=$1
    local output_file="$OUTPUT_DIR/${TODAY}.html"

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
        .paper-title { color: #667eea; font-size: 18px; font-weight: 600; margin-bottom: 10px; word-break: break-word; }
        .paper-meta { font-size: 12px; color: #999; margin-bottom: 15px; }
        .meta-item { margin-right: 15px; display: inline-block; }
        .section { margin-bottom: 15px; }
        .section-title { font-weight: 600; color: #333; margin-bottom: 8px; font-size: 13px; }
        .summary-text { line-height: 1.6; color: #555; font-size: 14px; white-space: pre-wrap; }
        .paper-link { margin-top: 15px; padding-top: 15px; border-top: 1px solid #eee; }
        .paper-link a { color: #667eea; text-decoration: none; font-size: 13px; }
        .paper-link a:hover { text-decoration: underline; }
        .footer {
            text-align: center;
            margin-top: 40px;
            padding: 20px;
            color: #999;
            font-size: 12px;
        }
        .empty { text-align: center; color: #999; padding: 40px; }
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
            PAPERS_PLACEHOLDER
        </div>

        <div class="footer">
            <p>자동 생성됨 | Steel Scholar Daily Paper Summary</p>
            <p>arXiv 기반 논문 자동 분석</p>
        </div>
    </div>
</body>
</html>
HTMLEOF

    # 콘텐츠 삽입
    if [ -z "$papers_html" ]; then
        papers_html='<div class="empty">📭 오늘 새로운 논문이 없습니다.</div>'
    fi

    sed -i "s|TODAY_DATE|${TODAY}|g" "$output_file"
    sed -i "s|PAPERS_PLACEHOLDER|$papers_html|g" "$output_file"

    log "✅ HTML 파일 생성: $output_file"
    return 0
}

# ========== 메인 함수 ==========
main() {
    log "========================================="
    log "🚀 Steel Scholar 실제 검색 시작"
    log "========================================="

    init_history

    # arXiv 검색
    if fetch_arxiv_papers "steel wire heat treatment"; then
        papers_html=$(parse_papers)
        generate_html "$papers_html"
    else
        log "❌ 검색 실패"
        return 1
    fi

    log "========================================="
    log "✅ Steel Scholar 완료"
    log "========================================="
    log "📄 결과: $OUTPUT_DIR/${TODAY}.html"

    rm -f "$TEMP_XML"
    return 0
}

# 실행
main "$@"
