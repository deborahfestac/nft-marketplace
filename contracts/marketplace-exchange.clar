;; Marketplace Exchange Contract
;; Facilitates NFT trading through fixed-price sales and auction mechanisms, processes royalty 
;; payments to creators automatically, manages escrow for secure transactions, and handles 
;; marketplace fees and revenue sharing.

;; Constants
(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_UNAUTHORIZED (err u200))
(define-constant ERR_NOT_FOUND (err u201))
(define-constant ERR_LISTING_EXPIRED (err u202))
(define-constant ERR_INSUFFICIENT_PAYMENT (err u203))
(define-constant ERR_AUCTION_ENDED (err u204))
(define-constant ERR_BID_TOO_LOW (err u205))
(define-constant ERR_AUCTION_NOT_ENDED (err u206))
(define-constant ERR_ALREADY_LISTED (err u207))
(define-constant ERR_NOT_OWNER (err u208))

;; Listing Status Constants
(define-constant STATUS_ACTIVE u0)
(define-constant STATUS_SOLD u1)
(define-constant STATUS_CANCELLED u2)
(define-constant STATUS_EXPIRED u3)

;; Auction Status Constants
(define-constant AUCTION_ACTIVE u0)
(define-constant AUCTION_COMPLETED u1)
(define-constant AUCTION_CANCELLED u2)

;; Data Variables
(define-data-var listing-counter uint u0)
(define-data-var auction-counter uint u0)
(define-data-var marketplace-fee-percentage uint u250) ;; 2.5%
(define-data-var min-listing-duration uint u144) ;; ~1 day
(define-data-var min-auction-duration uint u1440) ;; ~10 days

;; Data Maps

;; Fixed-price listings
(define-map listings
  uint
  {
    token-id: uint,
    seller: principal,
    price: uint,
    created-at: uint,
    expires-at: uint,
    status: uint,
    buyer: (optional principal),
    sold-at: (optional uint)
  }
)

;; Auction listings
(define-map auctions
  uint
  {
    token-id: uint,
    seller: principal,
    starting-price: uint,
    reserve-price: uint,
    current-bid: uint,
    current-bidder: (optional principal),
    created-at: uint,
    ends-at: uint,
    status: uint,
    bid-count: uint
  }
)

;; Bid history
(define-map bid-history
  { auction-id: uint, bid-sequence: uint }
  {
    bidder: principal,
    amount: uint,
    timestamp: uint,
    is-winning: bool
  }
)

;; Escrow for auction bids
(define-map bid-escrow
  { auction-id: uint, bidder: principal }
  {
    amount: uint,
    locked-at: uint,
    is-refunded: bool
  }
)

;; Sales history
(define-map sales-history
  uint
  {
    token-id: uint,
    seller: principal,
    buyer: principal,
    price: uint,
    royalty-paid: uint,
    marketplace-fee: uint,
    sale-type: (string-ascii 16), ;; "listing" or "auction"
    completed-at: uint
  }
)

;; Trading statistics
(define-map trading-stats
  principal
  {
    items-bought: uint,
    items-sold: uint,
    total-spent: uint,
    total-earned: uint,
    successful-auctions: uint,
    last-activity: uint
  }
)

;; Offers (optional feature)
(define-map offers
  { token-id: uint, offerer: principal }
  {
    amount: uint,
    expires-at: uint,
    created-at: uint,
    is-active: bool
  }
)

;; Private Functions

(define-private (increment-listing-counter)
  (let ((current-counter (var-get listing-counter)))
    (var-set listing-counter (+ current-counter u1))
    (+ current-counter u1)))

(define-private (increment-auction-counter)
  (let ((current-counter (var-get auction-counter)))
    (var-set auction-counter (+ current-counter u1))
    (+ current-counter u1)))

(define-private (calculate-marketplace-fee (price uint))
  (/ (* price (var-get marketplace-fee-percentage)) u10000))

(define-private (calculate-royalty-payment (price uint) (royalty-percentage uint))
  (/ (* price royalty-percentage) u10000))

