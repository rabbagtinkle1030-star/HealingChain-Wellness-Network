;; healing-circle-coordinator
;; An intelligent coordination system for organizing and managing various community wellness activities

;; Constants
(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_UNAUTHORIZED (err u2001))
(define-constant ERR_EVENT_NOT_FOUND (err u2002))
(define-constant ERR_EVENT_FULL (err u2003))
(define-constant ERR_ALREADY_REGISTERED (err u2004))
(define-constant ERR_NOT_REGISTERED (err u2005))
(define-constant ERR_EVENT_PAST (err u2006))
(define-constant ERR_INVALID_CAPACITY (err u2007))
(define-constant ERR_NOT_FACILITATOR (err u2008))
(define-constant MAX_CAPACITY u100)
(define-constant MIN_CAPACITY u2)

;; Data structures
(define-map healing-events uint {
  title: (string-ascii 128),
  description: (string-ascii 512),
  facilitator: principal,
  event-type: (string-ascii 32),
  location: (string-ascii 128),
  scheduled-block: uint,
  duration-blocks: uint,
  max-participants: uint,
  current-participants: uint,
  registration-fee: uint,
  status: (string-ascii 16),
  creation-block: uint
})

(define-map event-participants { event-id: uint, participant: principal } {
  registration-block: uint,
  attendance-status: (string-ascii 16),
  feedback-rating: uint,
  feedback-text: (string-ascii 512)
})

(define-map facilitator-profiles principal {
  name: (string-ascii 64),
  credentials: (string-ascii 256),
  specializations: (string-ascii 256),
  bio: (string-ascii 512),
  rating-sum: uint,
  total-ratings: uint,
  average-rating: uint,
  events-facilitated: uint,
  verified: bool,
  active: bool
})

;; Tracking variables
(define-data-var next-event-id uint u1)
(define-data-var total-events uint u0)
(define-data-var total-facilitators uint u0)

;; Private functions
(define-private (is-valid-capacity (capacity uint))
  (and (>= capacity MIN_CAPACITY) (<= capacity MAX_CAPACITY))
)

(define-private (calculate-average (sum uint) (count uint))
  (if (is-eq count u0)
    u0
    (/ sum count)
  )
)

;; Public functions

;; Register as a facilitator
(define-public (register-facilitator
  (name (string-ascii 64))
  (credentials (string-ascii 256))
  (specializations (string-ascii 256))
  (bio (string-ascii 512))
)
  (let ((facilitator tx-sender))
    (asserts! (is-none (map-get? facilitator-profiles facilitator)) ERR_ALREADY_REGISTERED)
    
    (map-set facilitator-profiles facilitator {
      name: name,
      credentials: credentials,
      specializations: specializations,
      bio: bio,
      rating-sum: u0,
      total-ratings: u0,
      average-rating: u0,
      events-facilitated: u0,
      verified: false,
      active: true
    })
    
    (var-set total-facilitators (+ (var-get total-facilitators) u1))
    (ok true)
  )
)

;; Create a healing event
(define-public (create-event
  (title (string-ascii 128))
  (description (string-ascii 512))
  (event-type (string-ascii 32))
  (location (string-ascii 128))
  (scheduled-block uint)
  (duration-blocks uint)
  (max-participants uint)
  (registration-fee uint)
)
  (let ((event-id (var-get next-event-id))
        (facilitator tx-sender))
    
    (asserts! (is-some (map-get? facilitator-profiles facilitator)) ERR_NOT_FACILITATOR)
    (asserts! (is-valid-capacity max-participants) ERR_INVALID_CAPACITY)
    (asserts! (> scheduled-block stacks-block-height) ERR_EVENT_PAST)
    
    (map-set healing-events event-id {
      title: title,
      description: description,
      facilitator: facilitator,
      event-type: event-type,
      location: location,
      scheduled-block: scheduled-block,
      duration-blocks: duration-blocks,
      max-participants: max-participants,
      current-participants: u0,
      registration-fee: registration-fee,
      status: "scheduled",
      creation-block: stacks-block-height
    })
    
    (var-set next-event-id (+ event-id u1))
    (var-set total-events (+ (var-get total-events) u1))
    
    (ok event-id)
  )
)

;; Register for an event
(define-public (register-for-event (event-id uint))
  (let ((participant tx-sender)
        (event (unwrap! (map-get? healing-events event-id) ERR_EVENT_NOT_FOUND)))
    
    (asserts! (is-none (map-get? event-participants { event-id: event-id, participant: participant })) ERR_ALREADY_REGISTERED)
    (asserts! (< (get current-participants event) (get max-participants event)) ERR_EVENT_FULL)
    (asserts! (> (get scheduled-block event) stacks-block-height) ERR_EVENT_PAST)
    
    ;; Register participant
    (map-set event-participants { event-id: event-id, participant: participant } {
      registration-block: stacks-block-height,
      attendance-status: "registered",
      feedback-rating: u0,
      feedback-text: ""
    })
    
    ;; Update event participant count
    (map-set healing-events event-id (merge event {
      current-participants: (+ (get current-participants event) u1)
    }))
    
    (ok true)
  )
)

;; Read-only functions
(define-read-only (get-event (event-id uint))
  (map-get? healing-events event-id)
)

(define-read-only (get-facilitator-profile (facilitator principal))
  (map-get? facilitator-profiles facilitator)
)

(define-read-only (get-event-participation (event-id uint) (participant principal))
  (map-get? event-participants { event-id: event-id, participant: participant })
)

(define-read-only (get-total-events)
  (var-get total-events)
)

(define-read-only (get-total-facilitators)
  (var-get total-facilitators)
)

(define-read-only (is-event-available (event-id uint))
  (match (map-get? healing-events event-id)
    event (and 
      (< (get current-participants event) (get max-participants event))
      (> (get scheduled-block event) stacks-block-height)
      (is-eq (get status event) "scheduled")
    )
    false
  )
)