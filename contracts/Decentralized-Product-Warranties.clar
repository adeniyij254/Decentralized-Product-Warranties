(define-non-fungible-token warranty-nft uint)

(define-data-var warranty-counter uint u0)

(define-map warranties
  uint
  {
    brand: principal,
    product-id: (string-ascii 64),
    product-name: (string-ascii 128),
    purchase-date: uint,
    warranty-period: uint,
    terms: (string-ascii 256),
    is-active: bool,
    claim-count: uint,
    max-claims: uint
  }
)

(define-map warranty-claims
  uint
  {
    warranty-id: uint,
    claim-date: uint,
    claim-type: (string-ascii 64),
    description: (string-ascii 256),
    status: (string-ascii 32),
    resolution: (string-ascii 256)
  }
)

(define-data-var claim-counter uint u0)

(define-map authorized-brands principal bool)

(define-data-var contract-owner principal tx-sender)

(define-constant ERR-NOT-AUTHORIZED (err u100))
(define-constant ERR-WARRANTY-NOT-FOUND (err u101))
(define-constant ERR-WARRANTY-EXPIRED (err u102))
(define-constant ERR-WARRANTY-INACTIVE (err u103))
(define-constant ERR-MAX-CLAIMS-REACHED (err u104))
(define-constant ERR-NOT-OWNER (err u105))
(define-constant ERR-CLAIM-NOT-FOUND (err u106))
(define-constant ERR-INVALID-PERIOD (err u107))
(define-constant ERR-BRAND-NOT-AUTHORIZED (err u108))

(define-public (authorize-brand (brand principal))
  (begin
    (asserts! (is-eq tx-sender (var-get contract-owner)) ERR-NOT-AUTHORIZED)
    (map-set authorized-brands brand true)
    (ok true)
  )
)

(define-public (revoke-brand (brand principal))
  (begin
    (asserts! (is-eq tx-sender (var-get contract-owner)) ERR-NOT-AUTHORIZED)
    (map-delete authorized-brands brand)
    (ok true)
  )
)

(define-public (issue-warranty 
  (customer principal)
  (product-id (string-ascii 64))
  (product-name (string-ascii 128))
  (warranty-period uint)
  (terms (string-ascii 256))
  (max-claims uint)
)
  (let
    (
      (warranty-id (+ (var-get warranty-counter) u1))
      (current-block stacks-block-height)
    )
    (asserts! (default-to false (map-get? authorized-brands tx-sender)) ERR-BRAND-NOT-AUTHORIZED)
    (asserts! (> warranty-period u0) ERR-INVALID-PERIOD)
    (try! (nft-mint? warranty-nft warranty-id customer))
    (map-set warranties warranty-id
      {
        brand: tx-sender,
        product-id: product-id,
        product-name: product-name,
        purchase-date: current-block,
        warranty-period: warranty-period,
        terms: terms,
        is-active: true,
        claim-count: u0,
        max-claims: max-claims
      }
    )
    (var-set warranty-counter warranty-id)
    (ok warranty-id)
  )
)

(define-public (file-claim 
  (warranty-id uint)
  (claim-type (string-ascii 64))
  (description (string-ascii 256))
)
  (let
    (
      (warranty (unwrap! (map-get? warranties warranty-id) ERR-WARRANTY-NOT-FOUND))
      (claim-id (+ (var-get claim-counter) u1))
      (current-block stacks-block-height)
      (expiry-block (+ (get purchase-date warranty) (get warranty-period warranty)))
    )
    (asserts! (is-eq (some tx-sender) (nft-get-owner? warranty-nft warranty-id)) ERR-NOT-OWNER)
    (asserts! (get is-active warranty) ERR-WARRANTY-INACTIVE)
    (asserts! (<= current-block expiry-block) ERR-WARRANTY-EXPIRED)
    (asserts! (< (get claim-count warranty) (get max-claims warranty)) ERR-MAX-CLAIMS-REACHED)
    (map-set warranty-claims claim-id
      {
        warranty-id: warranty-id,
        claim-date: current-block,
        claim-type: claim-type,
        description: description,
        status: "pending",
        resolution: ""
      }
    )
    (map-set warranties warranty-id
      (merge warranty { claim-count: (+ (get claim-count warranty) u1) })
    )
    (var-set claim-counter claim-id)
    (ok claim-id)
  )
)

