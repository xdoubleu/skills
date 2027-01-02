import { atom, read, update } from 'claude-code'
import type { EngineInterface, Register } from 'claude-code'

// Shows the plan skill's plan-for-review.md in a pane whenever it is written.
const PANE = 'plan'
const FILE = 'plan-for-review.md'
const planPath = atom({ plugin: 'session-ui', key: 'plan' } as const, '', { shape: 'plan-1' })

async function show($: EngineInterface) {
  if (await read($, planPath)) await $.ui.open({ id: PANE, title: 'Plan for review' })
}

// session.start and tool.call are registered once, in register.tsx: the validator
// refuses two unmatched handlers for the same event.
export async function startPlanSidebar($: EngineInterface) {
  await $.command.register({ name: 'plan-sidebar', description: 'Show the current plan-for-review.md' })
}

// Remembers and shows the plan file whenever a Write or Edit touches it.
export async function trackPlanSidebar($: EngineInterface, e: { tool: string }) {
  const file = (e as unknown as { file_path?: unknown }).file_path
  if ((e.tool === 'Write' || e.tool === 'Edit') && typeof file === 'string' && file.endsWith(`/${FILE}`)) {
    await update($, planPath, () => file)
    void show($)
  }
}

export function registerPlanSidebar(on: Parameters<Register>[0]) {
  on('command.run', { command: 'plan-sidebar' }, async $ => {
    await show($)
    return { text: (await read($, planPath)) ? 'Plan pane opened.' : 'No plan written yet this session.' }
  })

  on('ui.render', { component: 'Pane', requestId: PANE }, async ($, e) => {
    const { Box, Text, Markdown } = $.ui.resolve(e)
    const path: string = await read($, planPath)
    const body = path ? await $.fs.read(path).catch(() => '') : ''
    if (!body) return <Text dimColor>No plan yet.</Text>
    // Markdown draws the plan the way Claude's replies are drawn; the pane scrolls.
    return (
      <Box flexDirection="column" gap={1}>
        <Text dimColor wrap="truncate-start">{path.replace(/^\/Users\/[^/]+/, '~')}</Text>
        <Markdown text={body} />
      </Box>
    )
  })
}
