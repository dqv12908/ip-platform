import { Hono } from 'hono'
import { prisma } from '../db/client.js'

const campaigns = new Hono()

// GET /api/campaigns — list with optional status filter and pagination
campaigns.get('/', async (c) => {
  try {
    const status = c.req.query('status')
    const page = parseInt(c.req.query('page') ?? '1', 10)
    const limit = parseInt(c.req.query('limit') ?? '20', 10)
    const skip = (page - 1) * limit

    const where = status ? { status } : {}

    const [items, total] = await Promise.all([
      prisma.campaign.findMany({
        where,
        orderBy: { createdAt: 'desc' },
        skip,
        take: limit,
        include: {
          _count: { select: { commitments: true } },
        },
      }),
      prisma.campaign.count({ where }),
    ])

    return c.json({
      items,
      pagination: { page, limit, total, pages: Math.ceil(total / limit) },
    })
  } catch (err) {
    console.error('[api] GET /campaigns error:', err)
    return c.json({ error: 'Failed to fetch campaigns' }, 500)
  }
})

// GET /api/campaigns/:id — single campaign with commitment stats
campaigns.get('/:id', async (c) => {
  try {
    const id = parseInt(c.req.param('id'), 10)

    const campaign = await prisma.campaign.findUnique({
      where: { onChainId: id },
      include: {
        commitments: {
          orderBy: { createdAt: 'desc' },
        },
        _count: { select: { commitments: true } },
      },
    })

    if (!campaign) {
      return c.json({ error: 'Campaign not found' }, 404)
    }

    return c.json(campaign)
  } catch (err) {
    console.error('[api] GET /campaigns/:id error:', err)
    return c.json({ error: 'Failed to fetch campaign' }, 500)
  }
})

export { campaigns }
