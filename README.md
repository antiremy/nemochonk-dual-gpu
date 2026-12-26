# NemoChonk on two 12 GB graphics cards

Run a 95-billion-parameter model (Mistral 5 Nano 95B-A7B, "NemoChonk", 4-bit) on two RTX 3060 cards and 64 GB of RAM, with four chats at the same time.

This is a patch for the [Strata](https://github.com/Niko1221/Strata) engine, with scripts to build it, run it and report your own speeds.

## Speed

Measured on our computer on 25 December 2026. For writing, we count the speed of each chat, not the total of all chats.

| Writing | Each chat, tokens per second | Rating |
|---|---:|---|
| 1 chat | **75-93** | Good to Fast |
| 2 chats at once | **60-74** | Good |
| 4 chats at once | **34.7** on average | Usable |

| Reading a prompt | Tokens per second | Rating |
|---|---:|---|
| about 400 tokens | 424 | Slow |
| 1,500 tokens | 822 | Usable |
| 3,800 tokens | 1,665 | Good |
| 8,700 tokens | 1,710 | Good |
| 16,800 tokens (8.3 seconds) | **2,025** | Fast |

- **Starting a chat:** if the system prompt is already stored, a new chat starts in 0.28 seconds instead of 4.1.
- **Pauses:** while another chat read a very long prompt, a writing chat paused for 3.4 seconds at most.
- **Checks:** short test chats gave the same text as before our last change. The model found 15 of 15 codes hidden in prompts of up to about 16,800 tokens.

<details>
<summary>How we measured</summary>

- 1 and 2 chats: short prompts, 220 tokens per answer, always taking the likeliest word. Four prompts for 1 chat, two for 2 chats.
- 4 chats: 12 everyday prompts, four at a time, 650 tokens per answer, temperature 0.7. This includes the time to read the prompt.
- Reading: the length of the prompt divided by the time to the first word.
- Each number comes from one run on the live server, with the settings in [settings.sh](settings.sh).
</details>

**What limits the speed:** the model has thousands of parts called experts, and each word uses only a few of them. Most experts do not fit on two 12 GB cards. They are copied from RAM or worked out by the processor, so copying and RAM speed set the limit.

### What the ratings mean

These are our own labels, in tokens per second:

| | Fast | Good | Usable | Slow |
|---|---|---|---|---|
| Writing, each chat | 80 or more | 40-80 | 20-40 | under 20 |
| Reading a prompt | 2,000 or more | 1,000-2,000 | 500-1,000 | under 500 |

## Reported hardware

| Cards | Processor and RAM | Writing, 1 chat | Writing, each of 4 chats | Reading a long prompt |
|---|---|---|---|---|
| 2 × RTX 3060 12 GB (PCIe 4.0 x16 and PCIe 3.0 x4) | Intel Core i7-12700, 64 GB DDR4-3200 | 75-93, Good to Fast | 34.7, Usable | 2,025, Fast |

Our computer runs Linux with NVIDIA driver 595.112 and CUDA 13.1. To add yours, see [Report your hardware](#report-your-hardware).

## What you need

- Linux on a 64-bit Intel or AMD processor
- Two NVIDIA RTX 30 cards with 12 GB each. Other cards are untested.
- 64 GB of RAM, with about 50 GB free
- About 56 GB of disk space, on an SSD if you can
- The [CUDA Toolkit](https://developer.nvidia.com/cuda-downloads) 13.1 and these packages:

```bash
sudo apt install build-essential cmake ninja-build python3-venv curl patch
```

## Run it

```bash
git clone https://github.com/aryan0078/nemochonk-dual-gpu.git && cd nemochonk-dual-gpu
```

1. Build the engine. This takes 5 to 15 minutes:

   ```bash
   ./setup.sh
   ```

2. Download the model, about 54.5 GB. You can stop and continue. To use another drive, add a folder: `./download.sh /mnt/ssd/nemochonk`.

   ```bash
   ./download.sh
   ```

3. Start it. Loading takes about 40 seconds from our internal SSD, and minutes from a slower drive.

   ```bash
   ./run.sh
   ```

4. Open <http://127.0.0.1:8080> to chat, or use the OpenAI-style address `http://127.0.0.1:8080/v1` with the model name `nemochonk`.

The server has no password and only answers your own computer. Think before you change `HOST`.

All settings are in [settings.sh](settings.sh). You can change one for a single start, for example `CHATS=2 ./run.sh`.

## Report your hardware

With the server running and nothing else using the cards:

```bash
python3 report.py
```

It takes 2 to 5 minutes, shows your ratings and writes a file in `reports/`. The file holds speeds, short fingerprints of the test answers, the main settings, your cards, processor and RAM, and software versions. It does not hold your name, computer name, address, serial numbers, folders or chats. Open it and look before you share it.

To add your computer to the table, open a [hardware report](../../issues/new?template=hardware-report.yml) and paste the file. Slow results and failures are just as useful.

## What we changed

- **Chats run together.** Up to four chats share each step of the engine, so they no longer take turns. The model's weights are read once for all of them.
- **Longer chats.** Each chat can hold up to 262,144 tokens. To make room, the memory of a chat is stored in 4 bits.
- **The second card follows your chats.** Experts that your chats use often move to the second card, and the least used ones go back to RAM.
- **Both cards read prompts.** They work at the same time, and copies for the next part run while the current part is worked out.
- **Stored system prompts.** The state after a system prompt stays in RAM, so the next chat with the same one does not read it again.
- **Half of each expert on the first card.** Each expert is two matrices. On average only 12% of the second one was used in our count, so the first card keeps the first matrix and reads just the needed columns of the second from RAM. The 200 busiest experts stay whole.
- **Help from the processor.** Eight threads work out part of the experts that are not on a card, while the others are copied.
- **Two-step word scoring.** A rough 2-bit scan finds the possible words, and only those get exact scores. If too many are possible, all of them are scored exactly.

The model's weights and their 4-bit format are not changed. Changing `KV` or `TMAX` can change some words, because the sums are rounded differently.

## Fixes

**26 December 2026.** If you installed an earlier copy, run `git pull`, then `setup.sh` again.

- **Wrong words in a single chat.** When one chat was running alone at a normal temperature, the engine could pick a word from the wrong row of scores. Several chats at once, and temperature 0, were not affected.
- **Engine restart on long chats.** When a chat needed more card memory than was free, the engine stopped and all chats were lost. It now takes the memory back from idle chats first. If that is not enough, only that one chat gets an error or ends early.

## Limits

- Four busy chats are each much slower than one chat alone. A fifth chat waits for a free place.
- We tested prompts of up to about 16,800 tokens, not the full 262,144. Long chats take card memory away from the experts, so they are slower. If several very long chats do not fit on the card together, one waits.
- It cannot read pictures.
- `NCX_HALF` works only with this kind of 4-bit file (MXFP4 experts) and two cards.
- These are speed results only.
- We built this version with `setup.sh` from a clean Strata download, but have not run that build on the cards. The speeds come from our live server. Its engine has the same code plus one debugging log, which we removed here.

The patch also contains experiments that are off by default:

- `FAVOUR=1` slightly prefers experts already on a card. It can change answers, and we have not measured it with this version.
- `NCX_PREFETCH` copies experts early. It was slower for us in an older version.
- `NCX_DFLASH2` guesses words ahead with a separate model file. None of its guesses were right in our test, so do not use it yet.
- `NCX_HEAT_OUT` and `NCX_HEAT_IN` count which experts are used and place them by that count.
- `NEMO_TIME_SLOTS` is the older way, where chats take turns. It needs `CHATS=1`.

## Credits

[Strata](https://github.com/Niko1221/Strata) is by Niko1221 and contributors (MIT). We start from commit `64056e7d`, and nearly all of the engine is their work.

The patch also includes work from these Strata pull requests:

| Pull request | By | What it does |
|---|---|---|
| [11455](https://github.com/Niko1221/Strata/pull/11455) | ppkrol | loads split 4-bit files |
| [10604](https://github.com/Niko1221/Strata/pull/10604) | SvenMeyer | faster processor code |
| [11440](https://github.com/Niko1221/Strata/pull/11440) | SvenMeyer | fixes a hang in the expert pool |
| [11351](https://github.com/Niko1221/Strata/pull/11351) | dankfir | faster exchange between the two cards |
| [11343](https://github.com/Niko1221/Strata/pull/11343) | sankerXD | guessing words ahead with two cards |
| [11597](https://github.com/Niko1221/Strata/pull/11597) and [11598](https://github.com/Niko1221/Strata/pull/11598) | ShualYearot | faster prompt reading |
| [11038](https://github.com/Niko1221/Strata/pull/11038), changed for 4-bit chats | brandostrong | faster attention while reading |
| [11523](https://github.com/Niko1221/Strata/pull/11523) | alcantaraw | favouring (off by default) |
| [10662](https://github.com/Niko1221/Strata/pull/10662) | oberdfr | the DFlash-2 guesser (off by default) |

The model is by [Mistral](https://huggingface.co/mistralai/NemoChonk-Nano-95B-A7B-Preview). The [Unbound version](https://huggingface.co/nokeepai/Mistral-5-Nano-95B-A7B-Unbound-GGUF), changed to refuse less, is by nokeepai. It has its own licence, which `download.sh` saves beside it. No model files are in this repository.

This project is not connected to Strata, Mistral, NVIDIA or nokeepai. The code here is under the [MIT licence](LICENSE). Most of it was written with Claude Code.