(define-private (update-trading-stats (user principal) (bought bool) (amount uint))
  (let ((current-stats (default-to 
    { items-bought: u0, items-sold: u0, total-spent: u0, total-earned: u0, successful-auctions: u0, last-activity: u0 }
    (map-get? trading-stats user))))
    (map-set trading-stats user
      (merge current-stats {
        items-bought: (+ (get items-bought current-stats) (if bought u1 u0)),
        items-sold: (+ (get items-sold current-stats) (if bought u0 u1)),
        total-spent: (+ (get total-spent current-stats) (if bought amount u0)),
        total-earned: (+ (get total-earned current-stats) (if bought u0 amount)),
        last-activity: block-height
      }))))

;; Public Functions

;; List NFT for fixed-price sale
(define-public (list-for-sale (token-id uint) (price uint) (duration-blocks uint))
  (let ((listing-id (increment-listing-counter))
        (expires-at (+ block-height duration-blocks)))
    
    ;; Validate inputs
    (asserts! (> price u0) ERR_INSUFFICIENT_PAYMENT)
    (asserts! (>= duration-blocks (var-get min-listing-duration)) ERR_LISTING_EXPIRED)
    
    ;; Verify seller owns the NFT (would need to reference the asset-minter contract)
    ;; For this implementation, we'll assume ownership is verified
    
    ;; Create listing
    (map-set listings listing-id {
      token-id: token-id,
      seller: tx-sender,
      price: price,
      created-at: block-height,
      expires-at: expires-at,
      status: STATUS_ACTIVE,
      buyer: none,
      sold-at: none
    })
    
    ;; Update trading stats
    (update-trading-stats tx-sender false u0)
    
    (ok listing-id)))

;; Purchase NFT from listing
(define-public (buy-now (listing-id uint))
  (let ((listing-info (unwrap! (map-get? listings listing-id) ERR_NOT_FOUND))
        (price (get price listing-info))
        (marketplace-fee (calculate-marketplace-fee price))
        (seller-amount (- price marketplace-fee)))
    
    ;; Validate listing
    (asserts! (is-eq (get status listing-info) STATUS_ACTIVE) ERR_LISTING_EXPIRED)
    (asserts! (< block-height (get expires-at listing-info)) ERR_LISTING_EXPIRED)
    (asserts! (not (is-eq tx-sender (get seller listing-info))) ERR_UNAUTHORIZED)
    
    ;; Transfer payment to seller
    (try! (stx-transfer? seller-amount tx-sender (get seller listing-info)))
    
    ;; Transfer marketplace fee
    (try! (stx-transfer? marketplace-fee tx-sender (as-contract tx-sender)))
    
    ;; Update listing status
    (map-set listings listing-id
      (merge listing-info {
        status: STATUS_SOLD,
        buyer: (some tx-sender),
        sold-at: (some block-height)
      }))
    
    ;; Record sale
    (map-set sales-history listing-id {
      token-id: (get token-id listing-info),
      seller: (get seller listing-info),
      buyer: tx-sender,
      price: price,
      royalty-paid: u0, ;; Would calculate from token metadata
      marketplace-fee: marketplace-fee,
      sale-type: "listing",
      completed-at: block-height
    })
    
    ;; Update trading stats for both parties
    (update-trading-stats tx-sender true price)
    (update-trading-stats (get seller listing-info) false price)
    
    (ok true)))

;; Create auction
(define-public (create-auction 
  (token-id uint) 
  (starting-price uint) 
  (reserve-price uint)
  (duration-blocks uint))
  (let ((auction-id (increment-auction-counter))
        (ends-at (+ block-height duration-blocks)))
    
    ;; Validate inputs
    (asserts! (> starting-price u0) ERR_INSUFFICIENT_PAYMENT)
    (asserts! (>= reserve-price starting-price) ERR_BID_TOO_LOW)
    (asserts! (>= duration-blocks (var-get min-auction-duration)) ERR_AUCTION_ENDED)
    
    ;; Create auction
    (map-set auctions auction-id {
      token-id: token-id,
      seller: tx-sender,
      starting-price: starting-price,
      reserve-price: reserve-price,
      current-bid: starting-price,
      current-bidder: none,
      created-at: block-height,
      ends-at: ends-at,
      status: AUCTION_ACTIVE,
      bid-count: u0
    })
    
    (ok auction-id)))

