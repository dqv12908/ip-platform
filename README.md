# IP Tokenization Launchpad MVP

Internal product and technical specification for Phase 1.

---

## English Version

### 1. Project Overview

This repository defines the Phase 1 MVP of a blockchain-based IP tokenization launchpad on Ethereum.

The platform enables companies to create fundraising campaigns backed by intellectual property (IP), while investors commit capital during a presale window. The Phase 1 objective is not to deliver a full production ecosystem, but to prove the core mechanism, support internal product and technical alignment, and provide a clear model for regulator or authority review.

At this stage, the product is a closed-loop fundraising and allocation system with a binary campaign outcome:

- If the minimum raise is not met, all committed funds are refunded.
- If the minimum raise is met, tokens are minted and distributed according to the campaign allocation rules.

### 2. Scope of Phase 1 (MVP)

#### Included

- Company campaign creation for IP-backed token presales
- Admin review and approval of campaigns before launch
- Investor wallet connection
- On-chain fund commitment using ETH or supported stablecoins
- Campaign configuration with:
  - Required minimum raise
  - Optional maximum raise
  - Defined start and end times
- Oversubscription handling through pro-rata allocation
- Campaign finalization after end time
- Full refunds when minimum raise is not reached
- Token minting and investor distribution when campaign succeeds
- Investor claim and refund flows
- Basic campaign status visibility for investors, companies, and admins

#### Explicitly Excluded

- Secondary trading markets
- DEX integration or liquidity pools
- Token transfers between users
- DAO or governance functionality
- IP revenue distribution to token holders
- On-platform KYC or compliance workflows
- Complex tokenomics, staking, emissions, or rewards
- Continuous fundraising beyond the defined presale campaign

Phase 1 is intentionally limited to a closed-loop fundraising and allocation model.

### 3. User Roles

#### Investor

A user with a connected wallet who reviews campaigns, commits funds, and later claims allocated tokens or refunds.

#### Company

A project creator representing the IP owner or issuer. The company submits campaign information, waits for approval, launches the presale, and receives funds only if the campaign succeeds.

#### Admin

The internal platform team responsible for reviewing submissions, approving campaigns, monitoring operations, and using emergency controls if needed.

### 4. Product Sitemap

#### Page Inventory

##### Public Pages

- `/`
  - Landing page
  - Platform purpose
  - MVP scope and constraints
  - CTA to browse campaigns
- `/campaigns`
  - Campaign list
  - Filter by status: upcoming, live, ended, finalized
- `/campaigns/[id]`
  - Campaign detail
  - IP summary
  - Raise terms
  - Timeline
  - Commitment panel
  - Finalization outcome

##### User Dashboard

- `/dashboard`
  - Wallet status
  - Portfolio summary
  - Participation list
- `/dashboard/participations`
  - Per-campaign commitment history
  - Allocation estimate
  - Claim/refund state
- `/dashboard/claims`
  - Claim tokens
  - Claim refunds

##### Company Portal

- `/company`
  - Company overview
  - Submitted campaigns
- `/company/campaigns/new`
  - Create campaign
  - Enter IP and fundraising parameters
- `/company/campaigns/[id]`
  - View campaign
  - Approval status
  - Progress tracking
  - Final result

##### Admin Panel

- `/admin`
  - Admin dashboard
  - Queue overview
  - Platform status
- `/admin/campaigns`
  - Review submitted campaigns
  - Approve or reject
- `/admin/campaigns/[id]`
  - Inspect campaign data
  - Trigger administrative actions within defined limits
- `/admin/controls`
  - Emergency pause
  - Operational controls

#### Sitemap Diagram

```mermaid
flowchart TD
    A[Landing /] --> B[Campaign List /campaigns]
    B --> C[Campaign Detail /campaigns/:id]

    A --> D[User Dashboard /dashboard]
    D --> E[Participations /dashboard/participations]
    D --> F[Claims /dashboard/claims]

    A --> G[Company Portal /company]
    G --> H[Create Campaign /company/campaigns/new]
    G --> I[View Campaign /company/campaigns/:id]

    A --> J[Admin Panel /admin]
    J --> K[Campaign Review /admin/campaigns]
    K --> L[Campaign Admin Detail /admin/campaigns/:id]
    J --> M[Emergency Controls /admin/controls]
```

