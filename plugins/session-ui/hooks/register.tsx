import type { Register } from 'claude-code'

import { registerOutbox, startOutbox, trackOutbox } from './outbox'
import { registerFollowupsSidebar, startFollowupsSidebar, trackFollowupsSidebar } from './followups-sidebar'
import { registerPlanSidebar, startPlanSidebar, trackPlanSidebar } from './plan-sidebar'

// hooks.json names one module per plugin, and the validator refuses two unmatched
// handlers for one event, so the shared events are registered here once.
export const register: Register = on => {
  on('session.start', async ($, e, next) => {
    await Promise.all([startOutbox($), startPlanSidebar($), startFollowupsSidebar($)])
    return next(e)
  })

  on('tool.call', async ($, e, next) => {
    const ran = await next(e)
    if (ran.deny !== undefined || ran.isError) return ran
    await Promise.all([trackOutbox($, e, ran), trackPlanSidebar($, e), trackFollowupsSidebar($, e)])
    return ran
  })

  registerOutbox(on)
  registerPlanSidebar(on)
  registerFollowupsSidebar(on)
}
