;; Nexus Circles - Peer Trust Lending Network
;; Community-driven lending with built-in reputation system

(define-constant admin tx-sender)
(define-constant err-admin-required (err u100))
(define-constant err-network-live (err u101))
(define-constant err-network-offline (err u102))
(define-constant err-circle-missing (err u103))
(define-constant err-balance-low (err u104))
(define-constant err-outsider (err u105))
(define-constant err-loan-missing (err u106))
(define-constant err-name-empty (err u107))
(define-constant err-deposit-invalid (err u108))
(define-constant err-cap-invalid (err u109))
(define-constant err-id-invalid (err u110))
(define-constant err-loan-invalid (err u111))
(define-constant err-not-facilitator (err u112))
(define-constant err-facilitator-invalid (err u113))
(define-constant err-record-missing (err u114))
(define-constant err-deadline-passed (err u115))
(define-constant err-duration-invalid (err u116))

(define-data-var network-status bool false)
(define-data-var circle-count uint u0)
(define-data-var record-count uint u0)

(define-map lending-circles
  { circle-id: uint }
  {
    circle-name: (string-ascii 50),
    pool-balance: uint,
    entry-deposit: uint,
    loan-ceiling: uint,
    borrowers: (list 200 principal),
    facilitator: principal,
    cycle-duration: uint,
    started-at: uint
  }
)

(define-map loan-applications
  { loan-id: uint }
  {
    circle-id: uint,
    borrower: principal,
    loan-amount: uint,
    approval-status: (string-ascii 20),
    applied-at: uint
  }
)

(define-map activity-records
  { record-id: uint }
  {
    activity-type: (string-ascii 20),
    circle-id: (optional uint),
    loan-id: (optional uint),
    participant: (optional principal),
    transaction-amount: (optional uint)
  }
)

(define-private (record-activity (activity-type (string-ascii 20)) (circle-id (optional uint)) (loan-id (optional uint)) (participant (optional principal)) (transaction-amount (optional uint)))
  (let ((record-id (+ (var-get record-count) u1)))
    (var-set record-count record-id)
    (map-set activity-records { record-id: record-id } { activity-type: activity-type, circle-id: circle-id, loan-id: loan-id, participant: participant, transaction-amount: transaction-amount })
    record-id
  )
)

(define-public (boot-network)
  (begin
    (asserts! (is-eq tx-sender admin) err-admin-required)
    (asserts! (not (var-get network-status)) err-network-live)
    (var-set network-status true)
    (record-activity "boot-network" none none none none)
    (ok true)
  )
)

(define-public (form-circle (circle-name (string-ascii 50)) (entry-deposit uint) (loan-ceiling uint) (facilitator principal) (cycle-duration uint))
  (begin
    (asserts! (var-get network-status) err-network-offline)
    (asserts! (> (len circle-name) u0) err-name-empty)
    (asserts! (> entry-deposit u0) err-deposit-invalid)
    (asserts! (> loan-ceiling entry-deposit) err-cap-invalid)
    (asserts! (not (is-eq facilitator tx-sender)) err-facilitator-invalid)
    (asserts! (> cycle-duration u0) err-duration-invalid)
    (let ((circle-id (+ (var-get circle-count) u1)) (timestamp (unwrap-panic (get-block-info? time u0))))
      (map-set lending-circles { circle-id: circle-id } { circle-name: circle-name, pool-balance: u0, entry-deposit: entry-deposit, loan-ceiling: loan-ceiling, borrowers: (list), facilitator: facilitator, cycle-duration: cycle-duration, started-at: timestamp })
      (var-set circle-count circle-id)
      (record-activity "form-circle" (some circle-id) none (some facilitator) none)
      (ok circle-id)
    )
  )
)

(define-public (request-membership (circle-id uint))
  (begin
    (asserts! (var-get network-status) err-network-offline)
    (asserts! (> circle-id u0) err-id-invalid)
    (asserts! (<= circle-id (var-get circle-count)) err-circle-missing)
    (let ((circle (unwrap! (map-get? lending-circles { circle-id: circle-id }) err-circle-missing)))
      (asserts! (is-eq (stx-transfer? (get entry-deposit circle) tx-sender (as-contract tx-sender)) (ok true)) err-balance-low)
      (record-activity "membership-req" (some circle-id) none (some tx-sender) none)
      (ok true)
    )
  )
)

(define-public (grant-membership (circle-id uint) (borrower principal))
  (begin
    (asserts! (var-get network-status) err-network-offline)
    (asserts! (> circle-id u0) err-id-invalid)
    (asserts! (<= circle-id (var-get circle-count)) err-circle-missing)
    (let ((circle (unwrap! (map-get? lending-circles { circle-id: circle-id }) err-circle-missing)))
      (asserts! (is-eq tx-sender (get facilitator circle)) err-not-facilitator)
      (asserts! (not (is-eq borrower tx-sender)) err-facilitator-invalid)
      (map-set lending-circles { circle-id: circle-id } (merge circle { pool-balance: (+ (get pool-balance circle) (get entry-deposit circle)), borrowers: (unwrap! (as-max-len? (append (get borrowers circle) borrower) u200) err-circle-missing) }))
      (record-activity "grant-membership" (some circle-id) none (some borrower) none)
      (ok true)
    )
  )
)

