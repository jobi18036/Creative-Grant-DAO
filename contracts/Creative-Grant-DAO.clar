(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-unauthorized (err u102))
(define-constant err-invalid-amount (err u103))
(define-constant err-insufficient-funds (err u104))
(define-constant err-already-exists (err u105))
(define-constant err-invalid-status (err u106))
(define-constant err-voting-ended (err u107))
(define-constant err-voting-active (err u108))
(define-constant err-milestone-not-ready (err u109))
(define-constant err-already-voted (err u110))

(define-data-var next-proposal-id uint u1)
(define-data-var next-milestone-id uint u1)
(define-data-var voting-period uint u1440)
(define-data-var min-votes-required uint u3)

(define-map proposals
  uint
  {
    artist: principal,
    title: (string-ascii 100),
    description: (string-ascii 500),
    funding-amount: uint,
    status: (string-ascii 20),
    votes-for: uint,
    votes-against: uint,
    created-at: uint,
    voting-ends-at: uint
  }
)

(define-map milestones
  uint
  {
    proposal-id: uint,
    milestone-number: uint,
    description: (string-ascii 300),
    funding-percentage: uint,
    status: (string-ascii 20),
    deliverable-hash: (optional (string-ascii 64)),
    completed-at: (optional uint)
  }
)

(define-map votes
  { proposal-id: uint, voter: principal }
  { vote: bool, voted-at: uint }
)

(define-map proposal-funds
  uint
  uint
)

(define-map artist-profiles
  principal
  {
    name: (string-ascii 50),
    bio: (string-ascii 200),
    portfolio-hash: (string-ascii 64),
    total-grants-received: uint,
    completed-projects: uint
  }
)

(define-public (register-artist (name (string-ascii 50)) (bio (string-ascii 200)) (portfolio-hash (string-ascii 64)))
  (begin
    (map-set artist-profiles tx-sender {
      name: name,
      bio: bio,
      portfolio-hash: portfolio-hash,
      total-grants-received: u0,
      completed-projects: u0
    })
    (ok true)
  )
)

(define-public (submit-proposal 
  (title (string-ascii 100)) 
  (description (string-ascii 500)) 
  (funding-amount uint)
  (milestone-descriptions (list 5 (string-ascii 300)))
  (milestone-percentages (list 5 uint))
)
  (let
    (
      (proposal-id (var-get next-proposal-id))
      (current-block stacks-block-height)
      (voting-end (+ current-block (var-get voting-period)))
    )
    (asserts! (> funding-amount u0) err-invalid-amount)
    (asserts! (is-some (map-get? artist-profiles tx-sender)) err-unauthorized)
    
    (map-set proposals proposal-id {
      artist: tx-sender,
      title: title,
      description: description,
      funding-amount: funding-amount,
      status: "voting",
      votes-for: u0,
      votes-against: u0,
      created-at: current-block,
      voting-ends-at: voting-end
    })
    
    (map create-milestone-for-proposal 
      milestone-descriptions 
      milestone-percentages
      (list proposal-id proposal-id proposal-id proposal-id proposal-id)
      (list u1 u2 u3 u4 u5)
    )
    
    (var-set next-proposal-id (+ proposal-id u1))
    (ok proposal-id)
  )
)

(define-private (create-milestone-for-proposal 
  (description (string-ascii 300)) 
  (percentage uint) 
  (proposal-id uint) 
  (milestone-num uint)
)
  (let
    ((milestone-id (var-get next-milestone-id)))
    (if (> (len description) u0)
      (begin
        (map-set milestones milestone-id {
          proposal-id: proposal-id,
          milestone-number: milestone-num,
          description: description,
          funding-percentage: percentage,
          status: "pending",
          deliverable-hash: none,
          completed-at: none
        })
        (var-set next-milestone-id (+ milestone-id u1))
        milestone-id
      )
      u0
    )
  )
)

(define-public (vote-on-proposal (proposal-id uint) (vote-for bool))
  (let
    (
      (proposal (unwrap! (map-get? proposals proposal-id) err-not-found))
      (current-block stacks-block-height)
      (existing-vote (map-get? votes { proposal-id: proposal-id, voter: tx-sender }))
    )
    (asserts! (is-none existing-vote) err-already-voted)
    (asserts! (< current-block (get voting-ends-at proposal)) err-voting-ended)
    (asserts! (is-eq (get status proposal) "voting") err-invalid-status)
    
    (map-set votes { proposal-id: proposal-id, voter: tx-sender } {
      vote: vote-for,
      voted-at: current-block
    })
    
    (if vote-for
      (map-set proposals proposal-id (merge proposal { votes-for: (+ (get votes-for proposal) u1) }))
      (map-set proposals proposal-id (merge proposal { votes-against: (+ (get votes-against proposal) u1) }))
    )
    
    (ok true)
  )
)

