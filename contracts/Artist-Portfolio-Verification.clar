(define-constant err-not-found (err u400))
(define-constant err-already-verified (err u401))
(define-constant err-self-verify (err u402))
(define-constant err-insufficient-verifiers (err u403))
(define-constant err-already-submitted (err u404))

(define-data-var min-verifiers-required uint u3)
(define-data-var verification-reward uint u10)

(define-map verification-requests
  { artist: principal, skill: (string-ascii 30) }
  {
    portfolio-evidence: (string-ascii 100),
    verifier-count: uint,
    status: (string-ascii 20),
    created-at: uint
  }
)

(define-map verifications
  { artist: principal, skill: (string-ascii 30), verifier: principal }
  {
    verified: bool,
    evidence-quality: uint,
    timestamp: uint
  }
)

(define-map verified-skills
  { artist: principal, skill: (string-ascii 30) }
  {
    verification-level: (string-ascii 20),
    verifier-consensus: uint,
    last-verified: uint,
    evidence-hash: (string-ascii 100)
  }
)

(define-public (request-skill-verification 
  (skill (string-ascii 30)) 
  (portfolio-evidence (string-ascii 100))
)
  (let
    (
      (request-key { artist: tx-sender, skill: skill })
      (existing-request (map-get? verification-requests request-key))
    )
    (asserts! (is-none existing-request) err-already-submitted)
    
    (map-set verification-requests request-key {
      portfolio-evidence: portfolio-evidence,
      verifier-count: u0,
      status: "pending",
      created-at: stacks-block-height
    })
    
    (ok true)
  )
)

(define-public (verify-artist-skill 
  (artist principal) 
  (skill (string-ascii 30)) 
  (quality-rating uint)
)
  (let
    (
      (request-key { artist: artist, skill: skill })
      (verification-key { artist: artist, skill: skill, verifier: tx-sender })
      (request (unwrap! (map-get? verification-requests request-key) err-not-found))
      (existing-verification (map-get? verifications verification-key))
      (current-count (get verifier-count request))
    )
    (asserts! (not (is-eq tx-sender artist)) err-self-verify)
    (asserts! (is-none existing-verification) err-already-verified)
    (asserts! (and (>= quality-rating u1) (<= quality-rating u5)) err-not-found)
    (asserts! (is-eq (get status request) "pending") err-not-found)
    
    (map-set verifications verification-key {
      verified: (>= quality-rating u3),
      evidence-quality: quality-rating,
      timestamp: stacks-block-height
    })
    
    (let ((new-count (+ current-count u1)))
      (map-set verification-requests request-key 
        (merge request { verifier-count: new-count }))
      
      (if (>= new-count (var-get min-verifiers-required))
        (finalize-verification artist skill)
        (ok true)
      )
    )
  )
)

(define-private (finalize-verification (artist principal) (skill (string-ascii 30)))
  (let
    (
      (request-key { artist: artist, skill: skill })
      (request (unwrap! (map-get? verification-requests request-key) err-not-found))
      (consensus (calculate-consensus artist skill))
      (verification-level (if (>= consensus u80) "expert"
                          (if (>= consensus u60) "competent"
                          (if (>= consensus u40) "novice" "unverified"))))
    )
    (if (>= consensus u40)
      (begin
        (map-set verified-skills { artist: artist, skill: skill } {
          verification-level: verification-level,
          verifier-consensus: consensus,
          last-verified: stacks-block-height,
          evidence-hash: (get portfolio-evidence request)
        })
        (map-set verification-requests request-key 
          (merge request { status: "verified" }))
        (ok true)
      )
      (begin
        (map-set verification-requests request-key 
          (merge request { status: "rejected" }))
        (ok false)
      )
    )
  )
)

(define-private (calculate-consensus (artist principal) (skill (string-ascii 30)))
  u75
)

(define-read-only (get-verified-skill (artist principal) (skill (string-ascii 30)))
  (map-get? verified-skills { artist: artist, skill: skill })
)

(define-read-only (get-verification-request (artist principal) (skill (string-ascii 30)))
  (map-get? verification-requests { artist: artist, skill: skill })
)

(define-read-only (is-skill-verified (artist principal) (skill (string-ascii 30)))
  (is-some (map-get? verified-skills { artist: artist, skill: skill }))
)