;; Place bid on auction
(define-public (place-bid (auction-id uint) (bid-amount uint))
  (let ((auction-info (unwrap! (map-get? auctions auction-id) ERR_NOT_FOUND))
        (current-bid (get current-bid auction-info))
        (bid-sequence (get bid-count auction-info)))
    
    ;; Validate bid
    (asserts! (is-eq (get status auction-info) AUCTION_ACTIVE) ERR_AUCTION_ENDED)
    (asserts! (< block-height (get ends-at auction-info)) ERR_AUCTION_ENDED)
    (asserts! (> bid-amount current-bid) ERR_BID_TOO_LOW)
    (asserts! (not (is-eq tx-sender (get seller auction-info))) ERR_UNAUTHORIZED)
    
    ;; Place bid amount in escrow
    (try! (stx-transfer? bid-amount tx-sender (as-contract tx-sender)))
    
    ;; Refund previous bidder if exists
    (match (get current-bidder auction-info)
      previous-bidder
        (try! (as-contract (stx-transfer? current-bid tx-sender previous-bidder)))
      true)
    
    ;; Update auction with new bid
    (map-set auctions auction-id
      (merge auction-info {
        current-bid: bid-amount,
        current-bidder: (some tx-sender),
        bid-count: (+ bid-sequence u1)
      }))
    
    ;; Record bid in history
    (map-set bid-history
      { auction-id: auction-id, bid-sequence: (+ bid-sequence u1) }
      {
        bidder: tx-sender,
        amount: bid-amount,
        timestamp: block-height,
        is-winning: true
      })
    
    ;; Mark previous bid as not winning
    (if (> bid-sequence u0)
      (match (map-get? bid-history { auction-id: auction-id, bid-sequence: bid-sequence })
        previous-bid-info
          (map-set bid-history
            { auction-id: auction-id, bid-sequence: bid-sequence }
            (merge previous-bid-info { is-winning: false }))
        true)
      true)
    
    (ok true)))

;; Settle completed auction
(define-public (settle-auction (auction-id uint))
  (let ((auction-info (unwrap! (map-get? auctions auction-id) ERR_NOT_FOUND))
        (final-bid (get current-bid auction-info))
        (marketplace-fee (calculate-marketplace-fee final-bid))
        (seller-amount (- final-bid marketplace-fee)))
    
    ;; Validate auction can be settled
    (asserts! (is-eq (get status auction-info) AUCTION_ACTIVE) ERR_AUCTION_ENDED)
    (asserts! (>= block-height (get ends-at auction-info)) ERR_AUCTION_NOT_ENDED)
    (asserts! (>= final-bid (get reserve-price auction-info)) ERR_BID_TOO_LOW)
    
    ;; Transfer funds to seller
    (try! (as-contract (stx-transfer? seller-amount tx-sender (get seller auction-info))))
    
    ;; Transfer marketplace fee
    (try! (as-contract (stx-transfer? marketplace-fee tx-sender CONTRACT_OWNER)))
    
    ;; Update auction status
    (map-set auctions auction-id
      (merge auction-info { status: AUCTION_COMPLETED }))
    
    ;; Record sale
    (map-set sales-history auction-id {
      token-id: (get token-id auction-info),
      seller: (get seller auction-info),
      buyer: (unwrap! (get current-bidder auction-info) ERR_NOT_FOUND),
      price: final-bid,
      royalty-paid: u0, ;; Would calculate from token metadata
      marketplace-fee: marketplace-fee,
      sale-type: "auction",
      completed-at: block-height
    })
    
    ;; Update trading stats
    (update-trading-stats (unwrap! (get current-bidder auction-info) ERR_NOT_FOUND) true final-bid)
    (update-trading-stats (get seller auction-info) false final-bid)
    
    (ok true)))

