#!/usr/bin/env python3
"""
Claude API를 사용해 논문 요약 생성 및 HTML 파일 생성
"""

import json
import os
import sys
from pathlib import Path
from datetime import datetime
import anthropic

# 설정 경로
SCRIPT_DIR = Path(__file__).parent
DATA_DIR = SCRIPT_DIR.parent / "data"
OUTPUT_DIR = Path("C:\\Users\\Admin\\Desktop\\steel_scholar")

def load_papers():
    """latest_papers.json에서 논문 정보 로드"""
    papers_file = DATA_DIR / "latest_papers.json"
    if papers_file.exists():
        with open(papers_file, 'r', encoding='utf-8') as f:
            return json.load(f)
    return []

def summarize_paper(paper):
    """Claude API로 논문 요약 생성"""
    client = anthropic.Anthropic()

    # 프롬프트 작성
    prompt = f"""다음 논문의 요약을 작성해주세요.

제목: {paper['title']}
저자: {', '.join(paper.get('authors', [])[:3])}
발행일: {paper.get('published', 'Unknown')}
요약: {paper.get('summary', '')[:1000]}

요청 사항:
1. 한글로 간단하게 (3-4줄)
2. 핵심 기술 또는 키워드 5-7개를 나열
3. 실용적 적용 가능성 언급

형식:
## 요약
[요약 내용]

## 핵심 기술
- [기술1]
- [기술2]
...

## 실용성
[한두 문장]"""

    message = client.messages.create(
        model="claude-opus-4-8",
        max_tokens=500,
        messages=[
            {"role": "user", "content": prompt}
        ]
    )

    return message.content[0].text

def generate_html(papers):
    """논문 정보를 HTML 파일로 생성"""
    today = datetime.now().strftime("%Y-%m-%d")

    html_content = f"""<!DOCTYPE html>
<html lang="ko">
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">
    <title>Steel Scholar - {today}</title>
    <style>
        body {{
            font-family: 'Segoe UI', Tahoma, Geneva, Verdana, sans-serif;
            max-width: 900px;
            margin: 0 auto;
            padding: 20px;
            background: #f5f5f5;
            color: #333;
        }}
        .header {{
            background: linear-gradient(135deg, #667eea 0%, #764ba2 100%);
            color: white;
            padding: 30px;
            border-radius: 8px;
            margin-bottom: 30px;
        }}
        .header h1 {{
            margin: 0;
            font-size: 28px;
        }}
        .header p {{
            margin: 5px 0 0 0;
            opacity: 0.9;
        }}
        .paper {{
            background: white;
            padding: 25px;
            margin-bottom: 20px;
            border-radius: 8px;
            border-left: 4px solid #667eea;
            box-shadow: 0 2px 4px rgba(0,0,0,0.1);
        }}
        .paper h2 {{
            margin-top: 0;
            color: #667eea;
            font-size: 18px;
        }}
        .paper-meta {{
            font-size: 12px;
            color: #999;
            margin-bottom: 15px;
        }}
        .summary {{
            margin: 15px 0;
            line-height: 1.6;
        }}
        .keywords {{
            display: flex;
            flex-wrap: wrap;
            gap: 8px;
            margin: 15px 0;
        }}
        .tag {{
            background: #f0f0f0;
            padding: 5px 10px;
            border-radius: 4px;
            font-size: 12px;
            color: #666;
        }}
        .source-link {{
            margin-top: 15px;
            padding-top: 15px;
            border-top: 1px solid #eee;
        }}
        .source-link a {{
            color: #667eea;
            text-decoration: none;
        }}
        .source-link a:hover {{
            text-decoration: underline;
        }}
        .footer {{
            text-align: center;
            margin-top: 40px;
            padding-top: 20px;
            border-top: 1px solid #ddd;
            font-size: 12px;
            color: #999;
        }}
    </style>
</head>
<body>
    <div class="header">
        <h1>⚙️ Steel Scholar</h1>
        <p>선재 열처리 · 가공 전문 논문 요약 | {today}</p>
    </div>
"""

    for idx, paper in enumerate(papers, 1):
        summary_text = paper.get('summary_generated', '요약 생성 중...')

        # 소스 링크
        source_url = paper.get('url', '#')
        source_title = f"arXiv: {paper.get('arxiv_id', 'Unknown')}" if paper.get('arxiv_id') else "출처"

        html_content += f"""
    <div class="paper">
        <h2>논문 {idx}</h2>
        <div class="paper-meta">
            <strong>{paper.get('title', 'Unknown')}</strong><br>
            저자: {', '.join(paper.get('authors', [])[:2])} | 발행: {paper.get('published', 'Unknown')}
        </div>

        <div class="summary">
{summary_text}
        </div>

        <div class="source-link">
            <a href="{source_url}" target="_blank">📄 전문 보기 ({source_title})</a>
        </div>
    </div>
"""

    html_content += """
    <div class="footer">
        <p>자동 생성됨 | Steel Scholar Daily Paper Summary</p>
    </div>
</body>
</html>"""

    # 파일 저장
    OUTPUT_DIR.mkdir(parents=True, exist_ok=True)
    output_file = OUTPUT_DIR / f"{today}.html"

    with open(output_file, 'w', encoding='utf-8') as f:
        f.write(html_content)

    print(f"HTML 파일 생성: {output_file}")
    return output_file

def main():
    """메인 함수"""
    # 논문 로드
    papers = load_papers()

    if not papers:
        print("로드할 논문이 없습니다.", file=sys.stderr)
        return

    print(f"총 {len(papers)}개 논문 처리 중...")

    # 각 논문에 대해 요약 생성
    for paper in papers:
        try:
            print(f"요약 생성 중: {paper['title'][:50]}...")
            summary = summarize_paper(paper)
            paper['summary_generated'] = summary
        except Exception as e:
            print(f"요약 생성 오류: {e}", file=sys.stderr)
            paper['summary_generated'] = f"<div style='color: #999;'>요약 생성 실패</div>"

    # HTML 생성
    generate_html(papers)

if __name__ == "__main__":
    main()
