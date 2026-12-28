#!/usr/bin/env python3
"""
100-Case Intent Alignment Evaluation Benchmark for Tunnel.

Supports:
  - Swift on-device classifier benchmark (executes actual IntentClassifierService.evaluateLocally)
  - Optional live LLM benchmark (--live-key $GEMINI_API_KEY / $GROQ_API_KEY / $OPENAI_API_KEY)

Usage:
  python3 evals/run_intent_eval.py
  python3 evals/run_intent_eval.py --live-key "$TUNNEL_LLM_API_KEY"
"""

import argparse
import json
import math
import os
import ssl
import subprocess
import tempfile
import time
import urllib.error
import urllib.request


ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
DATASET_PATH = os.path.join(ROOT, "evals", "intent_benchmark_100.json")
CLASSIFIER_SWIFT_PATH = os.path.join(
    ROOT, "TunnelKit", "Sources", "TunnelKit", "AI", "IntentClassifierService.swift"
)


def percentile(values, p):
    if not values:
        return 0.0
    ordered = sorted(values)
    idx = min(len(ordered) - 1, max(0, math.ceil((p / 100.0) * len(ordered)) - 1))
    return ordered[idx]


def run_swift_local_eval(cases):
    """Compiles and executes the real Swift IntentClassifierService.evaluateLocally across all 100 cases."""
    swift_source = open(CLASSIFIER_SWIFT_PATH, "r", encoding="utf-8").read()
    # Stub AppSecrets so the single-file Swift driver runs standalone cleanly
    driver = f"""
import Foundation

enum AppSecrets {{
    static var llmAPIKey: String? {{ nil }}
}}

{swift_source}

struct CaseInput: Decodable {{
    let id: Int
    let intent: String
    let title: String
    let channel: String
    let expected_aligned: Bool
}}

struct CaseOutput: Encodable {{
    let id: Int
    let expected: Bool
    let predicted: Bool
    let latency_ms: Double
    let reason: String
}}

let data = try Data(contentsOf: URL(fileURLWithPath: "{DATASET_PATH}"))
let items = try JSONDecoder().decode([CaseInput].self, from: data)
var outputs: [CaseOutput] = []

for item in items {{
    let start = CFAbsoluteTimeGetCurrent()
    let req = IntentClassificationRequest(
        declaredIntent: item.intent,
        pageURL: "https://m.youtube.com/watch?v=eval",
        pageTitle: item.title,
        channelOrAuthor: item.channel
    )
    let res = IntentClassifierService.evaluateLocally(req)
    let elapsed = (CFAbsoluteTimeGetCurrent() - start) * 1000.0
    outputs.append(CaseOutput(
        id: item.id,
        expected: item.expected_aligned,
        predicted: res.isAligned,
        latency_ms: elapsed,
        reason: res.shortReason
    ))
}}

let encoded = try JSONEncoder().encode(outputs)
print(String(data: encoded, encoding: .utf8)!)
"""
    with tempfile.NamedTemporaryFile(suffix=".swift", mode="w", delete=False, encoding="utf-8") as tmp:
        tmp.write(driver)
        tmp_path = tmp.name

    try:
        out = subprocess.check_output(["swift", tmp_path], text=True)
        return json.loads(out)
    finally:
        if os.path.exists(tmp_path):
            os.unlink(tmp_path)


def build_ssl_context():
    """Uses certifi or macOS system root CA bundle so Python.org installers verify TLS cleanly."""
    try:
        import certifi
        return ssl.create_default_context(cafile=certifi.where())
    except ImportError:
        pass

    for candidate in ("/etc/ssl/cert.pem", "/private/etc/ssl/cert.pem"):
        if os.path.exists(candidate):
            return ssl.create_default_context(cafile=candidate)

    return ssl.create_default_context()


def urlopen_with_retry(req, ssl_ctx, timeout=15):
    for attempt in range(4):
        try:
            with urllib.request.urlopen(req, timeout=timeout, context=ssl_ctx) as resp:
                return json.loads(resp.read().decode("utf-8"))
        except urllib.error.HTTPError as err:
            if err.code == 429 and attempt < 3:
                retry_after = float(err.headers.get("Retry-After", 3.0))
                time.sleep(min(retry_after, 12.0))
                continue
            body_text = err.read().decode("utf-8", errors="replace")
            raise RuntimeError(f"HTTP {err.code}: {body_text}") from err


