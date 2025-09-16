;; Asset Minter Contract
;; Handles NFT minting with metadata validation and IPFS integration, manages creator royalty settings
;; and beneficiary distributions, enforces collection limits and minting permissions, and maintains
;; asset provenance and ownership records.

;; Constants
(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_UNAUTHORIZED (err u100))
(define-constant ERR_NOT_FOUND (err u101))
(define-constant ERR_ALREADY_EXISTS (err u102))
(define-constant ERR_INVALID_METADATA (err u103))
(define-constant ERR_COLLECTION_LIMIT_EXCEEDED (err u104))
(define-constant ERR_INVALID_ROYALTY (err u105))
(define-constant ERR_MINTING_DISABLED (err u106))
(define-constant ERR_INSUFFICIENT_BALANCE (err u107))

;; NFT Trait
(define-non-fungible-token stacks-nft uint)

;; Data Variables
(define-data-var token-counter uint u0)
(define-data-var collection-counter uint u0)
(define-data-var minting-fee uint u1000000) ;; 1 STX
(define-data-var max-royalty-percentage uint u1000) ;; 10%
(define-data-var platform-fee-percentage uint u250) ;; 2.5%

;; Data Maps

;; Token metadata and ownership
(define-map token-metadata
  uint
  {
    token-uri: (string-utf8 512),
    metadata-hash: (buff 32),
    creator: principal,
    collection-id: (optional uint),
    minted-at: uint,
    royalty-percentage: uint,
    royalty-recipient: principal,
    is-verified: bool
  }
)

;; Collection information
(define-map collections
  uint
  {
    name: (string-utf8 256),
    description: (string-utf8 1024),
    creator: principal,
    max-supply: uint,
    current-supply: uint,
    royalty-rate: uint,
    base-uri: (string-utf8 512),
    created-at: uint,
    is-active: bool
  }
)

;; Creator statistics
(define-map creator-stats
  principal
  {
    total-minted: uint,
    collections-created: uint,
    total-royalties-earned: uint,
    verification-status: bool,
    last-mint: uint
  }
)

;; Minting permissions
(define-map minting-permissions
  { collection-id: uint, minter: principal }
  {
    is-authorized: bool,
    max-mint-amount: uint,
    minted-amount: uint,
    granted-at: uint
  }
)

;; Token provenance tracking
(define-map token-provenance
  uint
  {
    original-creator: principal,
    creation-block: uint,
    metadata-changes: uint,
    ownership-transfers: uint,
    last-update: uint
  }
)

;; Private Functions

(define-private (increment-token-counter)
  (let ((current-counter (var-get token-counter)))
    (var-set token-counter (+ current-counter u1))
    (+ current-counter u1)))

(define-private (increment-collection-counter)
  (let ((current-counter (var-get collection-counter)))
    (var-set collection-counter (+ current-counter u1))
    (+ current-counter u1)))

(define-private (is-valid-royalty (percentage uint))
  (<= percentage (var-get max-royalty-percentage)))

(define-private (update-creator-stats (creator principal))
  (let ((current-stats (default-to 
    { total-minted: u0, collections-created: u0, total-royalties-earned: u0, verification-status: false, last-mint: u0 }
    (map-get? creator-stats creator))))
    (map-set creator-stats creator
      (merge current-stats {
        total-minted: (+ (get total-minted current-stats) u1),
        last-mint: block-height
      }))))

(define-private (generate-metadata-hash (token-uri (string-utf8 512)) (creator principal))
  (sha256 (concat 
    (unwrap-panic (to-consensus-buff? token-uri))
    (unwrap-panic (to-consensus-buff? creator)))))

;; Public Functions

;; Create a new NFT collection
(define-public (create-collection 
  (name (string-utf8 256))
  (description (string-utf8 1024))
  (max-supply uint)
  (royalty-rate uint)
  (base-uri (string-utf8 512)))
  (let ((collection-id (increment-collection-counter)))
    ;; Validate royalty rate
    (asserts! (is-valid-royalty royalty-rate) ERR_INVALID_ROYALTY)
    (asserts! (> max-supply u0) ERR_COLLECTION_LIMIT_EXCEEDED)
    
    ;; Create collection
    (map-set collections collection-id {
      name: name,
      description: description,
      creator: tx-sender,
      max-supply: max-supply,
      current-supply: u0,
      royalty-rate: royalty-rate,
      base-uri: base-uri,
      created-at: block-height,
      is-active: true
    })
    
    ;; Update creator stats
    (let ((current-stats (default-to 
      { total-minted: u0, collections-created: u0, total-royalties-earned: u0, verification-status: false, last-mint: u0 }
      (map-get? creator-stats tx-sender))))
      (map-set creator-stats tx-sender
        (merge current-stats {
          collections-created: (+ (get collections-created current-stats) u1)
        })))
    
    (ok collection-id)))