(define-public (process-claim 
  (claim-id uint)
  (status (string-ascii 32))
  (resolution (string-ascii 256))
)
  (let
    (
      (claim (unwrap! (map-get? warranty-claims claim-id) ERR-CLAIM-NOT-FOUND))
      (warranty (unwrap! (map-get? warranties (get warranty-id claim)) ERR-WARRANTY-NOT-FOUND))
    )
    (asserts! (is-eq tx-sender (get brand warranty)) ERR-NOT-AUTHORIZED)
    (map-set warranty-claims claim-id
      (merge claim { status: status, resolution: resolution })
    )
    (ok true)
  )
)

(define-public (deactivate-warranty (warranty-id uint))
  (let
    (
      (warranty (unwrap! (map-get? warranties warranty-id) ERR-WARRANTY-NOT-FOUND))
    )
    (asserts! (is-eq tx-sender (get brand warranty)) ERR-NOT-AUTHORIZED)
    (map-set warranties warranty-id
      (merge warranty { is-active: false })
    )
    (ok true)
  )
)

(define-public (transfer-warranty (warranty-id uint) (new-owner principal))
  (begin
    (asserts! (is-eq (some tx-sender) (nft-get-owner? warranty-nft warranty-id)) ERR-NOT-OWNER)
    (try! (nft-transfer? warranty-nft warranty-id tx-sender new-owner))
    (ok true)
  )
)

(define-read-only (get-warranty (warranty-id uint))
  (map-get? warranties warranty-id)
)

(define-read-only (get-claim (claim-id uint))
  (map-get? warranty-claims claim-id)
)

(define-read-only (is-warranty-valid (warranty-id uint))
  (match (map-get? warranties warranty-id)
    warranty
    (let
      (
        (current-block stacks-block-height)
        (expiry-block (+ (get purchase-date warranty) (get warranty-period warranty)))
      )
      (and 
        (get is-active warranty)
        (<= current-block expiry-block)
      )
    )
    false
  )
)

(define-read-only (get-warranty-expiry (warranty-id uint))
  (match (map-get? warranties warranty-id)
    warranty (some (+ (get purchase-date warranty) (get warranty-period warranty)))
    none
  )
)

(define-read-only (get-remaining-claims (warranty-id uint))
  (match (map-get? warranties warranty-id)
    warranty (some (- (get max-claims warranty) (get claim-count warranty)))
    none
  )
)

(define-read-only (is-brand-authorized (brand principal))
  (default-to false (map-get? authorized-brands brand))
)

(define-read-only (get-warranty-owner (warranty-id uint))
  (nft-get-owner? warranty-nft warranty-id)
)

(define-read-only (get-contract-owner)
  (var-get contract-owner)
)

(define-read-only (get-warranty-count)
  (var-get warranty-counter)
)

(define-read-only (get-claim-count)
  (var-get claim-counter)
)

(define-map repair-records
  uint
  {
    warranty-id: uint,
    repair-date: uint,
    repair-type: (string-ascii 64),
    description: (string-ascii 256),
    cost: uint,
    parts-replaced: (string-ascii 128),
    technician: principal
  }
)

(define-data-var repair-counter uint u0)

(define-constant ERR-REPAIR-NOT-FOUND (err u109))
(define-constant ERR-INVALID-COST (err u110))

(define-public (record-repair
  (warranty-id uint)
  (repair-type (string-ascii 64))
  (description (string-ascii 256))
  (cost uint)
  (parts-replaced (string-ascii 128))
)
  (let
    (
      (warranty (unwrap! (map-get? warranties warranty-id) ERR-WARRANTY-NOT-FOUND))
      (repair-id (+ (var-get repair-counter) u1))
      (current-block stacks-block-height)
    )
    (asserts! (is-eq tx-sender (get brand warranty)) ERR-NOT-AUTHORIZED)
    (map-set repair-records repair-id
      {
        warranty-id: warranty-id,
        repair-date: current-block,
        repair-type: repair-type,
        description: description,
        cost: cost,
        parts-replaced: parts-replaced,
        technician: tx-sender
      }
    )
    (var-set repair-counter repair-id)
    (ok repair-id)
  )
)

