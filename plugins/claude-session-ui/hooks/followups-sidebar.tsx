import { atom, read, update } from 'claude-code'
import type { EngineInterface, Register } from 'claude-code'

// Shows the implement-work skill's FOLLOWUPS.md in its own pane whenever it is written.
const PANE = 'followups'
const FILE = 'FOLLOWUPS.md'
const followupsPath = atom({ plugin: 'session-ui', key: 'followups' } as const, '', { shape: 'followups-1' })

async function show($: EngineInterface) {
  if (await read($, followupsPath)) await $.ui.open({ id: PANE, title: 'Follow-ups' })
}

// session.start and tool.call are registered once, in register.tsx.
export async function startFollowupsSidebar($: EngineInterface) {
  await $.command.register({ name: 'followups-sidebar', description: 'Show the current FOLLOWUPS.md' })
}

// Remembers and shows the file whenever a Write or Edit touches it.
export async function trackFollowupsSidebar($: EngineInterface, e: { tool: string }) {
  const file = (e as unknown as { file_path?: unknown }).file_path
  if ((e.tool === 'Write' || e.tool === 'Edit') && typeof file === 'string' && file.endsWith(`/${FILE}`)) {
    await update($, followupsPath, () => file)
    void show($)
  }
}

export function registerFollowupsSidebar(on: Parameters<Register>[0]) {
  on('command.run', { command: 'followups-sidebar' }, async $ => {
    await show($)
    return { text: (await read($, followupsPath)) ? 'Follow-ups pane opened.' : 'No FOLLOWUPS.md written yet this session.' }
  })

  on('ui.render', { component: 'Pane', requestId: PANE }, async ($, e) => {
    const { Box, Text, Markdown } = $.ui.resolve(e)
    const path: string = await read($, followupsPath)
    const body = path ? await $.fs.read(path).catch(() => '') : ''
    if (!body) return <Text dimColor>No follow-ups yet.</Text>
    return (
      <Box flexDirection="column" gap={1}>
        <Text dimColor wrap="truncate-start">{path.replace(/^\/Users\/[^/]+/, '~')}</Text>
        <Markdown text={body} />
      </Box>
    )
  })
}
