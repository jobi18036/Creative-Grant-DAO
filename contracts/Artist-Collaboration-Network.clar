(define-constant err-not-found (err u300))
(define-constant err-unauthorized (err u301))
(define-constant err-already-exists (err u302))
(define-constant err-invalid-percentage (err u303))
(define-constant err-not-partner (err u304))

(define-data-var next-collaboration-id uint u1)

(define-map collaboration-profiles
  principal
  {
    skills: (list 5 (string-ascii 30)),
    available: bool,
    collaboration-count: uint,
    preferred-revenue-split: uint
  }
)

(define-map collaboration-proposals
  uint
  {
    initiator: principal,
    target-artist: principal,
    project-description: (string-ascii 200),
    revenue-split: uint,
    status: (string-ascii 20),
    created-at: uint
  }
)

(define-map active-collaborations
  { artist-one: principal, artist-two: principal }
  {
    collaboration-id: uint,
    revenue-split: uint,
    projects-completed: uint,
    total-earnings: uint
  }
)

(define-public (create-collaboration-profile 
  (skills (list 5 (string-ascii 30))) 
  (preferred-split uint)
)
  (begin
    (asserts! (and (>= preferred-split u10) (<= preferred-split u90)) err-invalid-percentage)
    (map-set collaboration-profiles tx-sender {
      skills: skills,
      available: true,
      collaboration-count: u0,
      preferred-revenue-split: preferred-split
    })
    (ok true)
  )
)

(define-public (propose-collaboration 
  (target principal) 
  (description (string-ascii 200)) 
  (revenue-split uint)
)
  (let ((proposal-id (var-get next-collaboration-id)))
    (asserts! (and (>= revenue-split u10) (<= revenue-split u90)) err-invalid-percentage)
    (asserts! (is-some (map-get? collaboration-profiles target)) err-not-found)
    
    (map-set collaboration-proposals proposal-id {
      initiator: tx-sender,
      target-artist: target,
      project-description: description,
      revenue-split: revenue-split,
      status: "pending",
      created-at: stacks-block-height
    })
    
    (var-set next-collaboration-id (+ proposal-id u1))
    (ok proposal-id)
  )
)

(define-public (accept-collaboration (proposal-id uint))
  (let 
    (
      (proposal (unwrap! (map-get? collaboration-proposals proposal-id) err-not-found))
      (initiator (get initiator proposal))
    )
    (asserts! (is-eq tx-sender (get target-artist proposal)) err-unauthorized)
    (asserts! (is-eq (get status proposal) "pending") err-unauthorized)
    
    (map-set collaboration-proposals proposal-id 
      (merge proposal { status: "accepted" }))
    
    (map-set active-collaborations 
      { artist-one: initiator, artist-two: tx-sender } {
        collaboration-id: proposal-id,
        revenue-split: (get revenue-split proposal),
        projects-completed: u0,
        total-earnings: u0
      })
    
    (ok true)
  )
)

(define-read-only (get-collaboration-profile (artist principal))
  (map-get? collaboration-profiles artist)
)

(define-read-only (get-collaboration-proposal (proposal-id uint))
  (map-get? collaboration-proposals proposal-id)
)

(define-read-only (get-partnership (artist-one principal) (artist-two principal))
  (map-get? active-collaborations { artist-one: artist-one, artist-two: artist-two })
)
