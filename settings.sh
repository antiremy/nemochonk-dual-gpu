# Settings behind the published speeds. Change them here, or set the same name in front of ./run.sh.
CHATS="${CHATS:-4}"           # chats that run at the same time, together in shared steps. One more waits for a free place.
CTX="${CTX:-262144}"          # longest chat, in tokens. Card memory is taken only as a chat grows.
KV="${KV:-q4_0}"              # how the memory of a chat is stored on the card: q4_0 (small) or q8_0 (twice the size, finer)
TMAX="${TMAX:-512}"           # size of one working piece of a prompt: bigger leaves less room for experts
RAM_GIB="${RAM_GIB:-36}"      # RAM set aside for experts
PREFIX_MIB="${PREFIX_MIB:-2048}"     # RAM for stored system prompts
CHAT_MIB="${CHAT_MIB:-4096}"         # RAM for chats that are not running, so they can go on without being read again
CHAT_SLOTS="${CHAT_SLOTS:-64}"       # how many of those chats
CHAT_MIN_TOKENS="${CHAT_MIN_TOKENS:-16}"
SAVE_CHATS_GB="${SAVE_CHATS_GB:-0}"    # more than 0: chats not used for 2 minutes move from RAM to the disk, up to this many GB, and CHAT_MIB is capped at 1024.
                                       # They come back exactly, also after a restart. The files are NOT encrypted (only your user can read them). See the README.
SAVE_CHATS_DIR="${SAVE_CHATS_DIR:-}"   # where: build/chats when empty. Use an internal SSD.
SAVE_KEEP_FREE_GB="${SAVE_KEEP_FREE_GB:-30}"  # never fill the disk further than this
PICTURES="${PICTURES:-1}"          # read pictures, if download.sh got the picture file. Needs CHATS=2 or more. 0 leaves them out.
PORT="${PORT:-8080}"
HOST="${HOST:-127.0.0.1}"     # this computer only. There is no password, so think before opening it to a network.
EFFORT="${EFFORT:-high}"      # thinking when a request does not say: low, high or max

export NCX_PEER_POOL_DIRECT="${NCX_PEER_POOL_DIRECT:-1}"      # both cards serve experts
export NCX_PEER_SHRUNK_MTP="${NCX_PEER_SHRUNK_MTP:-1}"
export NCX_SPEC_SAMPLED="${NCX_SPEC_SAMPLED:-1}"              # guess words ahead also when temperature is above 0
export NCX_PEER_OVERLAP="${NCX_PEER_OVERLAP:-1}"              # the cards work at the same time
export NCX_PEER_GDP="${NCX_PEER_GDP:-1}"                      # the second card does part of the recurrent layers
export NCX_K_HOST="${NCX_K_HOST:-1}"
export NCX_HEAD2="${NCX_HEAD2:-1}"                            # rough scan first, exact word scores second
export NCX_HALF="${NCX_HALF:-1}"                              # half of each expert on the first card, the rest read from RAM
export NCX_WHOLE="${NCX_WHOLE:-200}"                          # the busiest experts that stay whole on the first card
export NCX_W1_CPU="${NCX_W1_CPU:-8}"                          # processor threads that help with experts that are not on a card
export NCX_W2_CPU="${NCX_W2_CPU:-8}"                          # processor threads for the second halves that are in RAM. They must give the same bits as the card, or this turns itself off.
export NCX_CORES="${NCX_CORES:-1}"                            # processors with fast and slow cores: each helper thread gets a fast core of its own
export NCX_W1_AHEAD="${NCX_W1_AHEAD:-3072}"                   # bytes the processor reads ahead in an expert
export NCX_RAM_HUGE="${NCX_RAM_HUGE:-1}"                      # the experts' RAM in 2 MB pages where the system can give them
export NCX_EMB_FILE="${NCX_EMB_FILE:-1}"                      # the word table is read from the model file: 0.8 GiB less RAM
export NCX_HEAD_RAM="${NCX_HEAD_RAM:-1}"                      # the exact word matrix stays in RAM, so more experts fit on the first card
export NCX_FOLLOW="${NCX_FOLLOW:-12}"                         # the second card's experts follow the chats, up to 12 swaps at a time
export NCX_TOPK_PAR="${NCX_TOPK_PAR:-1}"                      # long chats: the search for the 2,048 earlier places to look at runs in parallel while writing. Same result, less time. 0 = the older way
export NCX_TOPK_NT="${NCX_TOPK_NT:-1024}"                     # the same search while reading: threads per row (0 = the older way)
export NCX_IDX_TILE="${NCX_IDX_TILE:-32}"                     # rows that are scored together for that search
export NCX_POOL_HYST="${NCX_POOL_HYST:-0}"                    # long chats: after a growing chat borrows VRAM from the experts, wait until this many MB more are free before the experts are mapped back. 0 = back at once, the older way. 512 is worth a try when long chats go in bursts of the same experts.
export NCX_W_E_CORES="${NCX_W_E_CORES:-0}"                    # processors with fast and slow cores: this many helpers on the slow cores multiply the second halves that are in RAM (with NCX_W2_CPU). 0 = off.
export NCX_NO_GRAPH="${NCX_NO_GRAPH:-0}"                      # 1: the engine works without the captured graphs (both cards), and the second card also without the mailbox. To tell a graph freeze from a broken mailbox. 0 = graphs on.
export NCX_PEER_PRECOMBINE="${NCX_PEER_PRECOMBINE:-0}"        # 1: the second card adds up its own expert rows and sends one row back per word instead of one per expert: up to a tenth of the traffic over its bus. The rows are then summed in another order, so a very close tie can pick a different word. 0 = off, the bit-exact way.
export NCX_MTP_HOT_EXPERTS="${NCX_MTP_HOT_EXPERTS:-512}" NCX_MTP_TOPK="${NCX_MTP_TOPK:-10}"
export NEMO_TIME_SLOTS="${NEMO_TIME_SLOTS:-0}"                # the older way, chats taking turns. Only for CHATS=1.
