import { Hono } from 'hono'
import { prisma } from '../db/client.js'

const posts = new Hono()

// GET /api/posts — list posts with tab filter
// ?tab=global (default) | invested | following
// &investor=0x... (required for invested/following tabs)
// &page=1&limit=20
posts.get('/', async (c) => {
  try {
    const tab = c.req.query('tab') ?? 'global'
    const investor = c.req.query('investor')?.toLowerCase()
    const page = parseInt(c.req.query('page') ?? '1', 10)
    const limit = parseInt(c.req.query('limit') ?? '20', 10)
    const skip = (page - 1) * limit

    let campaignFilter: { campaignId?: { in: number[] }; company?: { in: string[] } } = {}

    if (tab === 'invested' && investor) {
      // Get campaign IDs the investor has committed to
      const commitments = await prisma.commitment.findMany({
        where: { investor },
        select: { campaignId: true },
        distinct: ['campaignId'],
      })
      const campaignIds = commitments.map((c) => c.campaignId)
      if (campaignIds.length === 0) {
        return c.json({ items: [], pagination: { page, limit, total: 0, pages: 0 } })
      }
      campaignFilter = { campaignId: { in: campaignIds } }
    } else if (tab === 'following' && investor) {
      // Get companies the investor follows
      const follows = await prisma.follow.findMany({
        where: { follower: investor },
        select: { company: true },
      })
      const companies = follows.map((f) => f.company)
      if (companies.length === 0) {
        return c.json({ items: [], pagination: { page, limit, total: 0, pages: 0 } })
      }
      campaignFilter = { company: { in: companies } }
    }

    const [items, total] = await Promise.all([
      prisma.post.findMany({
        where: campaignFilter,
        orderBy: { createdAt: 'desc' },
        skip,
        take: limit,
        include: {
          campaign: {
            select: {
              id: true,
              onChainId: true,
              name: true,
              symbol: true,
              company: true,
              imageUrl: true,
              status: true,
            },
          },
        },
      }),
      prisma.post.count({ where: campaignFilter }),
    ])

    return c.json({
      items,
      pagination: { page, limit, total, pages: Math.ceil(total / limit) },
    })
  } catch (err) {
    console.error('[api] GET /posts error:', err)
    return c.json({ error: 'Failed to fetch posts' }, 500)
  }
})

// POST /api/posts — create a post
// Body: { campaignId: number, company: string, content: string }
posts.post('/', async (c) => {
  try {
    const body = await c.req.json<{ campaignId: number; company: string; content: string }>()

    if (!body.content?.trim()) {
      return c.json({ error: 'Content is required' }, 400)
    }
    if (!body.company) {
      return c.json({ error: 'Company address is required' }, 400)
    }

    // Verify campaign exists and belongs to company
    const campaign = await prisma.campaign.findUnique({
      where: { id: body.campaignId },
    })

    if (!campaign) {
      return c.json({ error: 'Campaign not found' }, 404)
    }

    if (campaign.company.toLowerCase() !== body.company.toLowerCase()) {
      return c.json({ error: 'Only the campaign owner can post updates' }, 403)
    }

    const post = await prisma.post.create({
      data: {
        campaignId: body.campaignId,
        company: body.company.toLowerCase(),
        content: body.content.trim(),
      },
      include: {
        campaign: {
          select: {
            id: true,
            onChainId: true,
            name: true,
            symbol: true,
            company: true,
            imageUrl: true,
            status: true,
          },
        },
      },
    })

    return c.json(post, 201)
  } catch (err) {
    console.error('[api] POST /posts error:', err)
    return c.json({ error: 'Failed to create post' }, 500)
  }
})

export { posts }
