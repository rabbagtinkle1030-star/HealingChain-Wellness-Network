;; community-healing-rewards
;; A token-based incentive system that encourages and rewards positive community contributions

;; Constants
(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_UNAUTHORIZED (err u4001))
(define-constant ERR_INSUFFICIENT_BALANCE (err u4002))
(define-constant ERR_INVALID_AMOUNT (err u4003))
(define-constant ERR_INVALID_REWARD_TYPE (err u4006))
(define-constant ERR_USER_NOT_FOUND (err u4007))

;; Token constants
(define-constant TOKEN_MAX_SUPPLY u1000000000000)
(define-constant INITIAL_SUPPLY u100000000000)

;; Reward amounts
(define-constant PEER_SUPPORT_REWARD u50000000)
(define-constant KNOWLEDGE_SHARE_REWARD u25000000)
(define-constant PRACTICE_PRESERVATION_REWARD u75000000)
(define-constant COMMUNITY_CARE_REWARD u30000000)

;; Data structures
(define-map token-balances principal uint)
(define-map total-supply-tracker uint uint)

(define-map user-profiles principal {
  total-earned: uint,
  total-spent: uint,
  contribution-score: uint,
  reputation-level: (string-ascii 16),
  achievement-points: uint
})

(define-map contribution-records uint {
  contributor: principal,
  contribution-type: (string-ascii 32),
  description: (string-ascii 256),
  reward-amount: uint,
  verification-status: (string-ascii 16),
  timestamp: uint
})

;; Tracking variables
(define-data-var next-contribution-id uint u1)
(define-data-var total-contributions uint u0)

;; Initialize token supply
(map-set total-supply-tracker u0 INITIAL_SUPPLY)
(map-set token-balances CONTRACT_OWNER INITIAL_SUPPLY)

;; Private functions
(define-private (is-valid-amount (amount uint))
  (> amount u0)
)

(define-private (get-balance (account principal))
  (default-to u0 (map-get? token-balances account))
)

(define-private (set-balance (account principal) (amount uint))
  (map-set token-balances account amount)
)

(define-private (calculate-reputation-level (contribution-score uint))
  (if (>= contribution-score u1000)
    "master"
    (if (>= contribution-score u500)
      "expert"
      (if (>= contribution-score u250)
        "practitioner"
        (if (>= contribution-score u100)
          "apprentice"
          "newcomer"
        )
      )
    )
  )
)

;; Public functions

;; Transfer tokens between users
(define-public (transfer (sender principal) (recipient principal) (amount uint))
  (let ((sender-balance (get-balance sender))
        (recipient-balance (get-balance recipient)))
    
    (asserts! (is-eq tx-sender sender) ERR_UNAUTHORIZED)
    (asserts! (is-valid-amount amount) ERR_INVALID_AMOUNT)
    (asserts! (>= sender-balance amount) ERR_INSUFFICIENT_BALANCE)
    
    (set-balance sender (- sender-balance amount))
    (set-balance recipient (+ recipient-balance amount))
    
    (ok amount)
  )
)

;; Record a contribution and reward the contributor
(define-public (record-contribution
  (contributor principal)
  (contribution-type (string-ascii 32))
  (description (string-ascii 256))
)
  (let ((contribution-id (var-get next-contribution-id))
        (reward-amount (if (is-eq contribution-type "peer-support")
          PEER_SUPPORT_REWARD
          (if (is-eq contribution-type "knowledge-sharing")
            KNOWLEDGE_SHARE_REWARD
            (if (is-eq contribution-type "practice-preservation")
              PRACTICE_PRESERVATION_REWARD
              (if (is-eq contribution-type "community-care")
                COMMUNITY_CARE_REWARD
                u0
              )
            )
          )
        )))
    
    (asserts! (> reward-amount u0) ERR_INVALID_REWARD_TYPE)
    
    ;; Record the contribution
    (map-set contribution-records contribution-id {
      contributor: contributor,
      contribution-type: contribution-type,
      description: description,
      reward-amount: reward-amount,
      verification-status: "verified",
      timestamp: stacks-block-height
    })
    
    ;; Reward the contributor
    (set-balance contributor (+ (get-balance contributor) reward-amount))
    
    ;; Update user profile
    (let ((profile (default-to {
      total-earned: u0,
      total-spent: u0,
      contribution-score: u0,
      reputation-level: "newcomer",
      achievement-points: u0
    } (map-get? user-profiles contributor))))
      
      (let ((new-earned (+ (get total-earned profile) reward-amount))
            (new-score (+ (get contribution-score profile) (/ reward-amount u1000000)))
            (new-points (+ (get achievement-points profile) u10)))
        
        (map-set user-profiles contributor (merge profile {
          total-earned: new-earned,
          contribution-score: new-score,
          reputation-level: (calculate-reputation-level new-score),
          achievement-points: new-points
        }))
      )
    )
    
    (var-set next-contribution-id (+ contribution-id u1))
    (var-set total-contributions (+ (var-get total-contributions) u1))
    
    (ok contribution-id)
  )
)

;; Read-only functions
(define-read-only (get-balance-of (account principal))
  (get-balance account)
)

(define-read-only (get-total-supply)
  (default-to u0 (map-get? total-supply-tracker u0))
)

(define-read-only (get-user-profile (user principal))
  (map-get? user-profiles user)
)

(define-read-only (get-contribution (contribution-id uint))
  (map-get? contribution-records contribution-id)
)

(define-read-only (get-total-contributions)
  (var-get total-contributions)
)

(define-read-only (get-user-reputation-level (user principal))
  (match (map-get? user-profiles user)
    profile (get reputation-level profile)
    "newcomer"
  )
)