def run_live_llm_eval(cases, api_key):
    ssl_ctx = build_ssl_context()
    results = []
    total = len(cases)

    for idx, item in enumerate(cases, start=1):
        prompt = (
            "Respond strictly with JSON {\"isAligned\": boolean, \"shortReason\": string}.\n"
            f"Declared Intent: {item['intent']}\n"
            f"Page Title: {item['title']}\n"
            f"Channel: {item['channel']}\n"
            "Allow direct matches and closely related technical/study subtopics in the same domain; "
            "block entertainment, memes, sports, vlogs, and unrelated homonyms."
        )
        start = time.perf_counter()

        if api_key.startswith("AIza"):
            url = f"https://generativelanguage.googleapis.com/v1beta/models/gemini-2.5-flash:generateContent?key={api_key}"
            body = json.dumps({
                "contents": [{"parts": [{"text": prompt}]}],
                "generationConfig": {"temperature": 0.1, "responseMimeType": "application/json"},
            }).encode("utf-8")
            req = urllib.request.Request(
                url,
                data=body,
                headers={"Content-Type": "application/json", "User-Agent": "TunnelEval/1.0"},
            )
            raw = urlopen_with_retry(req, ssl_ctx)
            parsed = json.loads(raw["candidates"][0]["content"]["parts"][0]["text"])
        else:
            endpoint = (
                "https://api.groq.com/openai/v1/chat/completions"
                if api_key.startswith("gsk_")
                else "https://api.openai.com/v1/chat/completions"
            )
            model = "openai/gpt-oss-20b" if api_key.startswith("gsk_") else "gpt-4o-mini"
            payload = {
                "model": model,
                "temperature": 0.1,
                "response_format": {"type": "json_object"},
                "messages": [{"role": "user", "content": prompt}],
            }
            if api_key.startswith("gsk_"):
                payload["reasoning_effort"] = "low"

            req = urllib.request.Request(
                endpoint,
                data=json.dumps(payload).encode("utf-8"),
                headers={
                    "Content-Type": "application/json",
                    "Authorization": f"Bearer {api_key}",
                    "User-Agent": "TunnelEval/1.0",
                },
            )
            try:
                raw = urlopen_with_retry(req, ssl_ctx)
            except RuntimeError as err:
                if "json_validate_failed" not in str(err):
                    raise
                payload.pop("response_format", None)
                fallback_req = urllib.request.Request(
                    endpoint,
                    data=json.dumps(payload).encode("utf-8"),
                    headers={
                        "Content-Type": "application/json",
                        "Authorization": f"Bearer {api_key}",
                        "User-Agent": "TunnelEval/1.0",
                    },
                )
                raw = urlopen_with_retry(fallback_req, ssl_ctx)

            content = raw["choices"][0]["message"]["content"]
            try:
                parsed = json.loads(content)
            except json.JSONDecodeError:
                start_idx = content.find("{")
                end_idx = content.rfind("}")
                parsed = json.loads(content[start_idx : end_idx + 1])

        elapsed = (time.perf_counter() - start) * 1000.0
        results.append({
            "id": item["id"],
            "expected": item["expected_aligned"],
            "predicted": bool(parsed["isAligned"]),
            "latency_ms": elapsed,
            "reason": parsed.get("shortReason", ""),
        })
        if idx % 20 == 0 or idx == total:
            print(f"  Evaluated {idx}/{total}...", flush=True)

        if api_key.startswith("gsk_"):
            time.sleep(0.35)

    return results


def print_report(results, cases_by_id, mode_label):
    tp = fp = tn = fn = 0
    latencies = []
    misses = []

    for r in results:
        latencies.append(r["latency_ms"])
        exp = r["expected"]
        pred = r["predicted"]
        # Positive class = drift blocked (expected == False -> predicted == False)
        if not exp and not pred:
            tp += 1
        elif exp and not pred:
            fp += 1
            misses.append((r["id"], "FALSE_BLOCK", cases_by_id[r["id"]], r["reason"]))
        elif exp and pred:
            tn += 1
        elif not exp and pred:
            fn += 1
            misses.append((r["id"], "MISSED_DRIFT", cases_by_id[r["id"]], r["reason"]))

    total = len(results)
    accuracy = (tp + tn) / total if total else 0.0
    precision = tp / (tp + fp) if (tp + fp) else 0.0
    recall = tp / (tp + fn) if (tp + fn) else 0.0
    f1 = (2 * precision * recall) / (precision + recall) if (precision + recall) else 0.0
    avg_lat = sum(latencies) / len(latencies) if latencies else 0.0
    p95_lat = percentile(latencies, 95)

    print(f"\n=== Tunnel Intent Classifier Eval ({mode_label}) ===")
    print(f"Total Cases     : {total}")
    print(f"Accuracy        : {accuracy * 100:.1f}% ({tp + tn}/{total})")
    print(f"Drift Precision : {precision * 100:.1f}%")
    print(f"Drift Recall    : {recall * 100:.1f}%")
    print(f"Drift F1 Score  : {f1 * 100:.1f}%")
    print(f"Avg Latency     : {avg_lat:.2f} ms")
    print(f"p95 Latency     : {p95_lat:.2f} ms")
    print(f"Confusion       : TP={tp} FP={fp} TN={tn} FN={fn}")

    if misses:
        print("\nMisclassifications (first 10):")
        for cid, kind, case, reason in misses[:10]:
            print(f"  - [#{cid} {kind}] intent='{case['intent']}' title='{case['title']}' -> {reason}")
    else:
        print("\nZero misclassifications across all 100 benchmark cases!")


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--live-key", default="", help="Optional Gemini/Groq/OpenAI API key for live LLM evaluation")
    parser.add_argument("--limit", type=int, default=0, help="Evaluate only first N cases")
    args = parser.parse_args()

    with open(DATASET_PATH, "r", encoding="utf-8") as f:
        cases = json.load(f)
    if args.limit > 0:
        cases = cases[:args.limit]
    cases_by_id = {c["id"]: c for c in cases}

    if args.live_key:
        results = run_live_llm_eval(cases, args.live_key)
        print_report(results, cases_by_id, "Live Structured LLM")
    else:
        results = run_swift_local_eval(cases)
        print_report(results, cases_by_id, "Swift On-Device Engine")


if __name__ == "__main__":
    main()
