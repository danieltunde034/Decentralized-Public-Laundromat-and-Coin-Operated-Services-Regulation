;; Customer Dispute Resolution Contract
;; Handles complaints about machine malfunctions and refund requests

;; Constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-NOT-AUTHORIZED (err u500))
(define-constant ERR-DISPUTE-NOT-FOUND (err u501))
(define-constant ERR-INVALID-DISPUTE-TYPE (err u502))
(define-constant ERR-DISPUTE-ALREADY-RESOLVED (err u503))
(define-constant ERR-INSUFFICIENT-EVIDENCE (err u504))
(define-constant ERR-INVALID-REFUND-AMOUNT (err u505))

;; Data Variables
(define-data-var next-dispute-id uint u1)
(define-data-var arbitration-fee uint u100000) ;; 0.1 STX in microSTX
(define-data-var max-refund-amount uint u10000000) ;; 10 STX max refund

;; Data Maps
(define-map disputes
  { dispute-id: uint }
  {
    customer: principal,
    facility-id: uint,
    machine-id: uint,
    dispute-type: (string-ascii 30),
    description: (string-ascii 500),
    amount-claimed: uint,
    evidence-hash: (string-ascii 64),
    filing-date: uint,
    status: (string-ascii 20),
    assigned-arbitrator: (optional principal),
    resolution-date: uint,
    refund-amount: uint
  }
)

(define-map arbitrators
  { arbitrator: principal }
  {
    certification-date: uint,
    cases-handled: uint,
    success-rate: uint,
    active: bool,
    specializations: (list 3 (string-ascii 30))
  }
)

(define-map dispute-evidence
  { dispute-id: uint, evidence-id: uint }
  {
    submitter: principal,
    evidence-type: (string-ascii 30),
    description: (string-ascii 300),
    hash: (string-ascii 64),
    submission-date: uint,
    verified: bool
  }
)

(define-map arbitration-decisions
  { dispute-id: uint }
  {
    arbitrator: principal,
    decision-date: uint,
    ruling: (string-ascii 20),
    reasoning: (string-ascii 500),
    refund-awarded: uint,
    penalty-assessed: uint,
    appeal-allowed: bool
  }
)

(define-map facility-dispute-history
  { facility-id: uint }
  {
    total-disputes: uint,
    resolved-disputes: uint,
    total-refunds-paid: uint,
    dispute-rate: uint,
    last-dispute-date: uint
  }
)

;; Read-only functions
(define-read-only (get-dispute (dispute-id uint))
  (map-get? disputes { dispute-id: dispute-id })
)

(define-read-only (get-arbitrator-info (arbitrator principal))
  (map-get? arbitrators { arbitrator: arbitrator })
)

(define-read-only (get-dispute-evidence (dispute-id uint) (evidence-id uint))
  (map-get? dispute-evidence { dispute-id: dispute-id, evidence-id: evidence-id })
)

(define-read-only (get-arbitration-decision (dispute-id uint))
  (map-get? arbitration-decisions { dispute-id: dispute-id })
)

(define-read-only (get-facility-dispute-history (facility-id uint))
  (map-get? facility-dispute-history { facility-id: facility-id })
)

(define-read-only (is-arbitrator-active (arbitrator principal))
  (match (map-get? arbitrators { arbitrator: arbitrator })
    arb-info (get active arb-info)
    false
  )
)

(define-read-only (get-arbitration-fee)
  (var-get arbitration-fee)
)

;; Public functions
(define-public (file-dispute (facility-id uint) (machine-id uint) (dispute-type (string-ascii 30)) (description (string-ascii 500)) (amount-claimed uint) (evidence-hash (string-ascii 64)))
  (let (
    (dispute-id (var-get next-dispute-id))
  )
    (asserts! (or (is-eq dispute-type "malfunction")
                  (is-eq dispute-type "overcharge")
                  (is-eq dispute-type "service-failure")
                  (is-eq dispute-type "safety-issue")) ERR-INVALID-DISPUTE-TYPE)
    (asserts! (<= amount-claimed (var-get max-refund-amount)) ERR-INVALID-REFUND-AMOUNT)
    (asserts! (> (len evidence-hash) u0) ERR-INSUFFICIENT-EVIDENCE)

    ;; Create dispute record
    (map-set disputes
      { dispute-id: dispute-id }
      {
        customer: tx-sender,
        facility-id: facility-id,
        machine-id: machine-id,
        dispute-type: dispute-type,
        description: description,
        amount-claimed: amount-claimed,
        evidence-hash: evidence-hash,
        filing-date: block-height,
        status: "filed",
        assigned-arbitrator: none,
        resolution-date: u0,
        refund-amount: u0
      }
    )

    ;; Update facility dispute history
    (match (map-get? facility-dispute-history { facility-id: facility-id })
      history (map-set facility-dispute-history
                { facility-id: facility-id }
                (merge history {
                  total-disputes: (+ (get total-disputes history) u1),
                  last-dispute-date: block-height
                }))
      (map-set facility-dispute-history
        { facility-id: facility-id }
        {
          total-disputes: u1,
          resolved-disputes: u0,
          total-refunds-paid: u0,
          dispute-rate: u0,
          last-dispute-date: block-height
        })
    )

    ;; Increment dispute ID counter
    (var-set next-dispute-id (+ dispute-id u1))

    (ok dispute-id)
  )
)