### 5. Core User Flows

#### Investor Flow

1. Investor opens the platform.
2. Investor connects a wallet.
3. Investor browses available campaigns.
4. Investor opens a campaign detail page and reviews:
   - Minimum raise
   - Maximum raise
   - Timeline
   - Accepted asset
   - Allocation terms
5. Investor commits funds to the campaign.
6. Funds remain locked in the campaign smart contract until campaign end.
7. Investor waits for campaign finalization.
8. If the campaign fails, investor claims a full refund.
9. If the campaign succeeds without oversubscription, investor claims full token allocation.
10. If the campaign succeeds with oversubscription, investor claims:
    - Pro-rata token allocation
    - Refund of the unaccepted excess

#### Company Flow

1. Company accesses the company portal.
2. Company submits a campaign with IP and fundraising parameters.
3. Campaign enters review state.
4. Admin approves or rejects the campaign.
5. If approved, campaign becomes scheduled and then live.
6. Investors commit funds during the live period.
7. Campaign ends automatically at the configured end time.
8. Campaign is finalized.
9. If the minimum raise is met, company receives accepted funds.
10. If the minimum raise is not met, company receives no funds and campaign is marked failed.

#### Flow Diagram

```mermaid
flowchart TD
    A[Investor Connects Wallet] --> B[Views Campaign]
    B --> C[Commits Funds]
    C --> D[Wait Until Campaign End]
    D --> E{Minimum Raise Met?}
    E -- No --> F[Claim Full Refund]
    E -- Yes --> G{Oversubscribed?}
    G -- No --> H[Claim Full Token Allocation]
    G -- Yes --> I[Claim Pro-Rata Tokens]
    I --> J[Claim Excess Refund]
```

### 6. Campaign Lifecycle

Every campaign follows a fixed lifecycle:

1. Created
   - Company submits the campaign.
   - Not visible as live to investors.
2. Approved
   - Admin approves the campaign for launch.
   - Campaign can be displayed as upcoming.
3. Live
   - Campaign is open and accepting commitments.
4. Ended
   - End time has passed.
   - No further commitments are accepted.
5. Finalized
   - Campaign outcome is determined:
   - Failed: total committed funds are below the minimum raise.
   - Successful: total committed funds meet or exceed the minimum raise.

#### Lifecycle Diagram

```mermaid
stateDiagram-v2
    [*] --> Created
    Created --> Approved
    Approved --> Live
    Live --> Ended
    Ended --> Failed: total < minimum raise
    Ended --> Successful: total >= minimum raise
```

### 7. Smart Contract Logic (High Level)

The smart contract layer is responsible for the core campaign rules and fund safety.

#### Contribution Tracking

- Each investor contribution is recorded per campaign.
- The contract maintains total committed funds and each wallet's committed amount.
- Commitments are accepted only while the campaign is live.

#### Minimum Raise Check

- At finalization, the contract compares total committed funds against the required minimum raise.
- If total committed funds are below the minimum raise, the campaign fails.

#### Oversubscription Handling

- If a campaign defines a maximum raise and total commitments exceed that amount, the campaign is oversubscribed.
- In that case, investors do not receive allocation based on raw committed amount alone.
- Each investor receives a proportional share of the final accepted raise.

#### Allocation Formula

For oversubscribed campaigns:

`accepted contribution = investor contribution / total committed * max raise`

`token allocation = accepted contribution / token price`

- Token allocation is based on the accepted contribution, not the full committed amount.
- Any excess above the accepted contribution becomes refundable.

For campaigns that are not oversubscribed:

- The full investor contribution is accepted.
- Token allocation is based on the full accepted amount.

#### Refund Logic

- If the campaign fails, each investor can withdraw 100% of committed funds.
- If the campaign succeeds but is oversubscribed, each investor can withdraw the unaccepted excess.

#### Claim Process

- Tokens are minted only after a successful finalization.
- Investors claim tokens after finalization based on final allocation.
- Company withdraws accepted funds only after successful finalization.

### 8. Allocation & Refund Model

The MVP uses a simple and deterministic allocation model.

#### Case A: Oversubscribed

Example:

