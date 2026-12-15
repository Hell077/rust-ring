#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
cargo build --release --locked
mkdir -p target/menu-check
sed '/^let app = NSApplication.shared/,$d' native/main.swift > target/menu-check/main.swift
cat tests/menu.swift >>target/menu-check/main.swift
swiftc target/menu-check/main.swift native/{Clipboard,Documents,Progress,Language}.swift -o target/release/menu-check
target/release/menu-check
