#!/usr/bin/env bash
# Tests for the OpenCode plugin: the hooks call the same scripts as Claude Code.
set -euo pipefail
here=$(cd "$(dirname "$0")/.." && pwd)
node --input-type=module - "$here" <<'JS'
import { execFileSync } from "node:child_process"
import fs from "node:fs"
import os from "node:os"
import path from "node:path"
import assert from "node:assert/strict"

const core = process.argv[2]
const { runHook } = await import(path.join(core, "opencode/run-hook.js"))
const plugin = (await import(path.join(core, "opencode/server.js"))).default

const tmp = fs.mkdtempSync(path.join(os.tmpdir(), "opencode-plugin-"))
try {
  const git = (...args) =>
    execFileSync("git", args, { cwd: tmp, encoding: "utf8", stdio: ["ignore", "pipe", "pipe"] }).trim()
  git("init", "-q")
  git("config", "user.email", "t@t")
  git("config", "user.name", "t")
  fs.mkdirSync(path.join(tmp, ".agents"))
  fs.writeFileSync(path.join(tmp, ".agents/repo.json"), "{}")
  fs.writeFileSync(path.join(tmp, ".agents/doc-budgets.json"), JSON.stringify({ budgets: [{ glob: "*.md", maxLines: 3 }] }))
  fs.writeFileSync(path.join(tmp, "short.md"), "a\nb\n")
  fs.writeFileSync(path.join(tmp, "long.md"), "a\nb\nc\nd\n")
  git("add", "-A")
  git("commit", "-qm", "base")
  const bin = path.join(tmp, "bin")
  fs.mkdirSync(bin)
  const fakeJson = path.join(tmp, "pr.json")
  fs.writeFileSync(path.join(bin, "gh"), '#!/bin/sh\ncat "$FAKE_GH_JSON"\n', { mode: 0o755 })
  process.env.PATH = `${bin}:${process.env.PATH}`
  process.env.FAKE_GH_JSON = fakeJson

  const hooks = {}
  const sessionHooks = {}
  const ctx = {
    location: { directory: tmp },
    tool: { hook: async (name, cb) => { hooks[name] = cb; return { dispose() {} } } },
    session: { hook: async (name, cb) => { sessionHooks[name] = cb; return { dispose() {} } } },
  }
  await plugin.setup(ctx)

  const before = hooks["execute.before"]
  const after = hooks["execute.after"]
  const context = sessionHooks["context"]
  assert.ok(before && after && context, "all hooks registered")

  const push = (command, cwd = tmp) => before({ tool: "bash", input: { command, cwd } })
  await assert.rejects(push("git push origin feat"), /Blocked: HEAD has not passed the definition of done/)
  const head = git("rev-parse", "HEAD")
  fs.writeFileSync(path.join(tmp, ".git/dod-pass"), head)
  await assert.rejects(push("git push origin feat"), /Blocked/)
  fs.writeFileSync(path.join(tmp, ".git/dod-pass"), JSON.stringify({ ok: true, head, commands: [] }))
  await push("git push origin feat")
  fs.writeFileSync(path.join(tmp, ".git/dod-pass"), JSON.stringify({ ok: true, head, commands: [{ status: "fail" }] }))
  await assert.rejects(push("git push origin feat"), /Blocked/)
  fs.writeFileSync(path.join(tmp, ".git/dod-pass"), JSON.stringify({ ok: true, head: "other", commands: [] }))
  await assert.rejects(push("git push origin feat"), /Blocked/)
  await push("git status")
  await push("git push origin feat", os.tmpdir()) // no .agents/repo.json there

  // After git push / gh pr create, the PR stop guard blocks while checks are pending or red.
  fs.writeFileSync(
    fakeJson,
    JSON.stringify({
      number: 7,
      state: "OPEN",
      mergeable: "UNKNOWN",
      mergeStateStatus: "UNKNOWN",
      statusCheckRollup: [{ __typename: "CheckRun", name: "ci", status: "IN_PROGRESS", conclusion: null }],
    }),
  )
  await assert.rejects(
    after({ tool: "bash", status: "completed", input: { command: "gh pr create --fill", cwd: tmp } }),
    /checks are still running/,
  )
  await after({ tool: "bash", status: "completed", input: { command: "git status", cwd: tmp } })
  fs.writeFileSync(
    fakeJson,
    JSON.stringify({
      number: 7,
      state: "OPEN",
      mergeable: "MERGEABLE",
      mergeStateStatus: "CLEAN",
      statusCheckRollup: [{ __typename: "CheckRun", name: "ci", status: "COMPLETED", conclusion: "SUCCESS" }],
    }),
  )
  await after({ tool: "bash", status: "completed", input: { command: "git push origin feat", cwd: tmp } })

  const edit = (file, status = "completed") =>
    after({ tool: "edit", status, input: { filePath: file, cwd: tmp } })
  await assert.rejects(edit("long.md"), /over|budget|line/i)
  await edit("short.md")
  await edit("long.md", "error")
  await after({ tool: "read", status: "completed", input: { filePath: path.join(tmp, "long.md"), cwd: tmp } })

  // A slow hook leaves the event loop free, and a timeout ends its children too.
  const slow = path.join(tmp, "slow.sh")
  fs.writeFileSync(slow, "sleep 20 &\necho $! > child.pid\nwait\n")
  let ticks = 0
  const ticker = setInterval(() => ticks++, 20)
  const started = Date.now()
  const result = await runHook("sh", slow, {}, tmp, 1000)
  clearInterval(ticker)
  assert.equal(result.timedOut, true)
  assert.match(result.errors, /timed out/)
  assert.ok(Date.now() - started < 10_000, "timeout ends the hook")
  assert.ok(ticks > 5, `event loop blocked: ${ticks} ticks`)
  const childPid = Number(fs.readFileSync(path.join(tmp, "child.pid"), "utf8"))
  const alive = () => { try { process.kill(childPid, 0); return true } catch { return false } }
  for (let i = 0; i < 50 && alive(); i++) await new Promise((r) => setTimeout(r, 20))
  assert.equal(alive(), false, "the hook's child is still running")

  const event = { sessionID: "s1", system: [] }
  await context(event)
  assert.equal(event.system.length, 1)
  assert.match(event.system[0].text, /capture-context/)
  await context(event)
  assert.equal(event.system.length, 1)
  const event2 = { sessionID: "s2", system: [] }
  await context(event2)
  assert.equal(event2.system.length, 1)

  console.log("opencode-plugin tests passed")
} finally {
  fs.rmSync(tmp, { recursive: true, force: true })
}
JS
