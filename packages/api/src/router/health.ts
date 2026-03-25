import { Hono } from 'hono'
import { prisma } from '../db/client.js'

const health = new Hono()

health.get('/', async (c) => {
  const state = await prisma.indexerState.findUnique({ where: { id: 1 } })

  return c.json({
    status: 'ok',
    lastSyncedBlock: state?.lastSyncedBlock?.toString() ?? '0',
    timestamp: new Date().toISOString(),
  })
})

export { health }
