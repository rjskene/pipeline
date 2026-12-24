#!/usr/bin/env bash
cd "${1:-}" || exit 9
grep -q "a new line" README.md || exit 1
