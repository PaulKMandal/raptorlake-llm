#!/usr/bin/env python3
"""Fetches the texts of the final tests into ~/llm-work/heldout. They were never used for choosing settings.

prose  Herman Melville, Moby Dick, from chapter 1 (Project Gutenberg 2701, public domain in the USA)
code   ggml/src/ggml-cpu/ggml-cpu.c of llama.cpp at the pinned commit (MIT)
chat   English messages of the validation split of OpenAssistant/oasst1, in file order (Apache 2.0)
"""
import hashlib, json, os, urllib.request
OUT = os.path.expanduser("~/llm-work/heldout")
COMMIT = "5f73971935fcf0c8a5fbd422d6423b9213c26948"


def get(url):
    return urllib.request.urlopen(urllib.request.Request(url, headers={"User-Agent": "curl/8"}), timeout=60).read().decode()


def save(name, text, short, long):
    os.makedirs(OUT, exist_ok=True)
    for kind, size in (("short", short), ("long", long)):
        t = text[:size]
        t = t[:t.rfind("\n") + 1]
        with open(f"{OUT}/{name}-{kind}.txt", "w") as f:
            f.write(t)
        print(name, kind, len(t), hashlib.sha256(t.encode()).hexdigest()[:16])


if __name__ == "__main__":
    t = get("https://www.gutenberg.org/cache/epub/2701/pg2701.txt").replace("\r", "")
    save("prose", t[t.rfind("CHAPTER 1. Loomings"):], 8600, 100000)
    save("code", get(f"https://raw.githubusercontent.com/ggml-org/llama.cpp/{COMMIT}/ggml/src/ggml-cpu/ggml-cpu.c"), 6500, 72000)
    chat = ""
    for o in range(0, 400, 100):
        for r in json.loads(get("https://datasets-server.huggingface.co/rows?dataset=OpenAssistant%2Foasst1&config=default"
                                f"&split=validation&offset={o}&length=100"))["rows"]:
            r = r["row"]
            if r["lang"] == "en" and not r["deleted"]:
                chat += ("User: " if r["role"] == "prompter" else "Assistant: ") + r["text"].strip() + "\n\n"
    save("chat", chat, 9000, 105000)
