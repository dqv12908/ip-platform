import { Hono } from 'hono'
import { prisma } from '../db/client.js'

const participations = new Hono()

// GET /api/participations?investor=0x...
participations.get('/', async (c) => {
  const investor = c.req.query('investor')

  if (!investor) {
    return c.json({ error: 'investor query parameter required' }, 400)
  }

  const commitments = await prisma.commitment.findMany({
    where: { investor: investor.toLowerCase() },
    include: {
      campaign: {
        select: {
          onChainId: true,
          contractAddress: true,
          name: true,
          symbol: true,
          status: true,
          tokenPrice: true,
          totalCommitted: true,
          maxRaise: true,
        },
      },
    },
    orderBy: { createdAt: 'desc' },
  })

  return c.json({ items: commitments })
})

export { participations }
