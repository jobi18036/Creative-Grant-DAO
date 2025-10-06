(define-constant err-not-found (err u500))
(define-constant err-unauthorized (err u501))
(define-constant err-already-disputed (err u502))
(define-constant err-dispute-active (err u503))
(define-constant err-invalid-evidence (err u504))
(define-constant err-already-voted-dispute (err u505))
(define-constant err-not-disputable (err u506))

(define-data-var next-dispute-id uint u1)
(define-data-var dispute-voting-period uint u720)
(define-data-var min-dispute-votes uint u5)
(define-data-var dispute-fee uint u50000)

(define-map milestone-disputes
  uint
  {
    milestone-id: uint,
    challenger: principal,
    evidence-hash: (string-ascii 100),
    reason: (string-ascii 300),
    votes-uphold: uint,
    votes-dismiss: uint,
    status: (string-ascii 20),
    created-at: uint,
    voting-ends-at: uint,
    resolution: (optional (string-ascii 50))
  }
)

(define-map dispute-votes
  { dispute-id: uint, voter: principal }
  { vote-uphold: bool, voted-at: uint }
)

(define-map milestone-dispute-status
  uint
  { dispute-id: (optional uint), is-disputed: bool }
)

(define-public (file-dispute
  (milestone-id uint)
  (evidence-hash (string-ascii 100))
  (reason (string-ascii 300))
)
  (let
    (
      (dispute-id (var-get next-dispute-id))
      (current-block stacks-block-height)
      (voting-end (+ current-block (var-get dispute-voting-period)))
      (existing-status (default-to { dispute-id: none, is-disputed: false }
                                   (map-get? milestone-dispute-status milestone-id)))
    )
    (asserts! (not (get is-disputed existing-status)) err-already-disputed)
    (asserts! (> (len evidence-hash) u0) err-invalid-evidence)
    
    (try! (stx-transfer? (var-get dispute-fee) tx-sender (as-contract tx-sender)))
    
    (map-set milestone-disputes dispute-id {
      milestone-id: milestone-id,
      challenger: tx-sender,
      evidence-hash: evidence-hash,
      reason: reason,
      votes-uphold: u0,
      votes-dismiss: u0,
      status: "voting",
      created-at: current-block,
      voting-ends-at: voting-end,
      resolution: none
    })
    
    (map-set milestone-dispute-status milestone-id {
      dispute-id: (some dispute-id),
      is-disputed: true
    })
    
    (var-set next-dispute-id (+ dispute-id u1))
    (ok dispute-id)
  )
)

(define-public (vote-on-dispute (dispute-id uint) (uphold bool))
  (let
    (
      (dispute (unwrap! (map-get? milestone-disputes dispute-id) err-not-found))
      (current-block stacks-block-height)
      (vote-key { dispute-id: dispute-id, voter: tx-sender })
      (existing-vote (map-get? dispute-votes vote-key))
    )
    (asserts! (is-none existing-vote) err-already-voted-dispute)
    (asserts! (< current-block (get voting-ends-at dispute)) err-dispute-active)
    (asserts! (is-eq (get status dispute) "voting") err-not-disputable)
    
    (map-set dispute-votes vote-key {
      vote-uphold: uphold,
      voted-at: current-block
    })
    
    (if uphold
      (map-set milestone-disputes dispute-id 
        (merge dispute { votes-uphold: (+ (get votes-uphold dispute) u1) }))
      (map-set milestone-disputes dispute-id 
        (merge dispute { votes-dismiss: (+ (get votes-dismiss dispute) u1) }))
    )
    
    (ok true)
  )
)

(define-public (resolve-dispute (dispute-id uint))
  (let
    (
      (dispute (unwrap! (map-get? milestone-disputes dispute-id) err-not-found))
      (current-block stacks-block-height)
      (total-votes (+ (get votes-uphold dispute) (get votes-dismiss dispute)))
      (milestone-id (get milestone-id dispute))
      (challenger (get challenger dispute))
    )
    (asserts! (>= current-block (get voting-ends-at dispute)) err-dispute-active)
    (asserts! (is-eq (get status dispute) "voting") err-not-disputable)
    (asserts! (>= total-votes (var-get min-dispute-votes)) err-unauthorized)
    
    (if (> (get votes-uphold dispute) (get votes-dismiss dispute))
      (begin
        (try! (as-contract (stx-transfer? (var-get dispute-fee) tx-sender challenger)))
        (map-set milestone-disputes dispute-id 
          (merge dispute { 
            status: "upheld", 
            resolution: (some "milestone-rejected-funds-held") 
          }))
        (ok "upheld")
      )
      (begin
        (map-set milestone-disputes dispute-id 
          (merge dispute { 
            status: "dismissed", 
            resolution: (some "milestone-approved-fee-burned") 
          }))
        (map-set milestone-dispute-status milestone-id {
          dispute-id: (some dispute-id),
          is-disputed: false
        })
        (ok "dismissed")
      )
    )
  )
)

(define-read-only (get-dispute (dispute-id uint))
  (map-get? milestone-disputes dispute-id)
)

(define-read-only (get-milestone-dispute-status (milestone-id uint))
  (map-get? milestone-dispute-status milestone-id)
)

(define-read-only (get-dispute-vote (dispute-id uint) (voter principal))
  (map-get? dispute-votes { dispute-id: dispute-id, voter: voter })
)

(define-read-only (get-dispute-settings)
  (ok {
    voting-period: (var-get dispute-voting-period),
    min-votes: (var-get min-dispute-votes),
    filing-fee: (var-get dispute-fee)
  })
)