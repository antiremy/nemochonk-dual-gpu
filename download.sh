#!/usr/bin/env bash
# Get the model (about 56.3 GB) from its own pages on Hugging Face and check every file. Run it again to continue a stopped download.
# usage: ./download.sh [FOLDER]     default: ./model
#        PICTURES=0 ./download.sh   without the picture file (1.8 GB)
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")"
D="${1:-model}"; mkdir -p "$D/tokenizer"; D=$(cd "$D" && pwd)
[ -x .venv/bin/python ] || { echo "Run ./setup.sh first."; exit 1; }
U=nokeepai/Mistral-5-Nano-95B-A7B-Unbound-GGUF/resolve/b41572653d8f24d80f784654b3eb7c1d63f13447
S=strata-engine/NemoChonk-Nano-95B-A7B-Preview-Strata/resolve/d0bfcb0caf0f74feb6537c84bc82a1efff98fb36
cat <<'T'
The model is made by Mistral, with changes by nokeepai (Unbound: fewer refusals), and has its own licence.
It is saved as LICENSE.md beside the model. Please read it, above all if you run a paid service.
T
free=$(df -Pk "$D" | awk 'NR==2{print int($4/1048576)}'); have=$(du -sk "$D" | awk '{print int($1/1048576)}')
[ $((free + have)) -ge 56 ] || { echo "Not enough space: about 57 GB is needed and $free GB is free."; exit 1; }
get() {   # SHA256 ADDRESS FILE
  local f="$D/$3"
  if [ -f "$f" ]; then echo "$1  $f" | sha256sum -c --quiet 2>/dev/null && { echo "have $3"; return; }; echo "$3 does not match, getting it again"; rm -f "$f"; fi
  echo "getting $3"
  curl -fL --retry 5 --retry-delay 5 -C - "https://huggingface.co/$2" -o "$f.part"
  echo "$1  $f.part" | sha256sum -c --quiet || { echo "$3 is damaged. Delete $f.part and run this again."; exit 1; }
  mv "$f.part" "$f"
}
get 4d32df25ef251fcbca72b6e341b0c5c8980a70c2ab406fd127500b7b6862975d $U/LICENSE.md LICENSE.md
get e4e23e1b23855c04f60e1b70371cf91e6d1f925e7e720b816a5df4ec5bcbf093 $S/tokenizer/chat_template.jinja tokenizer/chat_template.jinja
get 3fd9a94bfee93cfed66adb442b2913a5d5e63e38f86b3abd17476aa395ce4ef6 $S/tokenizer/config.json tokenizer/config.json
get cb53cc295b30798eca63e152db641fd89ef51bc06908fb1d99327d1a90998906 $S/tokenizer/generation_config.json tokenizer/generation_config.json
get 71eac6d54e6636845b090254b840e7950992e0be5ff4a0fe0ef5e8fa03b4a297 $S/tokenizer/params.json tokenizer/params.json
get 68d5667bc45bbb31d39b02bd73f6a566e16876c082246c10c9dda89b66da125e $S/tokenizer/preprocessor_config.json tokenizer/preprocessor_config.json
get 2d171e0b4de9e8064a80bd6a4e3b50e419d32dff0bc2b1a84581bfda941e9347 $S/tokenizer/tokenizer_config.json tokenizer/tokenizer_config.json
get 27aeaa4a09f008272de4fb4636d39e11822ac0fe6b6c7431344a191d8f1bb70c $S/tokenizer/tekken.json tokenizer/tekken.json
get d1a79d6979bfe8037c6ef5cb42812ce9e0740261cdcdcd3e42e6e0d7d81547e3 $S/tokenizer/tokenizer.json tokenizer/tokenizer.json
get af6e03223b72cf7533fee38bd378751f35c94bb081b6051ea75d68ab227aa86a $S/NemoChonk-Nano-95B-A7B-DMTP5.strata NemoChonk-Nano-95B-A7B-DMTP5.strata
F=Mistral-5-Nano-95B-A7B-Unbound-MXFP4_MOE
get a96f671058ef1a6462d437e53af79ae533b533c56951ad5770ca4b5972a9ce5f $U/MXFP4_MOE/$F-00002-of-00002.gguf $F-00002-of-00002.gguf
get 243ee5564984fe8f8b66a6fa79baf5f209e72517885edc33f77e031a6e1c9772 $U/MXFP4_MOE/$F-00001-of-00002.gguf $F-00001-of-00002.gguf
[ "${PICTURES:-1}" = 0 ] || get dcb9a002164514fb6e3e6107a69800b0f68c95213c21d59fbfa0f5281a00a695 $U/mmproj-Q8_0.gguf mmproj-Q8_0.gguf
.venv/bin/python build/strata/terminal/tools/nemochonk_tokenizer.py --dir "$D/tokenizer" --out "$D/tokenizer-serve" > build/tokenizer.log 2>&1 || { tail -5 build/tokenizer.log; exit 1; }
echo "$D" > build/model-folder
echo "Done. Next: ./run.sh"
