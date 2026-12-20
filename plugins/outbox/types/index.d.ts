export type Kind = 'worktree' | 'pr' | 'artifact' | 'task' | 'doc'
export type Item = { key: string; kind: Kind; label: string; status: string }

declare module 'claude-code' {
  interface PluginState {
    outbox: { items: Shaped<Item[]> }
  }
}