(define-read-only (get-repair-record (repair-id uint))
  (map-get? repair-records repair-id)
)

(define-read-only (get-warranty-repair-count (warranty-id uint))
  (fold count-repairs (list u1 u2 u3 u4 u5 u6 u7 u8 u9 u10 u11 u12 u13 u14 u15 u16 u17 u18 u19 u20) u0)
)

(define-private (count-repairs (repair-id uint) (count uint))
  (if (is-some (get-repair-for-warranty repair-id))
    (+ count u1)
    count
  )
)

(define-read-only (get-repair-for-warranty (repair-id uint))
  (map-get? repair-records repair-id)
)

(define-read-only (get-total-repair-cost (warranty-id uint))
  (fold sum-repair-costs (list u1 u2 u3 u4 u5 u6 u7 u8 u9 u10 u11 u12 u13 u14 u15 u16 u17 u18 u19 u20) u0)
)

(define-private (sum-repair-costs (repair-id uint) (total uint))
  (match (map-get? repair-records repair-id)
    repair (if (is-eq (get warranty-id repair) (var-get warranty-counter)) (+ total (get cost repair)) total)
    total
  )
)

(define-read-only (get-repair-count)
  (var-get repair-counter)
)


(define-map warranty-extensions
  uint
  {
    extension-type: (string-ascii 32),
    extended-period: uint,
    granted-date: uint,
    granted-by: principal,
    reason: (string-ascii 128)
  }
)

(define-map customer-loyalty
  principal
  {
    warranty-count: uint,
    loyalty-tier: (string-ascii 16),
    total-extensions: uint
  }
)

(define-data-var extension-counter uint u0)

(define-constant ERR-EXTENSION-EXISTS (err u111))
(define-constant ERR-INVALID-EXTENSION (err u112))

(define-public (grant-loyalty-extension (warranty-id uint) (extension-type (string-ascii 32)))
  (let
    (
      (warranty (unwrap! (map-get? warranties warranty-id) ERR-WARRANTY-NOT-FOUND))
      (owner (unwrap! (nft-get-owner? warranty-nft warranty-id) ERR-WARRANTY-NOT-FOUND))
      (loyalty (default-to {warranty-count: u0, loyalty-tier: "bronze", total-extensions: u0} 
                           (map-get? customer-loyalty owner)))
      (extension-id (+ (var-get extension-counter) u1))
      (extension-period (calculate-extension-period (get warranty-count loyalty) extension-type))
    )
    (asserts! (is-eq tx-sender (get brand warranty)) ERR-NOT-AUTHORIZED)
    (asserts! (is-none (map-get? warranty-extensions warranty-id)) ERR-EXTENSION-EXISTS)
    (asserts! (> extension-period u0) ERR-INVALID-EXTENSION)
    
    (map-set warranty-extensions warranty-id
      {
        extension-type: extension-type,
        extended-period: extension-period,
        granted-date: stacks-block-height,
        granted-by: tx-sender,
        reason: (get-extension-reason (get warranty-count loyalty))
      }
    )
    
    (map-set customer-loyalty owner
      (merge loyalty {
        warranty-count: (+ (get warranty-count loyalty) u1),
        loyalty-tier: (get-loyalty-tier (+ (get warranty-count loyalty) u1)),
        total-extensions: (+ (get total-extensions loyalty) u1)
      })
    )
    
    (var-set extension-counter extension-id)
    (ok extension-period)
  )
)

(define-private (calculate-extension-period (warranty-count uint) (extension-type (string-ascii 32)))
  (if (is-eq extension-type "loyalty")
    (if (>= warranty-count u5) u26280 
        (if (>= warranty-count u3) u17520 
            (if (>= warranty-count u1) u8760 u0)))
    u0)
)

(define-private (get-loyalty-tier (warranty-count uint))
  (if (>= warranty-count u10) "platinum"
      (if (>= warranty-count u5) "gold"
          (if (>= warranty-count u3) "silver" "bronze")))
)

