#!/bin/bash
# =============================================================================
# DeepL グロッサリー登録スクリプト
# PDF Spec ISO 32000-2 EN→JA 用語集を DeepL API に登録する
# =============================================================================

set -euo pipefail

# --- 設定 ---
GLOSSARY_NAME="PDF Spec ISO32000-2 EN-JA"
SOURCE_LANG="en"
TARGET_LANG="ja"
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
TSV_FILE="${SCRIPT_DIR}/../references/pdf-spec-glossary-en-ja.tsv"

# --- API キー確認 ---
if [ -z "${DEEPL_API_KEY:-}" ]; then
  echo "ERROR: DEEPL_API_KEY が設定されていません"
  echo ""
  echo "以下で取得・設定してください:"
  echo "  https://www.deepl.com/your-account/keys"
  echo ""
  echo "  export DEEPL_API_KEY=\"your-key-here\""
  exit 1
fi

# --- TSV ファイル確認 ---
if [ ! -f "$TSV_FILE" ]; then
  echo "ERROR: グロッサリーファイルが見つかりません: $TSV_FILE"
  exit 1
fi

# --- エンドポイント判定（Free / Pro） ---
if [[ "$DEEPL_API_KEY" == *":fx" ]]; then
  ENDPOINT="https://api-free.deepl.com"
  echo "DeepL Free API を使用します"
else
  ENDPOINT="https://api.deepl.com"
  echo "DeepL Pro API を使用します"
fi

# --- TSV を JSON 用にエスケープ ---
ENTRIES=$(awk '{printf "%s\\n", $0}' "$TSV_FILE" | sed 's/\t/\\t/g' | tr -d '\n' | sed 's/\\n$//')

ENTRY_COUNT=$(wc -l < "$TSV_FILE" | tr -d ' ')
echo "登録する用語数: ${ENTRY_COUNT}"
echo "グロッサリー名: ${GLOSSARY_NAME}"
echo ""

# --- API 呼び出し ---
RESPONSE=$(curl -s -w "\n%{http_code}" "${ENDPOINT}/v3/glossaries" \
  -H "Authorization: DeepL-Auth-Key ${DEEPL_API_KEY}" \
  -H "Content-Type: application/json" \
  -d "{
    \"name\": \"${GLOSSARY_NAME}\",
    \"source_lang\": \"${SOURCE_LANG}\",
    \"target_lang\": \"${TARGET_LANG}\",
    \"entries_format\": \"tsv\",
    \"entries\": \"${ENTRIES}\"
  }")

HTTP_CODE=$(echo "$RESPONSE" | tail -1)
BODY=$(echo "$RESPONSE" | sed '$d')

if [ "$HTTP_CODE" -ge 200 ] && [ "$HTTP_CODE" -lt 300 ]; then
  GLOSSARY_ID=$(echo "$BODY" | grep -o '"glossary_id":"[^"]*"' | cut -d'"' -f4)
  echo "登録成功!"
  echo ""
  echo "glossary_id: ${GLOSSARY_ID}"
  echo ""
  echo "--- 使い方 ---"
  echo ""
  echo "DeepL MCP (translate-text) での利用:"
  echo "  glossaryId: \"${GLOSSARY_ID}\""
  echo "  sourceLangCode: \"en\"  ← グロッサリー使用時は必須"
  echo "  targetLangCode: \"ja\""
else
  echo "ERROR: API呼び出し失敗 (HTTP ${HTTP_CODE})"
  echo "$BODY"
  exit 1
fi
