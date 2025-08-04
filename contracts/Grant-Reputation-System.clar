(define-constant err-invalid-rating (err u200))
(define-constant err-already-rated (err u201))
(define-constant err-not-milestone-owner (err u202))

(define-data-var reputation-decay-rate uint u5)
(define-data-var max-reputation-score uint u1000)

(define-map artist-reputation
  principal
  {
    total-score: uint,
    completed-milestones: uint,
    on-time-deliveries: uint,
    late-deliveries: uint,
    community-ratings: uint,
    last-updated: uint
  }
)

(define-map milestone-ratings
  { milestone-id: uint, rater: principal }
  { rating: uint, timestamp: uint }
)

(define-map milestone-average-ratings
  uint
  { total-rating: uint, rating-count: uint }
)

(define-public (rate-milestone (milestone-id uint) (rating uint))
  (let
    (
      (existing-rating (map-get? milestone-ratings { milestone-id: milestone-id, rater: tx-sender }))
      (milestone-avg (default-to { total-rating: u0, rating-count: u0 } 
                                 (map-get? milestone-average-ratings milestone-id)))
    )
    (asserts! (and (>= rating u1) (<= rating u5)) err-invalid-rating)
    (asserts! (is-none existing-rating) err-already-rated)
    
    (map-set milestone-ratings { milestone-id: milestone-id, rater: tx-sender } {
      rating: rating,
      timestamp: stacks-block-height
    })
    
    (map-set milestone-average-ratings milestone-id {
      total-rating: (+ (get total-rating milestone-avg) rating),
      rating-count: (+ (get rating-count milestone-avg) u1)
    })
    
    (ok true)
  )
)

(define-public (update-artist-reputation (artist principal) (milestone-completed bool) (on-time bool))
  (let
    (
      (current-rep (default-to { total-score: u500, completed-milestones: u0, on-time-deliveries: u0, 
                                late-deliveries: u0, community-ratings: u0, last-updated: u0 } 
                               (map-get? artist-reputation artist)))
      (time-bonus (if on-time u20 u0))
      (completion-bonus (if milestone-completed u30 u0))
      (new-score (+ (get total-score current-rep) completion-bonus time-bonus))
      (capped-score (if (> new-score (var-get max-reputation-score)) 
                       (var-get max-reputation-score) 
                       new-score))
    )
    (if milestone-completed
      (begin
        (map-set artist-reputation artist {
          total-score: capped-score,
          completed-milestones: (+ (get completed-milestones current-rep) u1),
          on-time-deliveries: (if on-time (+ (get on-time-deliveries current-rep) u1) 
                                         (get on-time-deliveries current-rep)),
          late-deliveries: (if on-time (get late-deliveries current-rep) 
                                      (+ (get late-deliveries current-rep) u1)),
          community-ratings: (get community-ratings current-rep),
          last-updated: stacks-block-height
        })
        (ok true)
      )
      (ok false)
    )
  )
)

(define-public (calculate-voting-weight (voter principal))
  (let
    (
      (base-weight u1)
      (reputation (map-get? artist-reputation voter))
    )
    (match reputation
      rep-data (let
        (
          (score (get total-score rep-data))
          (bonus-weight (/ score u200))
        )
        (ok (+ base-weight bonus-weight))
      )
      (ok base-weight)
    )
  )
)

(define-read-only (get-artist-reputation (artist principal))
  (map-get? artist-reputation artist)
)

(define-read-only (get-milestone-rating (milestone-id uint))
  (map-get? milestone-average-ratings milestone-id)
)

(define-read-only (get-reputation-rank (artist principal))
  (let
    ((rep (map-get? artist-reputation artist)))
    (match rep
      rep-data (let
        (
          (score (get total-score rep-data))
          (completed (get completed-milestones rep-data))
          (on-time-rate (if (> completed u0) 
                           (/ (* (get on-time-deliveries rep-data) u100) completed) 
                           u0))
        )
        (ok { score: score, rank: (if (>= score u800) "legendary" 
                                   (if (>= score u600) "expert"
                                   (if (>= score u400) "skilled"
                                   (if (>= score u200) "novice" "beginner")))),
              on-time-rate: on-time-rate })
      )
      (ok { score: u500, rank: "beginner", on-time-rate: u0 })
    )
  )
)
