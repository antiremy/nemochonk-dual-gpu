#!/usr/bin/env python3
"""Measure the running server and write a hardware report you can share. usage: python3 report.py [--port 8080] [--out reports/NAME.json]

It measures one chat, four chats at the same time (the speed of each chat, never a total), reading long prompts and reading four prompts that arrive together.
The report holds speeds, short fingerprints of the test answers, and these hardware facts only: card names, memory, driver, power limit and PCIe link,
processor name, RAM size, CUDA and Linux version. No computer or user name, address, serial number, folder or chat text is read into it.
Takes 2 to 5 minutes. Close other programs that use the cards first."""
import argparse, hashlib, json, platform, random, re, statistics, subprocess, sys, time, urllib.request
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

ROOT = Path(__file__).resolve().parent
ALONE = ["Write a Python function that parses a CSV line with quoted fields, with a short docstring and three tests.",
         "Tell a short story about a lighthouse keeper who finds a letter in a bottle.",
         "A train leaves at 9:40 and travels 210 km at 84 km/h. When does it arrive? Explain every step.",
         "List ten differences between TCP and UDP, one sentence each."]
TOGETHER = ["Write a Python class for an LRU cache with get, put and delete, then explain each method.", "Explain how a B-tree index works in a database, with an example of inserts.",
            "Write a JavaScript function that merges overlapping intervals and test it.", "Describe the causes of the French Revolution and how they connect.",
            "Build a small HTML page with a dark themed pricing table using CSS grid.", "Solve: a tank fills in 6 hours and drains in 9. How long to fill with both open? Show steps.",
            "Write a SQL query for the top three customers per region and explain it.", "Write a Rust function that reads a file and counts words, with error handling.",
            "Plan a three day trip to Rome with times and costs.", "Find the bug: for i in range(len(a)): if a[i]==a[i+1]: a.pop(i). Explain and fix it.",
            "Write a canvas game in plain JavaScript where a ball bounces off a paddle.", "Compare REST and GraphQL for a mobile app and recommend one."]
WORDS = "river stone lamp orbit maple signal copper window garden pixel anchor velvet function return value table index query server client request response engine memory".split()
LENGTHS = (1300, 8000, 15500)  # words of the long prompts: about 1,500, 8,700 and 16,800 tokens
AT_ONCE = 1040  # words of each of the four prompts that arrive together: about 1,200 tokens
# The answers to ALONE on our computer (220 tokens, temperature 0, standard settings). Other card types may round differently and still be right.
OURS = ["afdd9099", "9aea638e", "9e642430", "4b95f561"]
STANDARD = {"kv": "q4_0", "tmax": 512, "favouring": 0}
# Our own labels, tokens per second. Each chat is judged by its own speed.
SCALE = {"writing": ((80, "Fast"), (40, "Good"), (20, "Usable"), (0, "Slow")), "reading": ((2000, "Fast"), (1000, "Good"), (500, "Usable"), (0, "Slow"))}


def rating(kind, speed):
    return next(label for least, label in SCALE[kind] if speed >= least)


def run(*command):
    try:
        return subprocess.run(command, capture_output=True, text=True, timeout=15).stdout.strip()
    except (OSError, subprocess.SubprocessError):
        return ""


def read(path):
    try:
        return Path(path).read_text()
    except OSError:
        return ""


def first(pattern, text):
    found = re.search(pattern, text)
    return found[1].strip() if found else None


def hardware():
    fields = "name,memory.total,driver_version,pcie.link.gen.max,pcie.link.width.current,power.limit"
    cards = []
    for line in run("nvidia-smi", f"--query-gpu={fields}", "--format=csv,noheader,nounits").splitlines():
        parts = [x.strip() for x in line.split(",")]
        if len(parts) == 6:
            cards.append(dict(zip(("name", "memory_mib", "driver", "pcie_generation", "pcie_lanes", "power_limit_w"), parts)))
    system = dict(re.findall(r'^(NAME|VERSION_ID)="?([^"\n]*)"?$', read("/etc/os-release"), re.M))
    ram = first(r"MemTotal:\s+(\d+)", read("/proc/meminfo"))
    nvcc = run("nvcc", "--version") or run("/usr/local/cuda/bin/nvcc", "--version")
    return {"cards": cards, "processor": first(r"model name\s*:\s*(.+)", read("/proc/cpuinfo")), "ram_gib": round(int(ram) / 1048576) if ram else None,
            "system": " ".join(filter(None, (system.get("NAME"), system.get("VERSION_ID")))), "kernel": first(r"^(\d+\.\d+)", platform.release()), "cuda": first(r"release ([\d.]+)", nvcc)}


def ask(port, text, tokens, **sampling):
    body = {"model": "nemochonk", "messages": [{"role": "user", "content": text}], "max_tokens": tokens, "stream": True, "stream_options": {"include_usage": True}, **sampling}
    request = urllib.request.Request(f"http://127.0.0.1:{port}/v1/chat/completions", json.dumps(body).encode(), {"Content-Type": "application/json"})
    start, begin, end, answer, usage = time.monotonic(), None, None, "", {}
    with urllib.request.urlopen(request, timeout=600) as reply:
        for line in reply:
            if not line.startswith(b"data: {"):
                continue
            data = json.loads(line[6:])
            if data.get("error"):
                raise RuntimeError(data["error"].get("message", "the server reported an error"))
            usage = data.get("usage") or usage
            for choice in data.get("choices") or []:
                delta = choice.get("delta") or {}
                piece = (delta.get("reasoning_content") or delta.get("reasoning") or "") + (delta.get("content") or "")
                if piece:
                    end = time.monotonic(); begin = begin or end; answer += piece
    made, prompt = usage.get("completion_tokens", 0), usage.get("prompt_tokens", 0)
    if not (begin and made and prompt):
        raise RuntimeError("an answer came back empty")
    return {"first_s": begin - start, "writing": made / max(1e-6, end - begin), "whole": made / max(1e-6, end - start), "reading": prompt / max(1e-6, begin - start),
            "prompt": prompt, "text": answer, "print": hashlib.sha256(answer.encode()).hexdigest()[:8]}


