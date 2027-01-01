// OpenCode (V2 plugin API) port of the core plugin's Claude Code hooks:
// - PreToolUse (Bash): the dod gate blocks `git push` / `gh pr create` without a dod stamp.
// - PostToolUse (Edit|Write): the doc-budgets lint on the edited file.
// - PostToolUse (Bash): after `git push` / `gh pr create`, the PR stop guard
//   refuses while the branch PR has pending/failing checks or conflicts
//   (OpenCode has no Stop hook to veto going idle).
// - SessionStart: the capture-context reminder, and the git-cleanup script once per project.
// The shell scripts in this plugin stay the one source of truth; this file only runs them.
import { spawn } from "node:child_process"
import fs from "node:fs"
import path from "node:path"
import { fileURLToPath } from "node:url"
import { runHook } from "./run-hook.js"

const core = path.resolve(path.dirname(fileURLToPath(import.meta.url)), "..")

const REMINDER =
  'When the user comments on work (code, a PR, a text, how you worked) or corrects you, invoke the capture-context skill in that same turn: fix it, then answer "how can this be made into a structural check?".'

const GATE_TIMEOUT_MS = 10_000
const GUARD_TIMEOUT_MS = 20_000
const LINT_TIMEOUT_MS = 30_000
const PR_COMMAND = /(^|[;&|(]|&&)\s*(git(\s+(-C|-c)\s+\S+|\s+-[^ ]+)*\s+push|gh\s+pr\s+create)(\s|$)/

export default {
  id: "xdoubleu.core",
  async setup(ctx) {
    const seen = new Set()
    const project = ctx.location?.directory ?? process.cwd()

    // OpenCode has no SessionStart hook; the plugin's setup runs when the project opens.
    if (fs.existsSync(path.join(project, ".agents/repo.json"))) {
      const cleanup = spawn("sh", [path.join(core, "skills/git-cleanup/scripts/git-cleanup.sh")], {
        cwd: project,
        env: { ...process.env, CLAUDE_PROJECT_DIR: project },
        stdio: "ignore",
        detached: true,
      })
      cleanup.on("error", () => {})
      cleanup.unref()
    }

    await ctx.tool.hook("execute.before", async (event) => {
      if (!["bash", "shell"].includes(event.tool)) return
      const command = event.input?.command
      if (typeof command !== "string") return
      const cwd = event.input?.cwd ?? project
      const { errors: blocked } = await runHook(
        "sh",
        path.join(core, "skills/dod/scripts/dod-gate.sh"),
        { tool_input: { command }, cwd },
        cwd,
        GATE_TIMEOUT_MS,
      )
      if (blocked) throw new Error(blocked)
    })

    await ctx.tool.hook("execute.after", async (event) => {
      if (event.status !== "completed") return
      const cwd = event.input?.cwd ?? project
      if (["bash", "shell"].includes(event.tool)) {
        const command = event.input?.command
        if (typeof command !== "string" || !PR_COMMAND.test(command)) return
        const { errors } = await runHook(
          "sh",
          path.join(core, "skills/ship-pr/scripts/pr-stop-guard.sh"),
          { cwd },
          cwd,
          GUARD_TIMEOUT_MS,
        )
        if (errors) throw new Error(errors)
        return
      }
      if (!["edit", "write"].includes(event.tool)) return
      const file =
        event.input?.filePath ?? event.input?.path ?? event.input?.file_path ?? event.result?.metadata?.filePath
      if (!file) return
      const { errors, timedOut } = await runHook(
        "bash",
        path.join(core, "scripts/post-edit-lint-docs.sh"),
        { tool_input: { file_path: path.resolve(cwd, file) } },
        cwd,
        LINT_TIMEOUT_MS,
      )
      // The edit is already on disk: a slow lint must not report it as failed.
      if (timedOut) return console.warn(`[xdoubleu.core] doc lint skipped for ${file}: ${errors}`)
      if (errors) throw new Error(errors)
    })

    await ctx.session.hook("context", async (event) => {
      const key = event.sessionID ?? "default"
      if (seen.has(key)) return
      seen.add(key)
      event.system.push({ type: "text", text: REMINDER })
    })
  },
}