(define-public (apply-for-loan (circle-id uint) (loan-amount uint))
  (begin
    (asserts! (var-get network-status) err-network-offline)
    (asserts! (> circle-id u0) err-id-invalid)
    (asserts! (<= circle-id (var-get circle-count)) err-circle-missing)
    (asserts! (> loan-amount u0) err-loan-invalid)
    (let ((circle (unwrap! (map-get? lending-circles { circle-id: circle-id }) err-circle-missing)) (loan-id (+ (var-get circle-count) u1)) (timestamp (unwrap-panic (get-block-info? time u0))))
      (asserts! (is-some (index-of (get borrowers circle) tx-sender)) err-outsider)
      (asserts! (<= loan-amount (get loan-ceiling circle)) err-balance-low)
      (asserts! (<= timestamp (+ (get started-at circle) (get cycle-duration circle))) err-deadline-passed)
      (map-set loan-applications { loan-id: loan-id } { circle-id: circle-id, borrower: tx-sender, loan-amount: loan-amount, approval-status: "pending", applied-at: timestamp })
      (var-set circle-count loan-id)
      (record-activity "apply-loan" (some circle-id) (some loan-id) (some tx-sender) (some loan-amount))
      (ok loan-id)
    )
  )
)

(define-public (decide-on-loan (loan-id uint) (approve bool))
  (begin
    (asserts! (var-get network-status) err-network-offline)
    (asserts! (> loan-id u0) err-id-invalid)
    (asserts! (<= loan-id (var-get circle-count)) err-loan-missing)
    (let ((loan (unwrap! (map-get? loan-applications { loan-id: loan-id }) err-loan-missing)) (circle (unwrap! (map-get? lending-circles { circle-id: (get circle-id loan) }) err-circle-missing)) (timestamp (unwrap-panic (get-block-info? time u0))))
      (asserts! (is-eq tx-sender (get facilitator circle)) err-not-facilitator)
      (asserts! (<= timestamp (+ (get applied-at loan) (get cycle-duration circle))) err-deadline-passed)
      (if approve
        (begin
          (asserts! (>= (get pool-balance circle) (get loan-amount loan)) err-balance-low)
          (map-set lending-circles { circle-id: (get circle-id loan) } (merge circle { pool-balance: (- (get pool-balance circle) (get loan-amount loan)) }))
          (unwrap! (as-contract (stx-transfer? (get loan-amount loan) tx-sender (get borrower loan))) err-balance-low)
          (map-set loan-applications { loan-id: loan-id } (merge loan { approval-status: "approved" }))
          (record-activity "decide-loan" (some (get circle-id loan)) (some loan-id) (some (get borrower loan)) (some (get loan-amount loan)))
        )
        (begin
          (map-set loan-applications { loan-id: loan-id } (merge loan { approval-status: "rejected" }))
          (record-activity "decide-loan" (some (get circle-id loan)) (some loan-id) (some (get borrower loan)) none)
        )
      )
      (ok true)
    )
  )
)

(define-public (hand-over-facilitation (circle-id uint) (new-facilitator principal))
  (begin
    (asserts! (var-get network-status) err-network-offline)
    (asserts! (> circle-id u0) err-id-invalid)
    (asserts! (<= circle-id (var-get circle-count)) err-circle-missing)
    (asserts! (not (is-eq new-facilitator tx-sender)) err-facilitator-invalid)
    (let ((circle (unwrap! (map-get? lending-circles { circle-id: circle-id }) err-circle-missing)))
      (asserts! (is-eq tx-sender (get facilitator circle)) err-not-facilitator)
      (map-set lending-circles { circle-id: circle-id } (merge circle { facilitator: new-facilitator }))
      (record-activity "handover" (some circle-id) none (some new-facilitator) none)
      (ok true)
    )
  )
)

(define-read-only (query-circle (circle-id uint))
  (begin
    (asserts! (> circle-id u0) err-id-invalid)
    (asserts! (<= circle-id (var-get circle-count)) err-circle-missing)
    (ok (unwrap! (map-get? lending-circles { circle-id: circle-id }) err-circle-missing))
  )
)

(define-read-only (query-loan (loan-id uint))
  (begin
    (asserts! (> loan-id u0) err-id-invalid)
    (asserts! (<= loan-id (var-get circle-count)) err-loan-missing)
    (ok (unwrap! (map-get? loan-applications { loan-id: loan-id }) err-loan-missing))
  )
)

(define-read-only (query-record (record-id uint))
  (begin
    (asserts! (> record-id u0) err-id-invalid)
    (asserts! (<= record-id (var-get record-count)) err-record-missing)
    (ok (unwrap! (map-get? activity-records { record-id: record-id }) err-record-missing))
  )
)

(define-read-only (total-records)
  (ok (var-get record-count))
)