- Maximum raise = 1,000,000
- Total committed = 2,000,000
- Investor A committed = 200,000

Result:

- Investor A accepted contribution = `200,000 / 2,000,000 * 1,000,000 = 100,000`
- Investor A receives tokens for 100,000 of accepted contribution
- Investor A can refund the excess 100,000

#### Case B: Meets Minimum Raise and Does Not Exceed Maximum Raise

- All valid contributions are fully accepted.
- Investors receive tokens based on the full committed amount.
- No partial refund is needed.

#### Case C: Below Minimum Raise

- Campaign fails.
- No tokens are minted.
- All investors receive a full refund of committed funds.

### 9. Key Constraints & Design Decisions

- Funds are locked in the smart contract until campaign end and finalization.
- No secondary trading in Phase 1.
- No user-to-user token transfer as part of the intended MVP flow.
- No on-platform KYC. Compliance is handled off-platform in real-world processes.
- Tokens are minted only if the campaign succeeds.
- Campaign outcome is binary: failed with refund, or successful with token distribution.
- Fundraising logic should be non-custodial at the contract level.
- Product complexity is intentionally limited for MVP validation, internal alignment, and regulatory presentation.

### 10. Technical Architecture (High Level)

- Frontend
  - Next.js or equivalent web application
  - Public pages, dashboards, company portal, and admin panel
- Smart contracts
  - Solidity contracts on Ethereum
  - Campaign creation, contribution storage, finalization, refunds, token minting
- Wallet integration
  - Standard Ethereum wallet connection for investor and company actions
- Backend / indexing
  - Minimal service for metadata, event indexing, and UI read optimization
  - Core fundraising state remains verifiable on-chain

### 11. UX & Trust Considerations

- Campaign parameters must be visible before commitment.
- Minimum raise and maximum raise must be explicit.
- Oversubscription rules must be shown before participation.
- Success, failure, refund, and claim states must be unambiguous.
- Refund guarantees must be easy to understand.
- The UI should favor clarity and deterministic outcomes over feature depth.

### 12. Future Phases

Later phases may include:

- Secondary market functionality
- IP revenue sharing mechanisms
- Governance or DAO-based participation

These items are intentionally out of scope for Phase 1.

---

## Phiên Bản Tiếng Việt

### 1. Tổng Quan Dự Án

Repository này mô tả MVP Phase 1 của một nền tảng launchpad token hóa tài sản sở hữu trí tuệ (IP) trên Ethereum.

Nền tảng cho phép doanh nghiệp tạo các chiến dịch gọi vốn dựa trên IP, trong khi nhà đầu tư cam kết vốn trong một giai đoạn presale. Mục tiêu của Phase 1 không phải là xây dựng một hệ sinh thái sản phẩm hoàn chỉnh, mà là chứng minh cơ chế cốt lõi, đồng bộ nội bộ giữa product và engineering, đồng thời tạo ra một mô hình rõ ràng để trình cơ quan quản lý hoặc cơ quan cấp phép xem xét.

Ở giai đoạn này, sản phẩm là một hệ thống gọi vốn và phân bổ theo mô hình closed-loop với kết quả nhị phân:

- Nếu không đạt mức gọi vốn tối thiểu, toàn bộ tiền đã cam kết sẽ được hoàn trả.
- Nếu đạt mức gọi vốn tối thiểu, token sẽ được mint và phân phối theo quy tắc phân bổ của chiến dịch.

### 2. Phạm Vi Phase 1 (MVP)

#### Bao Gồm

- Doanh nghiệp tạo chiến dịch presale token gắn với IP
- Admin kiểm duyệt và phê duyệt chiến dịch trước khi mở bán
- Kết nối ví cho nhà đầu tư
- Cam kết vốn on-chain bằng ETH hoặc stablecoin được hỗ trợ
- Cấu hình chiến dịch gồm:
  - Mức gọi vốn tối thiểu bắt buộc
  - Mức gọi vốn tối đa tùy chọn
  - Thời gian bắt đầu và kết thúc
