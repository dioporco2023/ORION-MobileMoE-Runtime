#!/usr/bin/env bash
set -euo pipefail
ROOT=$(cd "$(dirname "$0")" && pwd)
SIZE=${1:-s}
case "$SIZE" in s|m|l) ;; *) echo 'Usare s, m o l' >&2; exit 2;; esac
UPPER=$(printf '%s' "$SIZE" | tr '[:lower:]' '[:upper:]')
REPO="facebook/MobileMoE-$UPPER-PTE"
FOLDER="mobilemoe-$SIZE-pte"
DEST="$ROOT/models/$FOLDER"
echo "Accetta prima la licenza su https://huggingface.co/$REPO"
if [[ -z ${HF_TOKEN:-} ]]; then
  read -rsp 'Token Hugging Face (sola lettura): ' HF_TOKEN; echo
fi
[[ -n "$HF_TOKEN" ]] || exit 1
mkdir -p "$DEST"
for f in tokenizer.json tokenizer_config.json special_tokens_map.json model.pte; do
  if [[ -s "$DEST/$f" ]]; then echo "Presente: $f"; continue; fi
  printf 'header = "Authorization: Bearer %s"\n' "$HF_TOKEN" | curl --config - --fail --location --retry 3 --continue-at - --output "$DEST/$f.part" "https://huggingface.co/$REPO/resolve/main/$FOLDER/$f"
  mv "$DEST/$f.part" "$DEST/$f"
done
unset HF_TOKEN
if [[ "$SIZE" == s ]]; then
  echo "65bb4ba7986b92baa4d49b04ae69be684a41368f1fde34a0fc5105ed61b534fa  $DEST/model.pte" | sha256sum -c -
fi
ls -lh "$DEST"
