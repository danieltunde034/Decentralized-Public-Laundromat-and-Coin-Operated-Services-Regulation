;; Coin-Operated Machine Oversight Contract
;; Regulates arcade games, car washes, and other coin-operated businesses

;; Constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-NOT-AUTHORIZED (err u200))
(define-constant ERR-MACHINE-EXISTS (err u201))
(define-constant ERR-MACHINE-NOT-FOUND (err u202))
(define-constant ERR-INVALID-MACHINE-TYPE (err u203))
(define-constant ERR-INSUFFICIENT-PAYMENT (err u204))
(define-constant ERR-INVALID-REVENUE (err u205))

;; Data Variables
(define-data-var next-machine-id uint u1)
(define-data-var registration-fee uint u500000) ;; 0.5 STX in microSTX
(define-data-var revenue-tax-rate uint u5) ;; 5% tax rate

;; Data Maps
(define-map machines
  { machine-id: uint }
  {
    owner: principal,
    machine-type: (string-ascii 30),
    location: (string-ascii 200),
    serial-number: (string-ascii 50),
    registration-date: uint,
    status: (string-ascii 20),
    last-revenue-report: uint,
    total-revenue: uint,
    tax-paid: uint
  }
)

(define-map machine-by-owner
  { owner: principal }
  { machine-ids: (list 20 uint) }
)

(define-map revenue-reports
  { machine-id: uint, report-period: uint }
  {
    revenue-amount: uint,
    report-date: uint,
    tax-amount: uint,
    verified: bool
  }
)

(define-map machine-types
  { type-name: (string-ascii 30) }
  {
    allowed: bool,
    min-age-requirement: uint,
    special-permits-required: bool
  }
)

;; Initialize allowed machine types
(map-set machine-types { type-name: "arcade-game" } { allowed: true, min-age-requirement: u0, special-permits-required: false })
(map-set machine-types { type-name: "car-wash" } { allowed: true, min-age-requirement: u16, special-permits-required: true })
(map-set machine-types { type-name: "vending-machine" } { allowed: true, min-age-requirement: u0, special-permits-required: false })
(map-set machine-types { type-name: "laundry-machine" } { allowed: true, min-age-requirement: u0, special-permits-required: false })
(map-set machine-types { type-name: "photo-booth" } { allowed: true, min-age-requirement: u0, special-permits-required: false })

;; Read-only functions
(define-read-only (get-machine (machine-id uint))
  (map-get? machines { machine-id: machine-id })
)

(define-read-only (get-machines-by-owner (owner principal))
  (map-get? machine-by-owner { owner: owner })
)

(define-read-only (get-registration-fee)
  (var-get registration-fee)
)

(define-read-only (get-revenue-tax-rate)
  (var-get revenue-tax-rate)
)

(define-read-only (is-machine-type-allowed (machine-type (string-ascii 30)))
  (match (map-get? machine-types { type-name: machine-type })
    type-info (get allowed type-info)
    false
  )
)

(define-read-only (get-machine-type-info (machine-type (string-ascii 30)))
  (map-get? machine-types { type-name: machine-type })
)

(define-read-only (get-revenue-report (machine-id uint) (report-period uint))
  (map-get? revenue-reports { machine-id: machine-id, report-period: report-period })
)