- Xử lý oversubscription theo cơ chế phân bổ pro-rata
- Finalize chiến dịch sau khi hết thời gian
- Hoàn tiền 100% nếu không đạt minimum raise
- Mint token và phân phối cho nhà đầu tư nếu chiến dịch thành công
- Luồng claim token và refund
- Hiển thị trạng thái cơ bản cho nhà đầu tư, doanh nghiệp và admin

#### Loại Trừ Rõ Ràng

- Giao dịch thứ cấp
- Tích hợp DEX hoặc liquidity pool
- Chuyển token giữa người dùng
- DAO hoặc governance
- Phân phối doanh thu từ IP cho holder
- KYC hoặc compliance thực hiện trên nền tảng
- Tokenomics phức tạp, staking, emissions, rewards
- Huy động vốn liên tục ngoài campaign presale đã định nghĩa

Phase 1 được giới hạn có chủ đích như một hệ thống gọi vốn và phân bổ closed-loop.

### 3. Vai Trò Người Dùng

#### Investor

Người dùng có ví blockchain, xem chiến dịch, cam kết vốn, sau đó claim token hoặc refund.

#### Company

Đơn vị tạo dự án, đại diện cho chủ sở hữu IP hoặc bên phát hành. Company gửi thông tin chiến dịch, chờ phê duyệt, mở presale và chỉ nhận vốn nếu chiến dịch thành công.

#### Admin

Đội ngũ nội bộ của nền tảng, chịu trách nhiệm kiểm duyệt hồ sơ, phê duyệt chiến dịch, giám sát vận hành và sử dụng các công cụ khẩn cấp khi cần.

### 4. Sơ Đồ Site Map

#### Danh Sách Trang

##### Trang Công Khai

- `/`
  - Landing page
  - Mô tả mục tiêu nền tảng
  - Nêu rõ phạm vi MVP và các giới hạn
- `/campaigns`
  - Danh sách campaign
  - Lọc theo trạng thái: upcoming, live, ended, finalized
- `/campaigns/[id]`
  - Trang chi tiết campaign
  - Tóm tắt IP
  - Điều khoản gọi vốn
  - Timeline
  - Khu vực commit vốn
  - Kết quả cuối cùng sau finalize

##### Dashboard Người Dùng

- `/dashboard`
  - Trạng thái ví
  - Tổng quan tham gia
  - Danh sách campaign đã tham gia
- `/dashboard/participations`
  - Lịch sử commit theo campaign
  - Ước tính phân bổ
  - Trạng thái claim/refund
- `/dashboard/claims`
  - Claim token
  - Claim refund

##### Cổng Company

- `/company`
  - Tổng quan doanh nghiệp
  - Danh sách campaign đã gửi
- `/company/campaigns/new`
  - Tạo campaign mới
  - Nhập thông tin IP và thông số gọi vốn
- `/company/campaigns/[id]`
  - Xem campaign
  - Trạng thái phê duyệt
  - Theo dõi tiến độ
  - Kết quả cuối

##### Bảng Điều Khiển Admin

- `/admin`
  - Dashboard admin
  - Tổng quan hàng chờ
  - Trạng thái hệ thống
- `/admin/campaigns`
  - Kiểm duyệt campaign
  - Phê duyệt hoặc từ chối
- `/admin/campaigns/[id]`
  - Xem chi tiết campaign
  - Thực hiện thao tác quản trị trong giới hạn được định nghĩa
- `/admin/controls`
  - Tạm dừng khẩn cấp
  - Công cụ vận hành

#### Sơ Đồ Site Map

```mermaid
flowchart TD
    A[Trang Chu /] --> B[Danh Sach Campaign /campaigns]
    B --> C[Chi Tiet Campaign /campaigns/:id]

    A --> D[Dashboard /dashboard]
    D --> E[Lich Su Tham Gia /dashboard/participations]
    D --> F[Claim va Refund /dashboard/claims]

    A --> G[Company Portal /company]
    G --> H[Tao Campaign /company/campaigns/new]
    G --> I[Xem Campaign /company/campaigns/:id]

    A --> J[Admin Panel /admin]
    J --> K[Kiem Duyet Campaign /admin/campaigns]
    K --> L[Chi Tiet Quan Tri /admin/campaigns/:id]
    J --> M[Emergency Controls /admin/controls]
```

### 5. Luồng Người Dùng Chính

#### Luồng Investor

