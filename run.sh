#!/usr/bin/env bash
# Start the server. It is ready when http://127.0.0.1:8080/health answers. Ctrl+C stops it.
# usage: ./run.sh                    all settings are in settings.sh
#        CHATS=2 PORT=9000 ./run.sh  change some of them for one start
#        FAVOUR=1 ./run.sh           slightly prefers experts already on a card, which can change answers (not measured with this version)
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")"; ROOT=$PWD
. ./settings.sh
D="${MODEL_DIR:-$(cat build/model-folder 2>/dev/null || echo "$ROOT/model")}"; F=$D/Mistral-5-Nano-95B-A7B-Unbound-MXFP4_MOE-00001-of-00002.gguf
[ -x bin/strata-nemochonk ] || { echo "Run ./setup.sh first."; exit 1; }
[ -f "$F" ] && [ -d "$D/tokenizer-serve" ] || { echo "The model is not in $D. Run ./download.sh, or set MODEL_DIR."; exit 1; }
FAVOUR="${FAVOUR:-0}"; [ "$FAVOUR" != 1 ] || export NCX_CACHE_BIAS="${NCX_CACHE_BIAS:-0.06}"
export CUDA_DEVICE_ORDER=PCI_BUS_ID CUDA_VISIBLE_DEVICES="${CUDA_VISIBLE_DEVICES:-0,1}"
unset GGML_CUDA_REGISTER_HOST
EYES=$D/mmproj-Q8_0.gguf; [ "$PICTURES" = 1 ] && [ "$CHATS" -gt 1 ] && [ -f "$EYES" ] || EYES=
if [ "$SAVE_CHATS_GB" != 0 ]; then export NCX_CONV_DIR="${SAVE_CHATS_DIR:-$ROOT/build/chats}" NCX_CONV_GB="$SAVE_CHATS_GB" NCX_CONV_KEEP_FREE_GB="$SAVE_KEEP_FREE_GB"; else unset NCX_CONV_DIR; fi
export SAVE_CHATS_GB
export STRATA_BATCH_DIR="${STRATA_BATCH_DIR:-$ROOT/build/batches}"   # files and answers of the Batch API
export ROOT D F EYES CHATS CTX KV TMAX RAM_GIB PREFIX_MIB CHAT_MIB CHAT_SLOTS CHAT_MIN_TOKENS EFFORT FAVOUR
python3 - <<'P'
import json, os
e = os.environ
args = ["--model", e["F"], "--ctx", e["CTX"], "--kv", e["KV"], "--peer-device", "1", "--peer-pool", "--ram-gib", e["RAM_GIB"], "--spec", "1", "--tmax", e["TMAX"],
        "--dmtp5", e["D"] + "/NemoChonk-Nano-95B-A7B-DMTP5.strata", *(["--parallel", e["CHATS"]] if int(e["CHATS"]) > 1 else []), *(["--eyes", e["EYES"]] if e["EYES"] else []), "--prefix-cache-mib", e["PREFIX_MIB"],
        "--conversation-cache-mib", e["CHAT_MIB"], "--conversation-cache-slots", e["CHAT_SLOTS"], "--conversation-cache-min-tokens", e["CHAT_MIN_TOKENS"]]
json.dump({"arch": "nemochonk", "exe": e["ROOT"] + "/bin/strata-nemochonk", "cwd": e["ROOT"], "model_name": "nemochonk", "log": e["ROOT"] + "/build/engine.log",
           "tokenizer": e["D"] + "/tokenizer-serve", "reasoning_effort": e["EFFORT"], "undeclared_tool_calls": "call", "args": args}, open("build/run.json", "w"), indent=1)
# what report.py may repeat: numbers only, no folders
json.dump({"chats": int(e["CHATS"]), "context": int(e["CTX"]), "kv": e["KV"], "tmax": int(e["TMAX"]), "ram_gib": float(e["RAM_GIB"]), "favouring": int(e["FAVOUR"]), "pictures": int(bool(e["EYES"])), "save_chats_gb": float(e["SAVE_CHATS_GB"]),
           **{k[4:].lower(): e[k] for k in ("NCX_HALF", "NCX_WHOLE", "NCX_W1_CPU", "NCX_W2_CPU", "NCX_FOLLOW", "NCX_HEAD2", "NCX_HEAD_RAM", "NCX_CORES", "NCX_W1_AHEAD", "NCX_RAM_HUGE", "NCX_EMB_FILE", "NCX_TOPK_PAR", "NCX_TOPK_NT", "NCX_IDX_TILE")}}, open("build/settings.json", "w"))
P
cd build/strata/terminal
exec "$ROOT/.venv/bin/python" serve/server.py --engine strata --config "$ROOT/build/run.json" --host "$HOST" --port "$PORT" --tokenizer "$D/tokenizer-serve" --no-api-key
