export enum CampaignStatus {
  Created = 0,
  Approved = 1,
  Rejected = 2,
  Live = 3,
  Ended = 4,
  Finalized = 5,
}

export interface CampaignConfig {
  name: string
  symbol: string
  metadataURI: string
  minRaise: bigint
  maxRaise: bigint
  tokenPrice: bigint
  startTime: number
  endTime: number
  acceptedAsset: `0x${string}` // address(0) for ETH
}

export interface CampaignInfo extends CampaignConfig {
  id: number
  contractAddress: `0x${string}`
  company: `0x${string}`
  status: CampaignStatus
  totalCommitted: bigint
  finalized: boolean
  successful: boolean
}

export interface Allocation {
  acceptedContribution: bigint
  tokenAllocation: bigint
  refundAmount: bigint
}
