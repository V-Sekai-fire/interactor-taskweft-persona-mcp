#!/usr/bin/env python3
"""Assert the MCP smoke responses in /tmp/out.jsonl (see .github/workflows/test.yml)."""
import json
import sys

lines = [json.loads(line) for line in open("/tmp/out.jsonl") if line.strip()]
if len(lines) != 2:
    sys.exit(f"expected 2 responses, got {len(lines)}")
sample = lines[0]["result"]["structuredContent"]
if sample.get("reached") is not True:
    sys.exit(f"sample_plan did not reach: {sample}")
if [s["action"] for s in sample.get("steps", [])] != [
    "acquire-token-3", "settle-2", "acquire-token-B1", "settle-3",
]:
    sys.exit(f"sample_plan steps differ from the committed gold plan: {sample.get('steps')}")
canon = lines[1]["result"]["structuredContent"]
if canon != {"canonical": '{"a":2,"b":1}'}:
    sys.exit(f"canonicalize did not sort keys: {canon}")
print("OK: smoke")
