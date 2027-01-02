// OpenCode (V2 plugin API) port of the doc-budgets plugin's Claude Code hook:
// - PostToolUse (Edit|Write): the doc-budgets lint on the edited file.
// The shell scripts in this plugin stay the one source of truth; this file only runs them.
import path from "node:path"
import { fileURLToPath } from "node:url"
import { runHook } from "./run-hook.js"

const plugin = path.resolve(path.dirname(fileURLToPath(import.meta.url)), "..")
const LINT_TIMEOUT_MS = 30_000

export default {
  id: "xdoubleu.doc-budgets",
  async setup(ctx) {
    const project = ctx.location?.directory ?? process.cwd()

    await ctx.tool.hook("execute.after", async (event) => {
      if (event.status !== "completed") return
      if (!["edit", "write"].includes(event.tool)) return
      const file =
        event.input?.filePath ?? event.input?.path ?? event.input?.file_path ?? event.result?.metadata?.filePath
      if (!file) return
      const cwd = event.input?.cwd ?? project
      const { errors, timedOut } = await runHook(
        "bash",
        path.join(plugin, "scripts/post-edit-lint-docs.sh"),
        { tool_input: { file_path: path.resolve(cwd, file) } },
        cwd,
        LINT_TIMEOUT_MS,
      )
      // The edit is already on disk: a slow lint must not report it as failed.
      if (timedOut) return console.warn(`[xdoubleu.doc-budgets] doc lint skipped for ${file}: ${errors}`)
      if (errors) throw new Error(errors)
    })
  },
}
