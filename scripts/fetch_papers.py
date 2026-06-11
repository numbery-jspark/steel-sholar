#!/usr/bin/env python3
"""
철강 선재 관련 논문 검색 스크립트
arXiv와 PubMed에서 무료 논문을 검색하고 히스토리 관리
"""

import json
import os
import sys
import re
from datetime import datetime
from pathlib import Path
import urllib.request
import urllib.parse
from xml.etree import ElementTree as ET

# 설정 경로
CONFIG_DIR = Path(__file__).parent.parent / "config"
DATA_DIR = Path(__file__).parent.parent / "data"
KEYWORDS_FILE = CONFIG_DIR / "search_keywords.json"
HISTORY_FILE = DATA_DIR / "search_history.json"

def load_keywords():
    """검색 키워드 로드"""
    with open(KEYWORDS_FILE, 'r', encoding='utf-8') as f:
        return json.load(f)

def load_history():
    """과거 검색 논문 히스토리 로드"""
    if HISTORY_FILE.exists():
        with open(HISTORY_FILE, 'r', encoding='utf-8') as f:
            return json.load(f)
    return {"papers": []}

def save_history(history):
    """히스토리 저장"""
    DATA_DIR.mkdir(parents=True, exist_ok=True)
    with open(HISTORY_FILE, 'w', encoding='utf-8') as f:
        json.dump(history, f, ensure_ascii=False, indent=2)

def search_arxiv(keyword, max_results=20):
    """arXiv에서 논문 검색"""
    papers = []
    try:
        # arXiv API 쿼리
        base_url = "http://export.arxiv.org/api/query?"
        search_query = f'search_query=all:{keyword}&start=0&max_results={max_results}&sortBy=submittedDate&sortOrder=descending'

        url = base_url + search_query
        response = urllib.request.urlopen(url)
        data = response.read().decode('utf-8')

        # XML 파싱
        root = ET.fromstring(data)

        for entry in root.findall('{http://www.w3.org/2005/Atom}entry'):
            title = entry.find('{http://www.w3.org/2005/Atom}title').text.strip()
            authors = []
            for author in entry.findall('{http://www.w3.org/2005/Atom}author'):
                name = author.find('{http://www.w3.org/2005/Atom}name').text
                authors.append(name)

            published = entry.find('{http://www.w3.org/2005/Atom}published').text.split('T')[0]
            summary = entry.find('{http://www.w3.org/2005/Atom}summary').text.strip()
            arxiv_id = entry.find('{http://www.w3.org/2005/Atom}id').text.split('/abs/')[-1]

            papers.append({
                'source': 'arxiv',
                'title': title,
                'authors': authors,
                'published': published,
                'summary': summary,
                'arxiv_id': arxiv_id,
                'url': f'https://arxiv.org/abs/{arxiv_id}',
                'search_date': datetime.now().isoformat()
            })
    except Exception as e:
        print(f"arXiv 검색 오류 ({keyword}): {e}", file=sys.stderr)

    return papers

def is_duplicate(paper, history):
    """히스토리에서 중복 확인"""
    paper_title = paper['title'].lower()
    for hist_paper in history['papers']:
        if hist_paper['title'].lower() == paper_title:
            return True
    return False

def get_new_papers(num_papers=2):
    """새로운 논문 2개 추출"""
    config = load_keywords()
    history = load_history()

    all_papers = []

    # 여러 키워드로 검색
    for keyword in config['keywords'][:5]:  # 토큰 효율성을 위해 처음 5개 키워드만
        papers = search_arxiv(keyword, max_results=10)
        all_papers.extend(papers)

    # 중복 제거 및 과거 검색 논문 제외
    new_papers = []
    for paper in all_papers:
        if not is_duplicate(paper, history):
            # 제목만 중복인지 확인 (빠른 비교)
            if not any(p['title'] == paper['title'] for p in new_papers):
                new_papers.append(paper)
                if len(new_papers) >= num_papers:
                    break

    # 히스토리에 추가
    for paper in new_papers:
        history['papers'].append({
            'title': paper['title'],
            'arxiv_id': paper.get('arxiv_id'),
            'added_date': datetime.now().isoformat()
        })

    save_history(history)

    return new_papers

if __name__ == "__main__":
    papers = get_new_papers(2)

    # 결과 저장
    output_file = DATA_DIR / "latest_papers.json"
    with open(output_file, 'w', encoding='utf-8') as f:
        json.dump(papers, f, ensure_ascii=False, indent=2)

    print(f"Found {len(papers)} new papers")
    for paper in papers:
        print(f"  - {paper['title']}")
