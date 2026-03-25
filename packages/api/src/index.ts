import { Hono } from 'hono'
import { cors } from 'hono/cors'
import { serve } from '@hono/node-server'
import { campaigns } from './router/campaigns.js'
import { participations } from './router/participations.js'
import { posts } from './router/posts.js'
import { follows } from './router/follows.js'
import { health } from './router/health.js'
import { startIndexer } from './indexer/listener.js'

const app = new Hono()

// Middleware
app.use('/*', cors())

// Routes
app.route('/api/campaigns', campaigns)
app.route('/api/participations', participations)
app.route('/api/posts', posts)
app.route('/api/follows', follows)
app.route('/api/health', health)

// Root
app.get('/', (c) => c.json({ name: 'IP Platform API', version: '0.0.0' }))

const port = parseInt(process.env.PORT ?? '3001', 10)

serve({ fetch: app.fetch, port }, () => {
  console.log(`[api] Server running on http://localhost:${port}`)
})

// Start indexer (non-blocking)
startIndexer().catch((err) => {
  console.error('[api] Failed to start indexer:', err)
})
