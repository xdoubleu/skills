#!/usr/bin/env bash
# Tests for the doc-budgets OpenCode plugin: the edit hook runs the same lint scripts.
set -euo pipefail
here=$(cd "$(dirname "$0")/.." && pwd)
node --input-type=module - "$here" <<'JS'
import { execFileSync } from "node:child_process"
import fs from "node:fs"
import os from "node:os"
import path from "node:path"
import assert from "node:assert/strict"

const root = process.argv[2]
const plugin = (await import(path.join(root, "opencode/server.js"))).default

const tmp = fs.mkdtempSync(path.join(os.tmpdir(), "doc-budgets-opencode-"))
try {
  const git = (...args) =>
    execFileSync("git", args, { cwd: tmp, encoding: "utf8", stdio: ["ignore", "pipe", "pipe"] }).trim()
  git("init", "-q")
  git("config", "user.email", "t@t")
  git("config", "user.name", "t")
  fs.mkdirSync(path.join(tmp, ".agents"))
  fs.writeFileSync(path.join(tmp, ".agents/doc-budgets.json"), JSON.stringify({ budgets: [{ glob: "*.md", maxLines: 3 }] }))
  fs.writeFileSync(path.join(tmp, "short.md"), "a\nb\n")
  fs.writeFileSync(path.join(tmp, "long.md"), "a\nb\nc\nd\n")
  git("add", "-A")
  git("commit", "-qm", "base")

  const hooks = {}
  const ctx = {
    location: { directory: tmp },
    tool: { hook: async (name, cb) => { hooks[name] = cb; return { dispose() {} } } },
  }
  await plugin.setup(ctx)

  const after = hooks["execute.after"]
  assert.ok(after, "edit hook registered")
  const edit = (file, status = "completed") =>
    after({ tool: "edit", status, input: { filePath: file, cwd: tmp } })
  await assert.rejects(edit("long.md"), /over|budget|line/i)
  await edit("short.md")
  await edit("long.md", "error")
  await after({ tool: "read", status: "completed", input: { filePath: path.join(tmp, "long.md"), cwd: tmp } })

  console.log("doc-budgets opencode-plugin tests passed")
} finally {
  fs.rmSync(tmp, { recursive: true, force: true })
}
JS