(define-public (finalize-proposal (proposal-id uint))
  (let
    (
      (proposal (unwrap! (map-get? proposals proposal-id) err-not-found))
      (current-block stacks-block-height)
      (total-votes (+ (get votes-for proposal) (get votes-against proposal)))
    )
    (asserts! (>= current-block (get voting-ends-at proposal)) err-voting-active)
    (asserts! (is-eq (get status proposal) "voting") err-invalid-status)
    (asserts! (>= total-votes (var-get min-votes-required)) err-insufficient-funds)
    
    (if (> (get votes-for proposal) (get votes-against proposal))
      (begin
        (map-set proposals proposal-id (merge proposal { status: "approved" }))
        (ok "approved")
      )
      (begin
        (map-set proposals proposal-id (merge proposal { status: "rejected" }))
        (ok "rejected")
      )
    )
  )
)

(define-public (fund-proposal (proposal-id uint))
  (let
    (
      (proposal (unwrap! (map-get? proposals proposal-id) err-not-found))
      (funding-amount (get funding-amount proposal))
    )
    (asserts! (is-eq (get status proposal) "approved") err-invalid-status)
    (asserts! (>= (stx-get-balance tx-sender) funding-amount) err-insufficient-funds)
    
    (try! (stx-transfer? funding-amount tx-sender (as-contract tx-sender)))
    (map-set proposal-funds proposal-id funding-amount)
    (map-set proposals proposal-id (merge proposal { status: "funded" }))
    
    (ok true)
  )
)

(define-public (submit-milestone-deliverable (milestone-id uint) (deliverable-hash (string-ascii 64)))
  (let
    (
      (milestone (unwrap! (map-get? milestones milestone-id) err-not-found))
      (proposal (unwrap! (map-get? proposals (get proposal-id milestone)) err-not-found))
    )
    (asserts! (is-eq tx-sender (get artist proposal)) err-unauthorized)
    (asserts! (is-eq (get status milestone) "pending") err-invalid-status)
    
    (map-set milestones milestone-id (merge milestone {
      status: "submitted",
      deliverable-hash: (some deliverable-hash)
    }))
    
    (ok true)
  )
)

(define-public (approve-milestone (milestone-id uint))
  (let
    (
      (milestone (unwrap! (map-get? milestones milestone-id) err-not-found))
      (proposal-id (get proposal-id milestone))
      (proposal (unwrap! (map-get? proposals proposal-id) err-not-found))
      (total-funding (unwrap! (map-get? proposal-funds proposal-id) err-not-found))
      (milestone-funding (/ (* total-funding (get funding-percentage milestone)) u100))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (is-eq (get status milestone) "submitted") err-invalid-status)
    
    (try! (as-contract (stx-transfer? milestone-funding tx-sender (get artist proposal))))
    
    (map-set milestones milestone-id (merge milestone {
      status: "completed",
      completed-at: (some stacks-block-height)
    }))
    
    (let ((updated-funds (- total-funding milestone-funding)))
      (map-set proposal-funds proposal-id updated-funds)
    )
    
    (ok true)
  )
)

(define-read-only (get-proposal (proposal-id uint))
  (map-get? proposals proposal-id)
)

(define-read-only (get-milestone (milestone-id uint))
  (map-get? milestones milestone-id)
)

(define-read-only (get-artist-profile (artist principal))
  (map-get? artist-profiles artist)
)

(define-read-only (get-vote (proposal-id uint) (voter principal))
  (map-get? votes { proposal-id: proposal-id, voter: voter })
)

(define-read-only (get-proposal-funding (proposal-id uint))
  (map-get? proposal-funds proposal-id)
)

(define-public (set-voting-period (new-period uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (var-set voting-period new-period)
    (ok true)
  )
)

(define-public (set-min-votes-required (new-min uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (var-set min-votes-required new-min)
    (ok true)
  )
)

(define-read-only (get-voting-period)
  (var-get voting-period)
)

(define-read-only (get-min-votes-required)
  (var-get min-votes-required)
)

