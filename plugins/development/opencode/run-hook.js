import { spawn } from "node:child_process"

// Runs a hook script without blocking OpenCode's server: a synchronous spawn stalls
// its event stream, and the TUI then replaces the server mid-edit.
// Resolves to { errors, timedOut }; errors is "" when the script passed.
export function runHook(interpreter, script, payload, cwd, timeoutMs) {
  return new Promise((resolve) => {
    // Own process group, so a timeout also ends the script's children.
    const child = spawn(interpreter, [script], {
      cwd,
      env: { ...process.env, CLAUDE_PROJECT_DIR: cwd },
      detached: true,
    })
    let stdout = ""
    let stderr = ""
    let timedOut = false
    const timer = setTimeout(() => {
      timedOut = true
      try {
        process.kill(-child.pid, "SIGKILL")
      } catch {
        child.kill("SIGKILL")
      }
    }, timeoutMs)
    child.stdout.setEncoding("utf8").on("data", (chunk) => (stdout += chunk))
    child.stderr.setEncoding("utf8").on("data", (chunk) => (stderr += chunk))
    child.stdin.on("error", () => {}) // the script may exit without reading its input
    child.on("error", (error) => {
      clearTimeout(timer)
      resolve({ errors: `hook failed to start: ${error.message}`, timedOut: false })
    })
    child.on("close", (code, signal) => {
      clearTimeout(timer)
      if (timedOut) return resolve({ errors: `hook timed out after ${timeoutMs} ms`, timedOut })
      if (code === 0) return resolve({ errors: "", timedOut })
      resolve({ errors: (stderr || stdout).trim() || `hook exited ${code ?? signal}`, timedOut })
    })
    child.stdin.end(JSON.stringify(payload))
  })
}