(define-public (assign-arbitrator (dispute-id uint) (arbitrator principal))
  (let (
    (dispute (unwrap! (map-get? disputes { dispute-id: dispute-id }) ERR-DISPUTE-NOT-FOUND))
    (arb-info (unwrap! (map-get? arbitrators { arbitrator: arbitrator }) (err u506)))
  )
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
    (asserts! (get active arb-info) (err u507))
    (asserts! (is-eq (get status dispute) "filed") (err u508))

    ;; Assign arbitrator
    (map-set disputes
      { dispute-id: dispute-id }
      (merge dispute {
        status: "under-review",
        assigned-arbitrator: (some arbitrator)
      })
    )

    (ok true)
  )
)

(define-public (submit-evidence (dispute-id uint) (evidence-type (string-ascii 30)) (description (string-ascii 300)) (hash (string-ascii 64)))
  (let (
    (dispute (unwrap! (map-get? disputes { dispute-id: dispute-id }) ERR-DISPUTE-NOT-FOUND))
    (evidence-id block-height)
  )
    (asserts! (or (is-eq tx-sender (get customer dispute))
                  (is-eq tx-sender CONTRACT-OWNER)) ERR-NOT-AUTHORIZED)
    (asserts! (not (is-eq (get status dispute) "resolved")) ERR-DISPUTE-ALREADY-RESOLVED)

    ;; Record evidence
    (map-set dispute-evidence
      { dispute-id: dispute-id, evidence-id: evidence-id }
      {
        submitter: tx-sender,
        evidence-type: evidence-type,
        description: description,
        hash: hash,
        submission-date: block-height,
        verified: false
      }
    )

    (ok evidence-id)
  )
)

(define-public (make-arbitration-decision (dispute-id uint) (ruling (string-ascii 20)) (reasoning (string-ascii 500)) (refund-awarded uint))
  (let (
    (dispute (unwrap! (map-get? disputes { dispute-id: dispute-id }) ERR-DISPUTE-NOT-FOUND))
    (arbitrator-check (unwrap! (get assigned-arbitrator dispute) (err u509)))
  )
    (asserts! (is-eq tx-sender arbitrator-check) ERR-NOT-AUTHORIZED)
    (asserts! (is-eq (get status dispute) "under-review") ERR-DISPUTE-ALREADY-RESOLVED)
    (asserts! (<= refund-awarded (get amount-claimed dispute)) ERR-INVALID-REFUND-AMOUNT)
    (asserts! (or (is-eq ruling "approved") (is-eq ruling "denied") (is-eq ruling "partial")) (err u510))

    ;; Record arbitration decision
    (map-set arbitration-decisions
      { dispute-id: dispute-id }
      {
        arbitrator: tx-sender,
        decision-date: block-height,
        ruling: ruling,
        reasoning: reasoning,
        refund-awarded: refund-awarded,
        penalty-assessed: u0,
        appeal-allowed: false
      }
    )

    ;; Update dispute status
    (map-set disputes
      { dispute-id: dispute-id }
      (merge dispute {
        status: "resolved",
        resolution-date: block-height,
        refund-amount: refund-awarded
      })
    )

    ;; Update arbitrator stats
    (match (map-get? arbitrators { arbitrator: tx-sender })
      arb-info (map-set arbitrators
                 { arbitrator: tx-sender }
                 (merge arb-info {
                   cases-handled: (+ (get cases-handled arb-info) u1)
                 }))
      false
    )

    ;; Update facility dispute history
    (match (map-get? facility-dispute-history { facility-id: (get facility-id dispute) })
      history (map-set facility-dispute-history
                { facility-id: (get facility-id dispute) }
                (merge history {
                  resolved-disputes: (+ (get resolved-disputes history) u1),
                  total-refunds-paid: (+ (get total-refunds-paid history) refund-awarded)
                }))
      false
    )

    (ok refund-awarded)
  )
)

(define-public (process-refund (dispute-id uint))
  (let (
    (dispute (unwrap! (map-get? disputes { dispute-id: dispute-id }) ERR-DISPUTE-NOT-FOUND))
    (decision (unwrap! (map-get? arbitration-decisions { dispute-id: dispute-id }) (err u511)))
    (refund-amount (get refund-awarded decision))
  )
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
    (asserts! (is-eq (get status dispute) "resolved") (err u512))
    (asserts! (> refund-amount u0) ERR-INVALID-REFUND-AMOUNT)

    ;; Transfer refund to customer
    (try! (stx-transfer? refund-amount CONTRACT-OWNER (get customer dispute)))

    (ok true)
  )
)

(define-public (certify-arbitrator (arbitrator principal) (specializations (list 3 (string-ascii 30))))
  (begin
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)

    (map-set arbitrators
      { arbitrator: arbitrator }
      {
        certification-date: block-height,
        cases-handled: u0,
        success-rate: u0,
        active: true,
        specializations: specializations
      }
    )

    (ok true)
  )
)

(define-public (update-max-refund (new-max uint))
  (begin
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
    (var-set max-refund-amount new-max)
    (ok true)
  )
)
