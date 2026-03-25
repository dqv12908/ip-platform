const API_URL = process.env.NEXT_PUBLIC_API_URL ?? 'http://localhost:3001'

export async function fetchApi<T>(path: string): Promise<T> {
  const res = await fetch(`${API_URL}${path}`, { next: { revalidate: 10 } })
  if (!res.ok) throw new Error(`API error: ${res.status}`)
  return res.json()
}

export interface PaginatedResponse<T> {
  items: T[]
  pagination: { page: number; limit: number; total: number; pages: number }
}

export interface ApiCampaign {
  id: number
  onChainId: number
  contractAddress: string
  company: string
  name: string
  symbol: string
  metadataURI: string | null
  description: string | null
  minRaise: string
  maxRaise: string
  tokenPrice: string
  startTime: string
  endTime: string
  acceptedAsset: string
  status: string
  totalCommitted: string
  finalized: boolean
  successful: boolean | null
  tokenAddress: string | null
  _count?: { commitments: number }
}

export interface ApiCommitment {
  id: number
  campaignId: number
  investor: string
  amount: string
  blockNumber: number
  txHash: string
  claimed: boolean
  refunded: boolean
  createdAt: string
  campaign?: Partial<ApiCampaign>
}
