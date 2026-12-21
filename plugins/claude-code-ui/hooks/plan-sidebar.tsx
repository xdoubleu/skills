import { atom, read, update } from 'claude-code'
import type { EngineInterface, Register } from 'claude-code'

// Shows the plan skill's plan-for-review.md in a pane whenever it is written.
const PANE = 'plan'
const FILE = 'plan-for-review.md'
const planPath = atom({ plugin: 'claude-code-ui', key: 'plan' } as const, '', { shape: 'plan-1' })

const show = async ($: EngineInterface) => {
  if (await read($, planPath)) await $.ui.open({ id: PANE, title: 'Plan for review' })
}

export const register: Register = on => {
  on('session.start', async ($, e, next) => {
    await $.command.register({ name: 'plan-sidebar', description: 'Show the current plan-for-review.md' })
    return next(e)
  })

  on('command.run', { command: 'plan-sidebar' }, async $ => {
    await show($)
    return { text: (await read($, planPath)) ? 'Plan pane opened.' : 'No plan written yet this session.' }
  })

  on('tool.call', async ($, e, next) => {
    const ran = await next(e)
    if (ran.deny !== undefined || ran.isError) return ran
    const file = (e as unknown as { file_path?: unknown }).file_path
    if ((e.tool === 'Write' || e.tool === 'Edit') && typeof file === 'string' && file.endsWith(`/${FILE}`)) {
      await update($, planPath, () => file)
      void show($)
    }
    return ran
  })

  on('ui.render', { component: 'Pane', requestId: PANE }, async ($, e) => {
    const { Box, Text } = $.ui.resolve(e)
    const path: string = await read($, planPath)
    const body = path ? await $.fs.read(path).catch(() => '') : ''
    if (!body) return <Text dimColor>No plan yet.</Text>
    return (
      <Box flexDirection="column">
        <Text dimColor>{path.replace(/^\/Users\/[^/]+/, '~')}</Text>
        {body.split('\n').map(line => (
          <Text bold={line.startsWith('#')}>{line}</Text>
        ))}
      </Box>
    )
  })
}
