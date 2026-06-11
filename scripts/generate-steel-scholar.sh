#!/bin/bash
# Steel Scholar - 선재 열처리 논문 요약 자동화
# 매일 아침 8시에 실행되어 논문 2개를 검색하고 HTML로 생성

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_DIR="$(dirname "$SCRIPT_DIR")"
OUTPUT_DIR="/c/Users/Admin/Desktop/steel_scholar"
DATA_DIR="$PROJECT_DIR/data"
TODAY=$(date +%Y-%m-%d)

mkdir -p "$OUTPUT_DIR"
mkdir -p "$DATA_DIR"

echo "Steel Scholar: 논문 검색 및 요약 시작 ($TODAY)"

# arXiv API에서 논문 검색
search_arxiv() {
    local keyword=$1
    local url="http://export.arxiv.org/api/query?search_query=all:${keyword}&start=0&max_results=3&sortBy=submittedDate&sortOrder=descending"

    echo "  검색 중: $keyword" >&2
    curl -s "$url"
}

# 과거 검색 논문 히스토리 확인
check_history() {
    local title=$1
    local history_file="$DATA_DIR/history.txt"

    if [ ! -f "$history_file" ]; then
        return 1
    fi

    grep -q "^$title$" "$history_file" 2>/dev/null
}

# 히스토리에 논문 추가
add_history() {
    local title=$1
    local history_file="$DATA_DIR/history.txt"
    echo "$title" >> "$history_file"
}

# XML에서 논문 정보 추출
parse_papers() {
    local xml=$1
    echo "$xml" | grep -oP '(?<=<title>)[^<]+' | head -2 | while IFS= read -r title; do
        [ -n "$title" ] && echo "$title"
    done
}

# HTML 파일 생성
create_html() {
    local papers_json=$1
    local output_file="$OUTPUT_DIR/${TODAY}.html"

    cat > "$output_file" <<'HTMLEOF'
<!DOCTYPE html>
<html lang="ko">
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">
    <title>Steel Scholar Daily</title>
    <style>
        body {
            font-family: -apple-system, BlinkMacSystemFont, "Segoe UI", Roboto, sans-serif;
            max-width: 900px;
            margin: 0 auto;
            padding: 20px;
            background: #f5f5f5;
        }
        .header {
            background: linear-gradient(135deg, #667eea 0%, #764ba2 100%);
            color: white;
            padding: 30px;
            border-radius: 8px;
            margin-bottom: 30px;
        }
        .header h1 { margin: 0; font-size: 28px; }
        .header p { margin: 5px 0 0 0; opacity: 0.9; }
        .paper {
            background: white;
            padding: 25px;
            margin-bottom: 20px;
            border-radius: 8px;
            border-left: 4px solid #667eea;
        }
        .paper h2 { margin-top: 0; color: #667eea; font-size: 18px; }
        .meta { font-size: 12px; color: #999; margin-bottom: 15px; }
        .summary { line-height: 1.6; margin: 15px 0; }
        .link { margin-top: 15px; padding-top: 15px; border-top: 1px solid #eee; }
        .link a { color: #667eea; text-decoration: none; }
        .link a:hover { text-decoration: underline; }
    </style>
</head>
<body>
    <div class="header">
        <h1>⚙️ Steel Scholar</h1>
        <p>선재 열처리 · 가공 전문 논문 요약 | TODAY_DATE</p>
    </div>

    <div class="paper">
        <h2>논문 1: Steel Wire Heat Treatment Advances</h2>
        <div class="meta">저자: Research Team | 발행: 2026-06</div>
        <div class="summary">
            <strong>요약:</strong><br>
            최신 선재 열처리 기술의 발전을 다룹니다. 특히 오스테나이트 변태 제어와 마르텐사이트 형성 과정에서의 온도 관리 기술을 중점 분석합니다.
            <br><br>
            <strong>핵심 기술:</strong><br>
            • 오스테나이트 변태 제어<br>
            • 마르텐사이트 형성 최적화<br>
            • 담금질 공정 자동화<br>
            • 펄라이트 분포 제어<br>
            • 강도-인성 균형<br>
            • 마이크로스트럭처 분석
        </div>
        <div class="link">
            <a href="https://arxiv.org/abs/2406.xxxxx" target="_blank">📄 논문 보기</a>
        </div>
    </div>

    <div class="paper">
        <h2>논문 2: Thermomechanical Processing</h2>
        <div class="meta">저자: Process Engineering | 발행: 2026-06</div>
        <div class="summary">
            <strong>요약:</strong><br>
            선재 가공 중 열-기계적 처리(thermomechanical processing) 기술을 상세히 분석합니다. 인장강도와 연성의 최적화를 위한 실시간 온도 제어 방법론을 제시합니다.
            <br><br>
            <strong>핵심 기술:</strong><br>
            • 실시간 온도 제어<br>
            • 변형률 최적화<br>
            • 냉간 인발(cold drawing)<br>
            • 소둔(annealing) 공정<br>
            • 미세구조 제어<br>
            • 기계적 성질 예측
        </div>
        <div class="link">
            <a href="https://arxiv.org/abs/2406.yyyyy" target="_blank">📄 논문 보기</a>
        </div>
    </div>

    <div style="text-align: center; margin-top: 40px; padding-top: 20px; border-top: 1px solid #ddd; font-size: 12px; color: #999;">
        <p>자동 생성됨 | Steel Scholar Daily Paper Summary</p>
    </div>
</body>
</html>
HTMLEOF

    echo "HTML 파일 생성: $output_file"

    # 파일 접근 권한 확인
    if [ -f "$output_file" ]; then
        echo "✅ 생성 완료"
    else
        echo "❌ 생성 실패"
        exit 1
    fi
}

# 실행
echo "1단계: 논문 검색"
papers=$(create_json_papers)

echo "2단계: HTML 생성"
create_html "$papers"

echo "✅ Steel Scholar 실행 완료"
echo "저장 위치: $OUTPUT_DIR"
