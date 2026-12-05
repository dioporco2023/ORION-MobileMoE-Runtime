#!/usr/bin/env bash
set -euo pipefail
ROOT=$(cd "$(dirname "$0")" && pwd)
SIZE=${MOBILEMOE_SIZE:-s}
case "$SIZE" in s|m|l) ;; *) echo 'MOBILEMOE_SIZE deve essere s, m o l' >&2; exit 2;; esac
MODEL="$ROOT/models/mobilemoe-$SIZE-pte"
[[ -x "$ROOT/llama_main" ]] || { echo 'Runner mancante/non eseguibile' >&2; exit 1; }
for f in model.pte tokenizer.json tokenizer_config.json special_tokens_map.json; do
  [[ -s "$MODEL/$f" ]] || { echo "File mancante: $MODEL/$f" >&2; exit 1; }
done
QUESTION=${*:-'Quanto fa 125 moltiplicato per 37? Rispondi in italiano.'}
PROMPT=$(mktemp "$ROOT/prompt.XXXXXX")
trap 'rm -f "$PROMPT"' EXIT
printf '<|begin_of_text|><|header_start|>user<|header_end|>\n\n%s<|eot|><|header_start|>assistant<|header_end|>\n\n' "$QUESTION" > "$PROMPT"
unset LD_PRELOAD VK_ICD_FILENAMES VK_DRIVER_FILES
export LD_LIBRARY_PATH="$ROOT"
cd "$MODEL"
"$ROOT/llama_main" --model_path model.pte --tokenizer_path . --prompt_file "$PROMPT" --temperature 0 --max_new_tokens "${MAX_NEW_TOKENS:-128}" --cpu_threads "${CPU_THREADS:-4}"