(define-private (get-extension-reason (warranty-count uint))
  (if (>= warranty-count u5) "VIP customer loyalty bonus"
      (if (>= warranty-count u3) "Premium customer extension"
          "Loyalty program benefit"))
)

(define-read-only (get-extended-expiry (warranty-id uint))
  (match (map-get? warranties warranty-id)
    warranty
    (match (map-get? warranty-extensions warranty-id)
      extension
      (some (+ (+ (get purchase-date warranty) (get warranty-period warranty))
               (get extended-period extension)))
      (some (+ (get purchase-date warranty) (get warranty-period warranty))))
    none
  )
)

(define-read-only (get-customer-loyalty (customer principal))
  (map-get? customer-loyalty customer)
)

(define-read-only (get-warranty-extension (warranty-id uint))
  (map-get? warranty-extensions warranty-id)
)


(define-map warranty-listings
  uint
  {
    warranty-id: uint,
    seller: principal,
    price: uint,
    listing-date: uint,
    is-active: bool
  }
)

(define-map marketplace-bids
  uint
  {
    listing-id: uint,
    bidder: principal,
    bid-amount: uint,
    bid-date: uint
  }
)

(define-data-var listing-counter uint u0)
(define-data-var bid-counter uint u0)

(define-constant ERR-LISTING-NOT-FOUND (err u200))
(define-constant ERR-INVALID-PRICE (err u201))
(define-constant ERR-LISTING-INACTIVE (err u202))
(define-constant ERR-INSUFFICIENT-PAYMENT (err u203))
(define-constant ERR-BID-TOO-LOW (err u204))

(define-public (list-warranty (warranty-id uint) (price uint))
  (let
    (
      (warranty (unwrap! (map-get? warranties warranty-id) ERR-WARRANTY-NOT-FOUND))
      (listing-id (+ (var-get listing-counter) u1))
    )
    (asserts! (is-eq (some tx-sender) (nft-get-owner? warranty-nft warranty-id)) ERR-NOT-OWNER)
    (asserts! (is-warranty-valid warranty-id) ERR-WARRANTY-EXPIRED)
    (asserts! (> price u0) ERR-INVALID-PRICE)
    
    (map-set warranty-listings listing-id
      {
        warranty-id: warranty-id,
        seller: tx-sender,
        price: price,
        listing-date: stacks-block-height,
        is-active: true
      }
    )
    (var-set listing-counter listing-id)
    (ok listing-id)
  )
)

(define-public (purchase-warranty (listing-id uint))
  (let
    (
      (listing (unwrap! (map-get? warranty-listings listing-id) ERR-LISTING-NOT-FOUND))
      (warranty-id (get warranty-id listing))
    )
    (asserts! (get is-active listing) ERR-LISTING-INACTIVE)
    (asserts! (is-warranty-valid warranty-id) ERR-WARRANTY-EXPIRED)
    
    (try! (stx-transfer? (get price listing) tx-sender (get seller listing)))
    (try! (nft-transfer? warranty-nft warranty-id (get seller listing) tx-sender))
    
    (map-set warranty-listings listing-id
      (merge listing { is-active: false })
    )
    (ok warranty-id)
  )
)

(define-public (cancel-listing (listing-id uint))
  (let
    (
      (listing (unwrap! (map-get? warranty-listings listing-id) ERR-LISTING-NOT-FOUND))
    )
    (asserts! (is-eq tx-sender (get seller listing)) ERR-NOT-AUTHORIZED)
    (asserts! (get is-active listing) ERR-LISTING-INACTIVE)
    
    (map-set warranty-listings listing-id
      (merge listing { is-active: false })
    )
    (ok true)
  )
)

(define-read-only (get-warranty-listing (listing-id uint))
  (map-get? warranty-listings listing-id)
)

(define-read-only (get-marketplace-stats)
  {
    total-listings: (var-get listing-counter),
    total-bids: (var-get bid-counter)
  }
)


(define-map warranty-ratings
  uint
  {
    warranty-id: uint,
    rater: principal,
    service-rating: uint,
    response-time-rating: uint,
    overall-satisfaction: uint,
    comment: (string-ascii 256),
    rating-date: uint,
    verified-purchase: bool
  }
)

