import { Hono } from 'hono'
import { prisma } from '../db/client.js'

const follows = new Hono()

// GET /api/follows?follower=0x... — list companies a wallet follows
follows.get('/', async (c) => {
  try {
    const follower = c.req.query('follower')?.toLowerCase()
    if (!follower) {
      return c.json({ error: 'follower query param required' }, 400)
    }

    const items = await prisma.follow.findMany({
      where: { follower },
      orderBy: { createdAt: 'desc' },
    })

    return c.json({ items })
  } catch (err) {
    console.error('[api] GET /follows error:', err)
    return c.json({ error: 'Failed to fetch follows' }, 500)
  }
})

// POST /api/follows — follow a company
// Body: { follower: string, company: string }
follows.post('/', async (c) => {
  try {
    const body = await c.req.json<{ follower: string; company: string }>()

    if (!body.follower || !body.company) {
      return c.json({ error: 'follower and company are required' }, 400)
    }

    const follower = body.follower.toLowerCase()
    const company = body.company.toLowerCase()

    // Upsert — ignore if already following
    const follow = await prisma.follow.upsert({
      where: { follower_company: { follower, company } },
      create: { follower, company },
      update: {},
    })

    return c.json(follow, 201)
  } catch (err) {
    console.error('[api] POST /follows error:', err)
    return c.json({ error: 'Failed to follow' }, 500)
  }
})

// DELETE /api/follows — unfollow a company
// Body: { follower: string, company: string }
follows.delete('/', async (c) => {
  try {
    const body = await c.req.json<{ follower: string; company: string }>()

    if (!body.follower || !body.company) {
      return c.json({ error: 'follower and company are required' }, 400)
    }

    const follower = body.follower.toLowerCase()
    const company = body.company.toLowerCase()

    await prisma.follow.deleteMany({
      where: { follower, company },
    })

    return c.json({ success: true })
  } catch (err) {
    console.error('[api] DELETE /follows error:', err)
    return c.json({ error: 'Failed to unfollow' }, 500)
  }
})

export { follows }
