(define-constant err-not-found (err u600))
(define-constant err-pool-closed (err u601))
(define-constant err-invalid-amount (err u602))
(define-constant err-already-distributed (err u603))
(define-constant err-owner-only (err u604))
(define-constant err-no-contributions (err u605))

(define-constant contract-owner tx-sender)

(define-data-var current-round-id uint u1)
(define-data-var round-active bool true)
(define-data-var total-pool-amount uint u0)

(define-map funding-rounds
  uint
  {
    total-pool: uint,
    start-block: uint,
    end-block: uint,
    distributed: bool,
    proposal-count: uint
  }
)

(define-map round-contributions
  { round-id: uint, contributor: principal, proposal-id: uint }
  uint
)

(define-map proposal-total-contributions
  { round-id: uint, proposal-id: uint }
  { amount: uint, contributor-count: uint }
)

(define-map proposal-match-amounts
  { round-id: uint, proposal-id: uint }
  uint
)

(define-public (contribute-to-pool (amount uint))
  (begin
    (asserts! (var-get round-active) err-pool-closed)
    (asserts! (> amount u0) err-invalid-amount)
    (try! (stx-transfer? amount tx-sender (as-contract tx-sender)))
    (var-set total-pool-amount (+ (var-get total-pool-amount) amount))
    (ok true)
  )
)

(define-public (contribute-to-proposal (proposal-id uint) (amount uint))
  (let
    (
      (round-id (var-get current-round-id))
      (contrib-key { round-id: round-id, contributor: tx-sender, proposal-id: proposal-id })
      (proposal-key { round-id: round-id, proposal-id: proposal-id })
      (existing-contrib (default-to u0 (map-get? round-contributions contrib-key)))
      (proposal-stats (default-to { amount: u0, contributor-count: u0 }
                                  (map-get? proposal-total-contributions proposal-key)))
    )
    (asserts! (var-get round-active) err-pool-closed)
    (asserts! (> amount u0) err-invalid-amount)
    
    (map-set round-contributions contrib-key (+ existing-contrib amount))
    
    (map-set proposal-total-contributions proposal-key {
      amount: (+ (get amount proposal-stats) amount),
      contributor-count: (if (is-eq existing-contrib u0)
                            (+ (get contributor-count proposal-stats) u1)
                            (get contributor-count proposal-stats))
    })
    
    (ok true)
  )
)

(define-public (calculate-and-distribute-matches (proposal-ids (list 10 uint)))
  (let
    (
      (round-id (var-get current-round-id))
      (pool (var-get total-pool-amount))
      (round-data (default-to { total-pool: u0, start-block: u0, end-block: u0, 
                               distributed: false, proposal-count: u0 }
                              (map-get? funding-rounds round-id)))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (not (var-get round-active)) err-pool-closed)
    (asserts! (not (get distributed round-data)) err-already-distributed)
    (asserts! (> pool u0) err-no-contributions)
    
    (map-set funding-rounds round-id {
      total-pool: pool,
      start-block: (get start-block round-data),
      end-block: stacks-block-height,
      distributed: true,
      proposal-count: (len proposal-ids)
    })
    
    (map calculate-match-for-proposal proposal-ids)
    (ok true)
  )
)

(define-private (calculate-match-for-proposal (proposal-id uint))
  (let
    (
      (round-id (var-get current-round-id))
      (proposal-key { round-id: round-id, proposal-id: proposal-id })
      (stats (default-to { amount: u0, contributor-count: u0 }
                         (map-get? proposal-total-contributions proposal-key)))
      (base-amount (get amount stats))
      (contributors (get contributor-count stats))
      (match-multiplier (if (> contributors u0) contributors u1))
      (match-amount (/ (* base-amount match-multiplier) u10))
    )
    (if (> base-amount u0)
      (begin
        (map-set proposal-match-amounts proposal-key match-amount)
        true
      )
      true
    )
  )
)


(define-public (close-round)
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (var-get round-active) err-pool-closed)
    (var-set round-active false)
    (ok true)
  )
)

(define-public (start-new-round)
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (var-set current-round-id (+ (var-get current-round-id) u1))
    (var-set round-active true)
    (var-set total-pool-amount u0)
    (ok true)
  )
)

(define-read-only (get-proposal-contributions (round-id uint) (proposal-id uint))
  (map-get? proposal-total-contributions { round-id: round-id, proposal-id: proposal-id })
)

(define-read-only (get-proposal-match (round-id uint) (proposal-id uint))
  (map-get? proposal-match-amounts { round-id: round-id, proposal-id: proposal-id })
)

(define-read-only (get-user-contribution (round-id uint) (proposal-id uint) (contributor principal))
  (map-get? round-contributions { round-id: round-id, contributor: contributor, proposal-id: proposal-id })
)

(define-read-only (get-current-round)
  (ok {
    round-id: (var-get current-round-id),
    active: (var-get round-active),
    total-pool: (var-get total-pool-amount)
  })
)

(define-read-only (get-round-details (round-id uint))
  (map-get? funding-rounds round-id)
)
