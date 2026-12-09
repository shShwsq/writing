#!/usr/bin/env bash
set -euo pipefail

ROOT=$(git rev-parse --show-toplevel)
cd "$ROOT"

SCRIPT="tools/crypt.py"
PLAIN="diary.docx"
ENC="${PLAIN}.enc"

# PATH 中的 python 可能是 Microsoft Store 的占位 stub（会静默失败），
# 逐个候选检查，选一个真正能 import cryptography 的解释器。
PY=""
while IFS= read -r cand; do
    if [ -n "$cand" ] && "$cand" -c "import cryptography" >/dev/null 2>&1; then
        PY="$cand"
        break
    fi
done < <(which -a python python3 2>/dev/null; which -a py 2>/dev/null)
if [ -z "$PY" ]; then
    echo "未找到可用的 Python（需安装 cryptography 模块）" >&2
    exit 1
fi

if [ ! -f "$PLAIN" ]; then
    echo "未找到 $PLAIN" >&2
    exit 1
fi

# 内容级判断：解密 ENC 与 PLAIN 逐字节比较，一致才跳过
TMP=$(mktemp)
trap 'rm -f "$TMP"' EXIT
if [ -f "$ENC" ] && "$PY" "$SCRIPT" dec "$ENC" "$TMP" && cmp -s "$PLAIN" "$TMP"; then
    echo "$PLAIN 无改动，跳过。"
    exit 0
fi

echo "加密 $PLAIN -> $ENC"
"$PY" "$SCRIPT" enc "$PLAIN" "$ENC"

git add -- "$ENC"

if git diff --cached --quiet -- "$ENC"; then
    echo "$ENC 内容无变化，无需提交。"
    exit 0
fi

git commit -m "$(date '+%Y-%m-%d %H:%M')" -- "$ENC"
echo "已提交 $ENC"