#!/usr/bin/env python3
"""
Steel Scholar 메인 실행 스크립트
1. 논문 검색
2. Claude로 요약 생성
3. HTML 파일 생성
"""

import sys
import subprocess
from pathlib import Path
from datetime import datetime

SCRIPT_DIR = Path(__file__).parent

def run_step(script_name, description):
    """각 단계 실행"""
    script_path = SCRIPT_DIR / script_name
    print(f"\n[{datetime.now().strftime('%H:%M:%S')}] {description}...")

    try:
        result = subprocess.run(
            [sys.executable, str(script_path)],
            capture_output=True,
            text=True,
            timeout=60
        )

        print(result.stdout)
        if result.stderr:
            print(f"경고: {result.stderr}", file=sys.stderr)

        if result.returncode != 0:
            print(f"❌ {description} 실패 (코드: {result.returncode})", file=sys.stderr)
            return False

        print(f"✅ {description} 완료")
        return True

    except Exception as e:
        print(f"❌ {description} 오류: {e}", file=sys.stderr)
        return False

def main():
    """메인 함수"""
    print("="*50)
    print("Steel Scholar 실행 시작")
    print(f"시간: {datetime.now().strftime('%Y-%m-%d %H:%M:%S')}")
    print("="*50)

    # Step 1: 논문 검색
    if not run_step("fetch_papers.py", "Step 1: 논문 검색"):
        print("검색 실패 - 중단", file=sys.stderr)
        return 1

    # Step 2: 요약 생성 및 HTML 생성
    if not run_step("summarize_and_generate.py", "Step 2: 요약 생성 및 HTML 생성"):
        print("요약 생성 실패 - 중단", file=sys.stderr)
        return 1

    print("\n" + "="*50)
    print("✅ Steel Scholar 실행 완료")
    print(f"결과: C:\\Users\\Admin\\Desktop\\steel_scholar\\")
    print("="*50)

    return 0

if __name__ == "__main__":
    sys.exit(main())