;; Public functions
(define-public (register-machine (machine-type (string-ascii 30)) (location (string-ascii 200)) (serial-number (string-ascii 50)))
  (let (
    (machine-id (var-get next-machine-id))
    (type-info (unwrap! (map-get? machine-types { type-name: machine-type }) ERR-INVALID-MACHINE-TYPE))
  )
    (asserts! (get allowed type-info) ERR-INVALID-MACHINE-TYPE)
    (asserts! (>= (stx-get-balance tx-sender) (var-get registration-fee)) ERR-INSUFFICIENT-PAYMENT)

    ;; Transfer registration fee
    (try! (stx-transfer? (var-get registration-fee) tx-sender CONTRACT-OWNER))

    ;; Create machine record
    (map-set machines
      { machine-id: machine-id }
      {
        owner: tx-sender,
        machine-type: machine-type,
        location: location,
        serial-number: serial-number,
        registration-date: block-height,
        status: "active",
        last-revenue-report: u0,
        total-revenue: u0,
        tax-paid: u0
      }
    )

    ;; Update owner's machine list
    (match (map-get? machine-by-owner { owner: tx-sender })
      existing-machines
        (map-set machine-by-owner
          { owner: tx-sender }
          { machine-ids: (unwrap! (as-max-len? (append (get machine-ids existing-machines) machine-id) u20) ERR-MACHINE-EXISTS) }
        )
      (map-set machine-by-owner
        { owner: tx-sender }
        { machine-ids: (list machine-id) }
      )
    )

    ;; Increment machine ID counter
    (var-set next-machine-id (+ machine-id u1))

    (ok machine-id)
  )
)

(define-public (report-revenue (machine-id uint) (revenue-amount uint) (report-period uint))
  (let (
    (machine (unwrap! (map-get? machines { machine-id: machine-id }) ERR-MACHINE-NOT-FOUND))
    (tax-amount (/ (* revenue-amount (var-get revenue-tax-rate)) u100))
  )
    (asserts! (is-eq (get owner machine) tx-sender) ERR-NOT-AUTHORIZED)
    (asserts! (> revenue-amount u0) ERR-INVALID-REVENUE)
    (asserts! (>= (stx-get-balance tx-sender) tax-amount) ERR-INSUFFICIENT-PAYMENT)

    ;; Transfer tax payment
    (try! (stx-transfer? tax-amount tx-sender CONTRACT-OWNER))

    ;; Record revenue report
    (map-set revenue-reports
      { machine-id: machine-id, report-period: report-period }
      {
        revenue-amount: revenue-amount,
        report-date: block-height,
        tax-amount: tax-amount,
        verified: false
      }
    )

    ;; Update machine record
    (map-set machines
      { machine-id: machine-id }
      (merge machine {
        last-revenue-report: block-height,
        total-revenue: (+ (get total-revenue machine) revenue-amount),
        tax-paid: (+ (get tax-paid machine) tax-amount)
      })
    )

    (ok true)
  )
)

(define-public (verify-revenue-report (machine-id uint) (report-period uint))
  (let (
    (report (unwrap! (map-get? revenue-reports { machine-id: machine-id, report-period: report-period }) (err u206)))
  )
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)

    ;; Mark report as verified
    (map-set revenue-reports
      { machine-id: machine-id, report-period: report-period }
      (merge report { verified: true })
    )

    (ok true)
  )
)

(define-public (suspend-machine (machine-id uint) (reason (string-ascii 100)))
  (let (
    (machine (unwrap! (map-get? machines { machine-id: machine-id }) ERR-MACHINE-NOT-FOUND))
  )
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)

    ;; Update machine status
    (map-set machines
      { machine-id: machine-id }
      (merge machine { status: "suspended" })
    )

    (ok true)
  )
)

(define-public (reactivate-machine (machine-id uint))
  (let (
    (machine (unwrap! (map-get? machines { machine-id: machine-id }) ERR-MACHINE-NOT-FOUND))
  )
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)

    ;; Update machine status
    (map-set machines
      { machine-id: machine-id }
      (merge machine { status: "active" })
    )

    (ok true)
  )
)

(define-public (add-machine-type (type-name (string-ascii 30)) (min-age uint) (special-permits bool))
  (begin
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)

    (map-set machine-types
      { type-name: type-name }
      {
        allowed: true,
        min-age-requirement: min-age,
        special-permits-required: special-permits
      }
    )

    (ok true)
  )
)

(define-public (update-tax-rate (new-rate uint))
  (begin
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
    (asserts! (<= new-rate u20) (err u207)) ;; Max 20% tax rate

    (var-set revenue-tax-rate new-rate)
    (ok true)
  )
)