def long_prompt(words):
    """New random words every time, so that nothing comes from the server's stored chats. Three codes are hidden in it."""
    text, codes = [random.choice(WORDS) for _ in range(words)], [str(random.randint(10000, 99999)) for _ in range(3)]
    for code, (name, place) in zip(codes, (("RED", .08), ("GREEN", .5), ("BLUE", .93))):
        text.insert(int(place * words), f"\nThe {name} code is {code}.\n")
    return " ".join(text) + "\n\nWhat are the RED, GREEN and BLUE codes in the text above? Answer with the three numbers only.", codes


def measure(port):
    print("Warming up", flush=True)
    ask(port, "Say hi.", 8, temperature=0)
    alone = [ask(port, text, 220, temperature=0, min_p=0.005, top_p=1.0, seed=1) for text in ALONE]
    print("One chat: " + ", ".join(f"{r['writing']:.1f}" for r in alone) + " tokens per second", flush=True)
    with ThreadPoolExecutor(4) as pool:
        together = list(pool.map(lambda text: ask(port, text, 650, temperature=0.7, min_p=0.01, seed=11), TOGETHER))
    print("Four chats at once, each: " + ", ".join(f"{r['whole']:.1f}" for r in together) + " tokens per second", flush=True)
    long = []
    for words in LENGTHS:
        text, codes = long_prompt(words)
        got = ask(port, text, 260, temperature=0)
        long.append({"prompt_tokens": got["prompt"], "seconds": round(got["first_s"], 2), "tokens_per_second": round(got["reading"]), "codes_found_of_3": sum(c in got["text"] for c in codes)})
        print(f"Reading {got['prompt']} tokens: {got['reading']:.0f} tokens per second", flush=True)
    asked = [long_prompt(AT_ONCE) for _ in range(4)]
    with ThreadPoolExecutor(4) as pool:
        got = list(pool.map(lambda a: ask(port, a[0], 260, temperature=0), asked))
    four = {"prompt_tokens_each": round(statistics.mean(g["prompt"] for g in got)), "seconds_until_first_starts": round(min(g["first_s"] for g in got), 2),
            "seconds_until_last_starts": round(max(g["first_s"] for g in got), 2), "codes_found_of_12": sum(c in g["text"] for g, (_, codes) in zip(got, asked) for c in codes)}
    print(f"Four prompts of {four['prompt_tokens_each']} tokens at once: the last chat starts after {four['seconds_until_last_starts']} seconds", flush=True)
    return alone, together, long, four


def build(alone, together, long, at_once, settings, facts):
    one, four = (round(statistics.mean(speeds), 1) for speeds in ([r["writing"] for r in alone], [r["whole"] for r in together]))
    reading = long[-1]["tokens_per_second"]
    known = all(settings.get(k) == v for k, v in STANDARD.items())
    return {"report_version": 3, "date": time.strftime("%Y-%m-%d"), "patch": hashlib.sha256((ROOT / "patches/nemochonk-dual-gpu.patch").read_bytes()).hexdigest()[:16],
            "settings": settings, "hardware": facts,
            "one_chat": {"tokens_per_second": one, "rating": rating("writing", one), "each": [round(r["writing"], 1) for r in alone], "fingerprints": [r["print"] for r in alone],
                         "same_text_as_ours": sum(r["print"] == o for r, o in zip(alone, OURS)) if known else None},
            "four_chats_each": {"tokens_per_second": four, "rating": rating("writing", four), "each": [round(r["whole"], 1) for r in together]},
            "reading": {"tokens_per_second": reading, "rating": rating("reading", reading), "prompts": long, "four_at_once": at_once}}


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--port", type=int, default=8080)
    parser.add_argument("--out", type=Path)
    given = parser.parse_args()
    try:
        settings = json.loads((ROOT / "build/settings.json").read_text())
    except (OSError, ValueError):
        settings = {}
    try:
        results = measure(given.port)
    except (OSError, RuntimeError, ValueError) as error:
        sys.exit(f"The test on port {given.port} did not finish ({error}). Start the server with ./run.sh and wait until it is ready.")
    report = build(*results, settings, hardware())
    out = given.out or ROOT / "reports" / f"report-{time.strftime('%Y%m%d-%H%M')}.json"
    out.parent.mkdir(parents=True, exist_ok=True)
    out.write_text(json.dumps(report, indent=2) + "\n")
    print(f"\n{'':30}tokens per second   rating")
    for name, part in (("Writing, 1 chat", "one_chat"), ("Writing, each of 4 chats", "four_chats_each"), ("Reading the longest prompt", "reading")):
        print(f"{name:30}{report[part]['tokens_per_second']:>17}   {report[part]['rating']}")
    at_once = report["reading"]["four_at_once"]
    print(f"Four prompts at once: the last chat starts after {at_once['seconds_until_last_starts']} seconds")
    print(f"Hidden codes found: {sum(p['codes_found_of_3'] for p in report['reading']['prompts']) + at_once['codes_found_of_12']} of {3 * len(LENGTHS) + 12}")
    if report["one_chat"]["same_text_as_ours"] is not None:
        print(f"Same text as our computer: {report['one_chat']['same_text_as_ours']} of {len(OURS)}")
    print(f"Saved to {out.name}. Please open it and look before you share it.")


if __name__ == "__main__":
    main()
