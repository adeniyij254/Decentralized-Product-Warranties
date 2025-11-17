(define-map fraud-flags
  uint
  {
    warranty-id: uint,
    flag-type: (string-ascii 64),
    flag-date: uint,
    severity: uint,
    flagged-by: (string-ascii 32),
    description: (string-ascii 256),
    is-resolved: bool
  }
)

(define-map warranty-fraud-score
  uint
  {
    warranty-id: uint,
    total-flags: uint,
    severity-score: uint,
    risk-level: (string-ascii 16),
    last-updated: uint,
    claim-velocity: uint,
    transfer-count: uint,
    days-since-issue: uint
  }
)

(define-data-var flag-counter uint u0)

(define-constant ERR-WARRANTY-NOT-FOUND (err u101))
(define-constant ERR-NOT-AUTHORIZED (err u100))
(define-constant ERR-FLAG-NOT-FOUND (err u401))
(define-constant ERR-INVALID-SEVERITY (err u402))
(define-constant ERR-ALREADY-RESOLVED (err u403))

(define-public (flag-suspicious-activity
  (warranty-id uint)
  (flag-type (string-ascii 64))
  (severity uint)
  (description (string-ascii 256))
)
  (let
    (
      (flag-id (+ (var-get flag-counter) u1))
      (current-score (default-to 
        {warranty-id: warranty-id, total-flags: u0, severity-score: u0, 
         risk-level: "low", last-updated: u0, claim-velocity: u0, 
         transfer-count: u0, days-since-issue: u0}
        (map-get? warranty-fraud-score warranty-id)))
    )
    (asserts! (and (<= severity u10) (>= severity u1)) ERR-INVALID-SEVERITY)
    
    (map-set fraud-flags flag-id
      {
        warranty-id: warranty-id,
        flag-type: flag-type,
        flag-date: stacks-block-height,
        severity: severity,
        flagged-by: "system",
        description: description,
        is-resolved: false
      }
    )
    
    (let
      (
        (new-total-flags (+ (get total-flags current-score) u1))
        (new-severity (+ (get severity-score current-score) severity))
        (new-risk (calculate-risk-level new-severity new-total-flags))
      )
      (map-set warranty-fraud-score warranty-id
        {
          warranty-id: warranty-id,
          total-flags: new-total-flags,
          severity-score: new-severity,
          risk-level: new-risk,
          last-updated: stacks-block-height,
          claim-velocity: (get claim-velocity current-score),
          transfer-count: (get transfer-count current-score),
          days-since-issue: (get days-since-issue current-score)
        }
      )
    )
    
    (var-set flag-counter flag-id)
    (ok flag-id)
  )
)

(define-public (resolve-fraud-flag (flag-id uint) (resolution-note (string-ascii 256)))
  (let
    (
      (flag (unwrap! (map-get? fraud-flags flag-id) ERR-FLAG-NOT-FOUND))
    )
    (asserts! (not (get is-resolved flag)) ERR-ALREADY-RESOLVED)
    
    (map-set fraud-flags flag-id
      (merge flag { is-resolved: true })
    )
    (ok true)
  )
)

(define-public (update-warranty-metrics
  (warranty-id uint)
  (claim-velocity uint)
  (transfer-count uint)
  (days-since-issue uint)
)
  (let
    (
      (current-score (default-to 
        {warranty-id: warranty-id, total-flags: u0, severity-score: u0, 
         risk-level: "low", last-updated: u0, claim-velocity: u0, 
         transfer-count: u0, days-since-issue: u0}
        (map-get? warranty-fraud-score warranty-id)))
    )
    (map-set warranty-fraud-score warranty-id
      (merge current-score 
        {
          claim-velocity: claim-velocity,
          transfer-count: transfer-count,
          days-since-issue: days-since-issue,
          last-updated: stacks-block-height
        }
      )
    )
    (ok true)
  )
)

(define-private (calculate-risk-level (severity-score uint) (total-flags uint))
  (if (>= severity-score u30) "critical"
      (if (>= severity-score u20) "high"
          (if (>= severity-score u10) "medium" "low")))
)

(define-read-only (get-fraud-flag (flag-id uint))
  (map-get? fraud-flags flag-id)
)

(define-read-only (get-warranty-fraud-score (warranty-id uint))
  (map-get? warranty-fraud-score warranty-id)
)

(define-read-only (get-warranty-risk-level (warranty-id uint))
  (match (map-get? warranty-fraud-score warranty-id)
    score (some (get risk-level score))
    none
  )
)

(define-read-only (is-warranty-high-risk (warranty-id uint))
  (match (map-get? warranty-fraud-score warranty-id)
    score (or (is-eq (get risk-level score) "high") 
              (is-eq (get risk-level score) "critical"))
    false
  )
)

(define-read-only (get-total-fraud-flags)
  (var-get flag-counter)
)