1. Investor mở nền tảng.
2. Investor kết nối ví.
3. Investor duyệt danh sách campaign.
4. Investor vào trang chi tiết campaign và xem:
   - Minimum raise
   - Maximum raise
   - Timeline
   - Loại tài sản được chấp nhận
   - Quy tắc phân bổ
5. Investor commit vốn vào campaign.
6. Tiền được khóa trong smart contract cho đến khi campaign kết thúc.
7. Investor chờ campaign được finalize.
8. Nếu campaign thất bại, investor claim refund toàn bộ.
9. Nếu campaign thành công và không oversubscribe, investor claim toàn bộ token tương ứng.
10. Nếu campaign thành công nhưng oversubscribe, investor claim:
    - Token theo tỷ lệ pro-rata
    - Refund cho phần vốn vượt mức được chấp nhận

#### Luồng Company

1. Company truy cập company portal.
2. Company tạo campaign với thông tin IP và thông số gọi vốn.
3. Campaign chuyển sang trạng thái chờ duyệt.
4. Admin phê duyệt hoặc từ chối.
5. Nếu được phê duyệt, campaign trở thành scheduled rồi live.
6. Investor commit vốn trong thời gian campaign mở.
7. Campaign tự động kết thúc theo thời gian cấu hình.
8. Campaign được finalize.
9. Nếu đạt minimum raise, company nhận phần vốn được chấp nhận.
10. Nếu không đạt minimum raise, company không nhận vốn và campaign được đánh dấu failed.

#### Sơ Đồ Luồng

```mermaid
flowchart TD
    A[Investor Ket Noi Vi] --> B[Xem Chi Tiet Campaign]
    B --> C[Commit Von]
    C --> D[Cho Den Khi Campaign Ket Thuc]
    D --> E{Dat Minimum Raise?}
    E -- Khong --> F[Claim Refund 100%]
    E -- Co --> G{Vuot Maximum Raise?}
    G -- Khong --> H[Claim Toan Bo Token]
    G -- Co --> I[Claim Token Theo Pro-Rata]
    I --> J[Claim Refund Phan Vuot]
```

### 6. Vòng Đời Campaign

Mỗi campaign đi theo một vòng đời cố định:

1. Created
   - Company gửi campaign.
   - Chưa hiển thị dưới dạng live cho investor.
2. Approved
   - Admin phê duyệt campaign để chuẩn bị mở bán.
   - Campaign có thể hiển thị là upcoming.
3. Live
   - Campaign mở và nhận commit.
4. Ended
   - Đã hết thời gian.
   - Không nhận thêm commit.
5. Finalized
   - Kết quả cuối được xác định:
   - Failed: tổng vốn cam kết thấp hơn minimum raise.
   - Successful: tổng vốn cam kết lớn hơn hoặc bằng minimum raise.

#### Sơ Đồ Vòng Đời

```mermaid
stateDiagram-v2
    [*] --> Created
    Created --> Approved
    Approved --> Live
    Live --> Ended
    Ended --> Failed: tong < minimum raise
    Ended --> Successful: tong >= minimum raise
```

### 7. Logic Smart Contract (Mức Cao)

Layer smart contract chịu trách nhiệm thực thi quy tắc chiến dịch và bảo toàn an toàn dòng tiền.

#### Theo Dõi Đóng Góp

- Mỗi khoản commit của investor được ghi nhận theo từng campaign.
- Contract lưu tổng vốn cam kết và số tiền từng ví đã commit.
- Chỉ nhận commit khi campaign đang ở trạng thái live.

#### Kiểm Tra Minimum Raise

- Khi finalize, contract so sánh tổng vốn cam kết với minimum raise.
- Nếu tổng vốn cam kết nhỏ hơn minimum raise, campaign thất bại.

#### Xử Lý Oversubscription

- Nếu campaign có maximum raise và tổng vốn cam kết vượt mức này, campaign bị oversubscribe.
- Khi đó, investor không được phân bổ đơn thuần theo số tiền commit ban đầu.
- Mỗi investor nhận một phần tỷ lệ thuận trong tổng mức raise được chấp nhận.

#### Công Thức Phân Bổ

Đối với campaign oversubscribe:

`accepted contribution = investor contribution / total committed * max raise`

