export type Kind = 'worktree' | 'pr' | 'artifact' | 'task' | 'doc'
export type Item = { key: string; kind: Kind; label: string; status: string }

declare module 'claude-code' {
  interface PluginState {
    'session-ui': { outbox: Shaped<Item[]>; plan: Shaped<string>; followups: Shaped<string> }
  }
}