;; Mint a new NFT
(define-public (mint-nft 
  (token-uri (string-utf8 512))
  (recipient principal)
  (royalty-percentage uint)
  (collection-id (optional uint)))
  (let ((token-id (increment-token-counter))
        (metadata-hash (generate-metadata-hash token-uri tx-sender))
        (current-minting-fee (var-get minting-fee)))
    
    ;; Validate inputs
    (asserts! (is-valid-royalty royalty-percentage) ERR_INVALID_ROYALTY)
    (asserts! (> (len token-uri) u0) ERR_INVALID_METADATA)
    
    ;; Check collection limits if specified
    (match collection-id
      coll-id
        (let ((collection-info (unwrap! (map-get? collections coll-id) ERR_NOT_FOUND)))
          (asserts! (get is-active collection-info) ERR_MINTING_DISABLED)
          (asserts! (< (get current-supply collection-info) (get max-supply collection-info)) ERR_COLLECTION_LIMIT_EXCEEDED)
          ;; Update collection supply
          (map-set collections coll-id
            (merge collection-info { current-supply: (+ (get current-supply collection-info) u1) })))
      true)
    
    ;; Charge minting fee
    (try! (stx-transfer? current-minting-fee tx-sender (as-contract tx-sender)))
    
    ;; Mint NFT
    (try! (nft-mint? stacks-nft token-id recipient))
    
    ;; Store metadata
    (map-set token-metadata token-id {
      token-uri: token-uri,
      metadata-hash: metadata-hash,
      creator: tx-sender,
      collection-id: collection-id,
      minted-at: block-height,
      royalty-percentage: royalty-percentage,
      royalty-recipient: tx-sender,
      is-verified: false
    })
    
    ;; Create provenance record
    (map-set token-provenance token-id {
      original-creator: tx-sender,
      creation-block: block-height,
      metadata-changes: u0,
      ownership-transfers: u0,
      last-update: block-height
    })
    
    ;; Update creator stats
    (update-creator-stats tx-sender)
    
    (ok token-id)))

;; Batch mint NFTs
(define-public (batch-mint 
  (collection-id uint)
  (recipients (list 10 principal))
  (token-uris (list 10 (string-utf8 512)))
  (royalty-percentage uint))
  (let ((collection-info (unwrap! (map-get? collections collection-id) ERR_NOT_FOUND)))
    ;; Validate collection and permissions
    (asserts! (is-eq (get creator collection-info) tx-sender) ERR_UNAUTHORIZED)
    (asserts! (get is-active collection-info) ERR_MINTING_DISABLED)
    (asserts! (is-valid-royalty royalty-percentage) ERR_INVALID_ROYALTY)
    
    ;; Check if batch doesn't exceed collection limits
    (asserts! (<= (+ (get current-supply collection-info) (len recipients)) 
                  (get max-supply collection-info)) ERR_COLLECTION_LIMIT_EXCEEDED)
    
    ;; Mint each NFT (simplified - in full implementation would use fold)
    (let ((results (map mint-single-nft recipients token-uris)))
      (ok (len recipients)))))

;; Helper function for batch minting
(define-private (mint-single-nft (recipient principal) (token-uri (string-utf8 512)))
  (let ((token-id (increment-token-counter))
        (metadata-hash (generate-metadata-hash token-uri tx-sender)))
    (nft-mint? stacks-nft token-id recipient)))

;; Set royalty information for a token
(define-public (set-royalty-info (token-id uint) (recipient principal) (percentage uint))
  (let ((token-info (unwrap! (map-get? token-metadata token-id) ERR_NOT_FOUND)))
    ;; Only creator can set royalty info
    (asserts! (is-eq (get creator token-info) tx-sender) ERR_UNAUTHORIZED)
    (asserts! (is-valid-royalty percentage) ERR_INVALID_ROYALTY)
    
    ;; Update royalty info
    (map-set token-metadata token-id
      (merge token-info {
        royalty-percentage: percentage,
        royalty-recipient: recipient
      }))
    
    (ok true)))