`token allocation = accepted contribution / token price`

- Số token được tính trên phần accepted contribution, không phải toàn bộ số tiền đã commit.
- Phần dư so với accepted contribution sẽ được refund.

Đối với campaign không oversubscribe:

- Toàn bộ số tiền commit hợp lệ được chấp nhận.
- Token được phân bổ trên toàn bộ số tiền đã commit.

#### Logic Refund

- Nếu campaign thất bại, mỗi investor có thể rút lại 100% số tiền đã commit.
- Nếu campaign thành công nhưng oversubscribe, mỗi investor có thể rút phần vốn vượt mức được chấp nhận.

#### Quy Trình Claim

- Token chỉ được mint sau khi campaign finalize thành công.
- Investor claim token dựa trên allocation cuối cùng.
- Company chỉ rút phần vốn được chấp nhận sau khi campaign finalize thành công.

### 8. Mô Hình Phân Bổ và Hoàn Tiền

MVP dùng mô hình phân bổ đơn giản, xác định rõ ràng và có thể kiểm chứng.

#### Trường Hợp A: Oversubscribe

Ví dụ:

- Maximum raise = 1,000,000
- Total committed = 2,000,000
- Investor A commit = 200,000

Kết quả:

- Accepted contribution của Investor A = `200,000 / 2,000,000 * 1,000,000 = 100,000`
- Investor A nhận token tương ứng với 100,000 được chấp nhận
- Investor A được refund phần dư 100,000

#### Trường Hợp B: Đạt Minimum Raise và Không Vượt Maximum Raise

- Tất cả commit hợp lệ được chấp nhận toàn bộ.
- Investor nhận token tương ứng với toàn bộ số tiền đã commit.
- Không cần refund một phần.

#### Trường Hợp C: Không Đạt Minimum Raise

- Campaign thất bại.
- Không mint token.
- Tất cả investor được refund toàn bộ số tiền đã commit.

### 9. Ràng Buộc Chính và Quyết Định Thiết Kế

- Tiền bị khóa trong smart contract cho đến khi campaign kết thúc và được finalize.
- Không có giao dịch thứ cấp trong Phase 1.
- Không hỗ trợ luồng chuyển token giữa người dùng trong MVP.
- Không có KYC trên nền tảng. Compliance được xử lý ngoài hệ thống.
- Token chỉ được mint nếu campaign thành công.
- Kết quả campaign là nhị phân: failed với refund, hoặc successful với phân phối token.
- Logic gọi vốn cần mang tính non-custodial ở cấp smart contract.
- Độ phức tạp được cố ý giới hạn để phục vụ MVP validation, internal alignment và trình cơ quan quản lý.

### 10. Kiến Trúc Kỹ Thuật (Mức Cao)

- Frontend
  - Ứng dụng web bằng Next.js hoặc tương đương
  - Bao gồm public pages, user dashboard, company portal và admin panel
- Smart contracts
  - Solidity trên Ethereum
  - Quản lý tạo campaign, nhận commit, finalize, refund và mint token
- Wallet integration
  - Kết nối ví Ethereum tiêu chuẩn cho investor và company
- Backend / indexing
  - Dịch vụ tối thiểu cho metadata, index event và tối ưu truy vấn UI
  - Trạng thái gọi vốn cốt lõi vẫn phải kiểm chứng được trên chain

### 11. UX và Yếu Tố Tạo Niềm Tin

- Thông số campaign phải hiển thị rõ trước khi commit.
- Minimum raise và maximum raise phải được thể hiện minh bạch.
- Quy tắc oversubscription phải được giải thích trước khi investor tham gia.
- Trạng thái success, failure, refund và claim phải rõ ràng, không mơ hồ.
- Cam kết hoàn tiền phải dễ hiểu và dễ kiểm chứng.
- UI cần ưu tiên tính rõ ràng và hành vi xác định được hơn là nhiều tính năng.

### 12. Các Giai Đoạn Sau

Các phase sau có thể mở rộng sang:

- Thị trường giao dịch thứ cấp
- Cơ chế chia sẻ doanh thu từ IP
- Governance hoặc DAO

Các hạng mục này cố ý nằm ngoài phạm vi Phase 1.
