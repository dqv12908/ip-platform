'use client'

import { useAccount } from 'wagmi'
import { useState, useEffect } from 'react'
import Link from 'next/link'
import { CampaignCard } from '@/components/campaign/CampaignCard'
import { ConnectWalletPrompt } from '@/components/shared/ConnectWalletPrompt'
import type { ApiCampaign, PaginatedResponse } from '@/lib/api'

const API_URL = process.env.NEXT_PUBLIC_API_URL ?? 'http://localhost:3001'

export default function CompanyPage() {
  const { address, isConnected } = useAccount()
  const [campaigns, setCampaigns] = useState<ApiCampaign[]>([])
  const [loading, setLoading] = useState(true)

  useEffect(() => {
    if (!address) return
    fetch(`${API_URL}/api/campaigns?limit=100`)
      .then((r) => r.json() as Promise<PaginatedResponse<ApiCampaign>>)
      .then((data) =>
        setCampaigns(data.items.filter((c) => c.company.toLowerCase() === address.toLowerCase())),
      )
      .catch(() => setCampaigns([]))
      .finally(() => setLoading(false))
  }, [address])

  if (!isConnected) {
    return (
      <div>
        <h1 className="mb-6 text-xl font-bold" style={{ fontFamily: 'var(--font-display)' }}>
          Company Portal
        </h1>
        <ConnectWalletPrompt message="Connect your wallet to access the company portal." />
      </div>
    )
  }

  return (
    <div className="animate-fade-in">
      <div className="mb-8 flex items-center justify-between">
        <h1 className="text-xl font-bold" style={{ fontFamily: 'var(--font-display)' }}>
          Company Portal
        </h1>
        <Link href="/company/campaigns/new" className="btn-primary text-sm">
          Create Campaign
        </Link>
      </div>

      {loading ? (
        <div className="flex items-center justify-center py-12">
          <div className="h-6 w-6 rounded-full border-2 border-accent/20 border-t-accent" style={{ animation: 'spin 0.7s linear infinite' }} />
        </div>
      ) : campaigns.length === 0 ? (
        <div className="panel py-14 text-center">
          <svg className="mx-auto mb-3 h-8 w-8 text-text-muted" fill="none" viewBox="0 0 24 24" stroke="currentColor" strokeWidth={1.5}>
            <path strokeLinecap="round" strokeLinejoin="round" d="M19.5 14.25v-2.625a3.375 3.375 0 00-3.375-3.375h-1.5A1.125 1.125 0 0113.5 7.125v-1.5a3.375 3.375 0 00-3.375-3.375H8.25m3.75 9v6m3-3H9m1.5-12H5.625c-.621 0-1.125.504-1.125 1.125v17.25c0 .621.504 1.125 1.125 1.125h12.75c.621 0 1.125-.504 1.125-1.125V11.25a9 9 0 00-9-9z" />
          </svg>
          <p className="text-sm text-text-secondary">No campaigns created yet.</p>
          <Link href="/company/campaigns/new" className="btn-primary mt-4 inline-block text-sm">
            Create your first campaign
          </Link>
        </div>
      ) : (
        <div className="grid gap-5 sm:grid-cols-2 lg:grid-cols-3">
          {campaigns.map((c, i) => (
            <CampaignCard key={c.onChainId} campaign={c} index={i} />
          ))}
        </div>
      )}
    </div>
  )
}