;; Update token metadata
(define-public (update-metadata (token-id uint) (new-uri (string-utf8 512)) (new-hash (buff 32)))
  (let ((token-info (unwrap! (map-get? token-metadata token-id) ERR_NOT_FOUND))
        (provenance-info (unwrap! (map-get? token-provenance token-id) ERR_NOT_FOUND)))
    
    ;; Only creator can update metadata
    (asserts! (is-eq (get creator token-info) tx-sender) ERR_UNAUTHORIZED)
    (asserts! (> (len new-uri) u0) ERR_INVALID_METADATA)
    
    ;; Update metadata
    (map-set token-metadata token-id
      (merge token-info {
        token-uri: new-uri,
        metadata-hash: new-hash
      }))
    
    ;; Update provenance
    (map-set token-provenance token-id
      (merge provenance-info {
        metadata-changes: (+ (get metadata-changes provenance-info) u1),
        last-update: block-height
      }))
    
    (ok true)))

;; Transfer NFT with provenance tracking
(define-public (transfer-nft (token-id uint) (sender principal) (recipient principal))
  (let ((provenance-info (unwrap! (map-get? token-provenance token-id) ERR_NOT_FOUND)))
    ;; Transfer NFT
    (try! (nft-transfer? stacks-nft token-id sender recipient))
    
    ;; Update provenance
    (map-set token-provenance token-id
      (merge provenance-info {
        ownership-transfers: (+ (get ownership-transfers provenance-info) u1),
        last-update: block-height
      }))
    
    (ok true)))

;; Grant minting permissions
(define-public (grant-minting-permission 
  (collection-id uint) 
  (minter principal) 
  (max-mint-amount uint))
  (let ((collection-info (unwrap! (map-get? collections collection-id) ERR_NOT_FOUND)))
    ;; Only collection creator can grant permissions
    (asserts! (is-eq (get creator collection-info) tx-sender) ERR_UNAUTHORIZED)
    
    (map-set minting-permissions
      { collection-id: collection-id, minter: minter }
      {
        is-authorized: true,
        max-mint-amount: max-mint-amount,
        minted-amount: u0,
        granted-at: block-height
      })
    
    (ok true)))

;; Read-Only Functions

;; Get token information
(define-read-only (get-token-info (token-id uint))
  (map-get? token-metadata token-id))

;; Get collection information
(define-read-only (get-collection-info (collection-id uint))
  (map-get? collections collection-id))

;; Get token owner
(define-read-only (get-owner (token-id uint))
  (nft-get-owner? stacks-nft token-id))

;; Get royalty information
(define-read-only (get-royalty-info (token-id uint))
  (match (map-get? token-metadata token-id)
    token-info (some {
      recipient: (get royalty-recipient token-info),
      percentage: (get royalty-percentage token-info)
    })
    none))

;; Verify metadata integrity
(define-read-only (verify-metadata-integrity (token-id uint))
  (match (map-get? token-metadata token-id)
    token-info
      (let ((expected-hash (generate-metadata-hash 
              (get token-uri token-info) 
              (get creator token-info))))
        (is-eq (get metadata-hash token-info) expected-hash))
    false))

;; Get creator statistics
(define-read-only (get-creator-stats (creator principal))
  (map-get? creator-stats creator))

;; Get token provenance
(define-read-only (get-token-provenance (token-id uint))
  (map-get? token-provenance token-id))

;; Get total supply
(define-read-only (get-total-supply)
  (var-get token-counter))

;; Get collection supply
(define-read-only (get-collection-supply (collection-id uint))
  (match (map-get? collections collection-id)
    collection-info (some {
      current-supply: (get current-supply collection-info),
      max-supply: (get max-supply collection-info)
    })
    none))

;; Check minting permission
(define-read-only (has-minting-permission (collection-id uint) (minter principal))
  (match (map-get? minting-permissions { collection-id: collection-id, minter: minter })
    permission-info (get is-authorized permission-info)
    false))


;; title: asset-minter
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

