import { atom, read, update } from 'claude-code'
import type { EngineInterface, Register } from 'claude-code'

import type { Item, Kind } from '../types'

const PANE = 'outbox'
const items = atom({ plugin: 'session-ui', key: 'outbox' } as const, [], {
  shape: 'items-1',
})

const ORDER: Kind[] = ['pr', 'worktree', 'task', 'artifact', 'doc']
const HEADINGS: Record<Kind, string> = {
  pr: 'PRs',
  worktree: 'Worktrees',
  task: 'Board tasks',
  artifact: 'Artifacts',
  doc: 'Docs written',
}

const text = (v: unknown): string =>
  typeof v === 'string' ? v : JSON.stringify(v ?? '')

// Finds what a finished tool call delivered, from its input and output.
function found(tool: string, input: Record<string, unknown>, out: string): Item[] {
  const got: Item[] = []
  // One item per key: an output can name the same URL twice (gh's own hints repeat it).
  const add = (kind: Kind, key: string, label = key) => {
    if (!got.some(g => g.key === `${kind}:${key}`))
      got.push({ key: `${kind}:${key}`, kind, label, status: '' })
  }

  if (tool === 'Bash') {
    const cmd = text(input.command)
    // Only -b, -B and --reason take a value; other flags stand alone.
    const wt = cmd.match(
      /git\s+(?:-C\s+(\S+)\s+)?worktree\s+add\s+(?:(?:-[bB]|--reason)\s+\S+\s+|-\S+\s+)*([^\s;&|]+)/,
    )
    const cd = cmd.match(/^\s*cd\s+([^\s;&|]+)\s*&&/)?.[1]
    if (wt?.[2]) add('worktree', [cd, wt[1], wt[2]].filter(Boolean).join('\u0000'))
    if (/gh\s+pr\s+create/.test(cmd))
      for (const url of out.match(/https:\/\/github\.com\/[^\s"\\/]+\/[^\s"\\/]+\/pull\/\d+/g) ?? [])
        add('pr', url, url.replace(/^https:\/\/github\.com\//, ''))
  } else if (tool === 'EnterWorktree') {
    const path = out.match(/\/[^\s"\\]*worktrees?\/[^\s"\\]+/)
    if (path) add('worktree', path[0])
  } else if (tool === 'Write' || tool === 'Edit') {
    const file = text(input.file_path)
    // A doc inside a worktree ships through its PR, which is the deliverable; skip it.
    if (file.endsWith('.md') && !file.includes('/.claude/') && !file.includes('/_worktrees/') && tool === 'Write')
      add('doc', file, file.replace(/^\/Users\/[^/]+/, '~'))
  } else if (/publish_(version|files)$/.test(tool)) {
    const url = out.match(/https:\/\/claude\.ai\/[^\s"\\]+/)
    const title = text(input.title) || text(input.slug)
    if (url) add('artifact', url[0], title || url[0])
  } else if (/factory_create_task$/.test(tool)) {
    const id = out.match(/\bT-\d+\b/)
    if (id) add('task', id[0], `${id[0]} ${text(input.title)}`.trim())
  }
  return got
}

// The repo an item belongs to, for grouping: from the PR URL, or from the path
// (`_worktrees/<repo>/...` or `github/<repo>/...`); everything else is "other".
function repoOf(i: Item): string {
  const k = i.key.slice(i.kind.length + 1)
  if (i.kind === 'pr') return k.match(/github\.com\/[^/]+\/([^/]+)\/pull/)?.[1] ?? 'other'
  if (i.kind === 'worktree' || i.kind === 'doc')
    return k.match(/\/_worktrees\/([^/]+)\//)?.[1] ?? k.match(/\/github\/([^/]+)/)?.[1] ?? 'other'
  if (i.kind === 'task') return 'board'
  return 'other'
}

// Makes a recorded worktree path absolute: its parts are the command's leading
// `cd`, its `git -C` and the path, each relative to the one before, the first
// to the session's directory.
async function absolute($: EngineInterface, parts: string): Promise<string> {
  const r = await $.process.run(
    [
      'sh',
      '-c',
      'for p in "$@"; do case $p in "~"*) p="$HOME${p#"~"}";; esac; cd "$p" || exit 1; done; pwd -P',
      'sh',
      ...parts.split('\u0000'),
    ],
    { cwd: await $.session.cwd(), timeoutMs: 10000 },
  )
  return r.exitCode === 0 && r.stdout.trim() ? r.stdout.trim() : parts.split('\u0000').pop()!
}

// Live status for PRs and worktrees; the rest keep what was found.
async function refresh($: EngineInterface) {
  const list: Item[] = await read($, items)
  const next = await Promise.all(
    list.map(async (it): Promise<Item> => {
      try {
        if (it.kind === 'pr') {
          const r = await $.process.run(
            ['gh', 'pr', 'view', it.key.slice(3), '--json', 'state,statusCheckRollup'],
            { timeoutMs: 20000 },
          )
          if (r.exitCode !== 0) return it
          const pr = JSON.parse(r.stdout)
          const checks: { conclusion?: string; status?: string }[] = pr.statusCheckRollup ?? []
          const ci = checks.some(c => c.conclusion === 'FAILURE')
            ? 'CI red'
            : checks.some(c => c.status && c.status !== 'COMPLETED')
              ? 'CI running'
              : checks.length
                ? 'CI green'
                : 'no CI'
          return { ...it, status: pr.state === 'OPEN' ? ci : pr.state.toLowerCase() }
        }
        if (it.kind === 'worktree') {
          const r = await $.process.run(
            ['git', '-C', it.key.slice(9), 'status', '--porcelain', '--branch'],
            { timeoutMs: 10000 },
          )
          if (r.exitCode !== 0)
            return (await $.fs.exists(it.key.slice(9))) ? it : { ...it, status: 'removed' }
          const [head, ...rest] = r.stdout.trim().split('\n')
          const ahead = (head ?? "").match(/ahead (\d+)/)?.[1]
          const parts = [rest.filter(Boolean).length ? 'dirty' : 'clean']
          if (ahead) parts.push(`${ahead} ahead`)
          return { ...it, status: parts.join(', ') }
        }
      } catch {
        // keep the last known status
      }
      return it
    }),
  )
  await update($, items, cur =>
    cur
      .filter((it, i) => cur.findIndex(c => c.key === it.key) === i)
      .map(it => next.find(n => n.key === it.key) ?? it),
  )
}

// session.start and tool.call are registered once, in register.tsx: the validator
// refuses two unmatched handlers for the same event.
export async function startOutbox($: EngineInterface) {
  await $.command.register({
    name: 'outbox',
    description: "Show this session's deliverables in a pane",
  })
  $.clock.every(60000, () => refresh($))
}

// Adds what a finished tool call delivered (worktrees, PRs, artifacts) to the pane.
export async function trackOutbox(
  $: EngineInterface,
  e: { tool: string },
  ran: { result?: unknown; content?: unknown },
) {
  const got = await Promise.all(
    found(e.tool, e as unknown as Record<string, unknown>, text(ran.result ?? ran.content)).map(
      async g => {
        if (g.kind !== 'worktree') return g
        const path = await absolute($, g.key.slice(9))
        return { ...g, key: `worktree:${path}`, label: path.replace(/^\/Users\/[^/]+/, '~') }
      },
    ),
  )
  if (got.length) {
    await update($, items, list => [
      ...list,
      ...got.filter(g => !list.some(l => l.key === g.key)),
    ])
    void $.ui.open({ id: PANE, title: 'Outbox' })
    void refresh($)
  }
}

export function registerOutbox(on: Parameters<Register>[0]) {
  on('command.run', { command: 'outbox' }, async $ => {
    await $.ui.open({ id: PANE, title: 'Outbox' })
    void refresh($)
    return { text: 'Outbox pane opened.' }
  })

  on('ui.render', { component: 'Pane', requestId: PANE }, async ($, e) => {
    const { Box, Text, Link } = $.ui.resolve(e)
    // PRs and artifacts are keyed by their URL: draw them as links.
    const url = (i: Item) => (i.kind === 'pr' || i.kind === 'artifact' ? i.key.slice(i.kind.length + 1) : '')
    const list: Item[] = await read($, items)
    if (list.length === 0)
      return <Text dimColor>Nothing delivered yet this session.</Text>

    return (
      <Box flexDirection="column" gap={1}>
        {[...new Set(list.map(repoOf))].sort().map(repo => (
          <Box flexDirection="column">
            <Text bold>{repo}</Text>
            {ORDER.flatMap(kind => list.filter(i => i.kind === kind && repoOf(i) === repo)).map(i => (
              <Text>
                <Text dimColor>{HEADINGS[i.kind]} </Text>
                {url(i) ? <Link href={url(i)} label={i.label} /> : i.label}
                {i.status ? <Text dimColor> · {i.status}</Text> : null}
              </Text>
            ))}
          </Box>
        ))}
      </Box>
    )
  })
}
