;; wellness-practitioner-registry
;; A comprehensive registry system that tracks and validates traditional healers,
;; wellness coaches, support group leaders, and holistic health practitioners

;; Constants
(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_UNAUTHORIZED (err u1001))
(define-constant ERR_PRACTITIONER_EXISTS (err u1002))
(define-constant ERR_PRACTITIONER_NOT_FOUND (err u1003))
(define-constant ERR_INVALID_RATING (err u1004))
(define-constant ERR_SELF_RATING (err u1005))
(define-constant ERR_ALREADY_RATED (err u1006))
(define-constant ERR_INVALID_STATUS (err u1007))
(define-constant MAX_RATING u10)
(define-constant MIN_RATING u1)

;; Data structures
(define-map practitioners principal {
  name: (string-ascii 64),
  specialization: (string-ascii 128),
  credentials: (string-ascii 256),
  location: (string-ascii 64),
  contact-info: (string-ascii 128),
  bio: (string-ascii 512),
  verification-status: bool,
  average-rating: uint,
  total-ratings: uint,
  rating-sum: uint,
  consultation-fee: uint,
  availability-status: (string-ascii 32),
  registration-block: uint,
  active: bool
})

(define-map practitioner-ratings { practitioner: principal, rater: principal } {
  rating: uint,
  review: (string-ascii 256),
  block-height: uint
})

(define-map specialization-count (string-ascii 128) uint)

;; Tracking variables
(define-data-var total-practitioners uint u0)

;; Private functions
(define-private (is-valid-rating (rating uint))
  (and (>= rating MIN_RATING) (<= rating MAX_RATING))
)

(define-private (update-specialization-count (specialization (string-ascii 128)) (increment bool))
  (let ((current-count (default-to u0 (map-get? specialization-count specialization))))
    (if increment
      (map-set specialization-count specialization (+ current-count u1))
      (map-set specialization-count specialization (- current-count u1))
    )
  )
)

;; Public functions

;; Register a new practitioner
(define-public (register-practitioner 
  (name (string-ascii 64))
  (specialization (string-ascii 128))
  (credentials (string-ascii 256))
  (location (string-ascii 64))
  (contact-info (string-ascii 128))
  (bio (string-ascii 512))
  (consultation-fee uint)
)
  (let ((practitioner tx-sender))
    (asserts! (is-none (map-get? practitioners practitioner)) ERR_PRACTITIONER_EXISTS)
    
    (map-set practitioners practitioner {
      name: name,
      specialization: specialization,
      credentials: credentials,
      location: location,
      contact-info: contact-info,
      bio: bio,
      verification-status: false,
      average-rating: u0,
      total-ratings: u0,
      rating-sum: u0,
      consultation-fee: consultation-fee,
      availability-status: "available",
      registration-block: stacks-block-height,
      active: true
    })
    
    (update-specialization-count specialization true)
    (var-set total-practitioners (+ (var-get total-practitioners) u1))
    
    (ok true)
  )
)

;; Rate a practitioner
(define-public (rate-practitioner 
  (practitioner principal)
  (rating uint)
  (review (string-ascii 256))
)
  (let ((rater tx-sender)
        (current-profile (unwrap! (map-get? practitioners practitioner) ERR_PRACTITIONER_NOT_FOUND)))
    
    (asserts! (not (is-eq rater practitioner)) ERR_SELF_RATING)
    (asserts! (is-valid-rating rating) ERR_INVALID_RATING)
    (asserts! (is-none (map-get? practitioner-ratings { practitioner: practitioner, rater: rater })) ERR_ALREADY_RATED)
    
    ;; Add new rating
    (map-set practitioner-ratings { practitioner: practitioner, rater: rater } {
      rating: rating,
      review: review,
      block-height: stacks-block-height
    })
    
    ;; Update practitioner's rating statistics
    (let ((new-total-ratings (+ (get total-ratings current-profile) u1))
          (new-rating-sum (+ (get rating-sum current-profile) rating)))
      
      (map-set practitioners practitioner (merge current-profile {
        total-ratings: new-total-ratings,
        rating-sum: new-rating-sum,
        average-rating: (if (is-eq new-total-ratings u0) u0 (/ new-rating-sum new-total-ratings))
      }))
    )
    
    (ok true)
  )
)

;; Read-only functions
(define-read-only (get-practitioner (practitioner principal))
  (map-get? practitioners practitioner)
)

(define-read-only (get-practitioner-rating (practitioner principal) (rater principal))
  (map-get? practitioner-ratings { practitioner: practitioner, rater: rater })
)

(define-read-only (get-total-practitioners)
  (var-get total-practitioners)
)

(define-read-only (is-practitioner-verified (practitioner principal))
  (match (map-get? practitioners practitioner)
    profile (get verification-status profile)
    false
  )
)