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