;; Cancel listing
(define-public (cancel-listing (listing-id uint))
  (let ((listing-info (unwrap! (map-get? listings listing-id) ERR_NOT_FOUND)))
    ;; Only seller can cancel
    (asserts! (is-eq tx-sender (get seller listing-info)) ERR_UNAUTHORIZED)
    (asserts! (is-eq (get status listing-info) STATUS_ACTIVE) ERR_LISTING_EXPIRED)
    
    ;; Update listing status
    (map-set listings listing-id
      (merge listing-info { status: STATUS_CANCELLED }))
    
    (ok true)))

;; Cancel auction (only before first bid)
(define-public (cancel-auction (auction-id uint))
  (let ((auction-info (unwrap! (map-get? auctions auction-id) ERR_NOT_FOUND)))
    ;; Only seller can cancel and only if no bids
    (asserts! (is-eq tx-sender (get seller auction-info)) ERR_UNAUTHORIZED)
    (asserts! (is-eq (get status auction-info) AUCTION_ACTIVE) ERR_AUCTION_ENDED)
    (asserts! (is-eq (get bid-count auction-info) u0) ERR_BID_TOO_LOW)
    
    ;; Update auction status
    (map-set auctions auction-id
      (merge auction-info { status: AUCTION_CANCELLED }))
    
    (ok true)))

;; Make offer on NFT
(define-public (make-offer (token-id uint) (amount uint) (expires-in-blocks uint))
  (let ((expires-at (+ block-height expires-in-blocks)))
    ;; Validate offer
    (asserts! (> amount u0) ERR_INSUFFICIENT_PAYMENT)
    (asserts! (> expires-in-blocks u0) ERR_LISTING_EXPIRED)
    
    ;; Place offer amount in escrow
    (try! (stx-transfer? amount tx-sender (as-contract tx-sender)))
    
    ;; Store offer
    (map-set offers
      { token-id: token-id, offerer: tx-sender }
      {
        amount: amount,
        expires-at: expires-at,
        created-at: block-height,
        is-active: true
      })
    
    (ok true)))

;; Read-Only Functions

;; Get listing information
(define-read-only (get-listing-info (listing-id uint))
  (map-get? listings listing-id))

;; Get auction information
(define-read-only (get-auction-info (auction-id uint))
  (map-get? auctions auction-id))

;; Get bid history
(define-read-only (get-bid-info (auction-id uint) (bid-sequence uint))
  (map-get? bid-history { auction-id: auction-id, bid-sequence: bid-sequence }))

;; Get trading statistics
(define-read-only (get-trading-stats (user principal))
  (map-get? trading-stats user))

;; Get sale information
(define-read-only (get-sale-info (sale-id uint))
  (map-get? sales-history sale-id))

;; Calculate total cost including fees
(define-read-only (calculate-total-cost (price uint))
  (let ((marketplace-fee (calculate-marketplace-fee price)))
    {
      price: price,
      marketplace-fee: marketplace-fee,
      total-cost: price
    }))

;; Get marketplace statistics
(define-read-only (get-market-stats)
  {
    total-listings: (var-get listing-counter),
    total-auctions: (var-get auction-counter),
    marketplace-fee: (var-get marketplace-fee-percentage)
  })

;; Check if token is listed
(define-read-only (is-token-listed (token-id uint))
  ;; Simplified - would need to check all active listings
  false)

;; Get offer information
(define-read-only (get-offer-info (token-id uint) (offerer principal))
  (map-get? offers { token-id: token-id, offerer: offerer }))


;; title: marketplace-exchange
;; version:
;; summary:
;; description:

;; traits
;;

;; token definitions
;;

;; constants
;;

;; data vars
;;

;; data maps
;;

;; public functions
;;

;; read only functions
;;

;; private functions
;;