(define-map brand-reputation
  principal
  {
    total-ratings: uint,
    average-service: uint,
    average-response-time: uint,
    average-satisfaction: uint,
    reputation-score: uint,
    last-updated: uint
  }
)

(define-data-var rating-counter uint u0)

(define-constant ERR-ALREADY-RATED (err u300))
(define-constant ERR-INVALID-RATING (err u301))
(define-constant ERR-CLAIM-NOT-PROCESSED (err u302))
(define-constant ERR-NO-REPUTATION (err u303))

(define-public (submit-warranty-rating
  (warranty-id uint)
  (service-rating uint)
  (response-time-rating uint)
  (overall-satisfaction uint)
  (comment (string-ascii 256))
)
  (let
    (
      (warranty (unwrap! (get-warranty warranty-id) ERR-WARRANTY-NOT-FOUND))
      (rating-id (+ (var-get rating-counter) u1))
      (brand (get brand warranty))
      (existing-reputation (default-to 
        {total-ratings: u0, average-service: u0, average-response-time: u0, 
         average-satisfaction: u0, reputation-score: u0, last-updated: u0}
        (map-get? brand-reputation brand)))
    )
    (asserts! (is-eq (some tx-sender) (get-warranty-owner warranty-id))
              ERR-NOT-OWNER)
    (asserts! (is-none (map-get? warranty-ratings warranty-id)) ERR-ALREADY-RATED)
    (asserts! (and (<= service-rating u5) (>= service-rating u1)) ERR-INVALID-RATING)
    (asserts! (and (<= response-time-rating u5) (>= response-time-rating u1)) ERR-INVALID-RATING)
    (asserts! (and (<= overall-satisfaction u5) (>= overall-satisfaction u1)) ERR-INVALID-RATING)
    
    (map-set warranty-ratings warranty-id
      {
        warranty-id: warranty-id,
        rater: tx-sender,
        service-rating: service-rating,
        response-time-rating: response-time-rating,
        overall-satisfaction: overall-satisfaction,
        comment: comment,
        rating-date: stacks-block-height,
        verified-purchase: true
      }
    )
    
    (let
      (
        (new-total (+ (get total-ratings existing-reputation) u1))
        (new-avg-service (calculate-new-average (get average-service existing-reputation) 
                                                service-rating new-total))
        (new-avg-response (calculate-new-average (get average-response-time existing-reputation) 
                                                 response-time-rating new-total))
        (new-avg-satisfaction (calculate-new-average (get average-satisfaction existing-reputation) 
                                                     overall-satisfaction new-total))
      )
      (map-set brand-reputation brand
        {
          total-ratings: new-total,
          average-service: new-avg-service,
          average-response-time: new-avg-response,
          average-satisfaction: new-avg-satisfaction,
          reputation-score: (calculate-reputation-score new-avg-service new-avg-response new-avg-satisfaction),
          last-updated: stacks-block-height
        }
      )
    )
    
    (var-set rating-counter rating-id)
    (ok rating-id)
  )
)

(define-private (calculate-new-average (current-avg uint) (new-rating uint) (total-count uint))
  (if (is-eq total-count u1)
    new-rating
    (/ (+ (* current-avg (- total-count u1)) new-rating) total-count))
)

(define-private (calculate-reputation-score (service uint) (response uint) (satisfaction uint))
  (/ (+ (* service u40) (* response u30) (* satisfaction u30)) u100)
)

(define-read-only (get-warranty-rating (warranty-id uint))
  (map-get? warranty-ratings warranty-id)
)

(define-read-only (get-brand-reputation (brand principal))
  (map-get? brand-reputation brand)
)

(define-read-only (get-brand-reputation-score (brand principal))
  (match (map-get? brand-reputation brand)
    reputation (some (get reputation-score reputation))
    none
  )
)

(define-read-only (has-warranty-been-rated (warranty-id uint))
  (is-some (map-get? warranty-ratings warranty-id))
)

(define-read-only (get-rating-count)
  (var-get rating-counter)
)