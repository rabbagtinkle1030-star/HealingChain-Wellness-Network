;; traditional-medicine-tracker
;; A knowledge preservation system that documents and validates traditional healing practices

;; Constants
(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_UNAUTHORIZED (err u3001))
(define-constant ERR_REMEDY_NOT_FOUND (err u3002))
(define-constant ERR_INVALID_SAFETY_LEVEL (err u3004))
(define-constant ERR_INVALID_EFFECTIVENESS (err u3005))
(define-constant ERR_NOT_CONTRIBUTOR (err u3006))
(define-constant MAX_SAFETY_LEVEL u5)
(define-constant MIN_SAFETY_LEVEL u1)
(define-constant MAX_EFFECTIVENESS u10)
(define-constant MIN_EFFECTIVENESS u1)

;; Data structures
(define-map herbal-remedies uint {
  name: (string-ascii 128),
  traditional-uses: (string-ascii 512),
  preparation-method: (string-ascii 512),
  cultural-origin: (string-ascii 128),
  contributor: principal,
  safety-level: uint,
  effectiveness-rating: uint,
  validation-status: (string-ascii 16),
  creation-block: uint,
  usage-count: uint
})

(define-map contributor-profiles principal {
  name: (string-ascii 64),
  credentials: (string-ascii 256),
  cultural-background: (string-ascii 128),
  contributions-count: uint,
  reputation-points: uint,
  verified-expert: bool
})

;; Tracking variables
(define-data-var next-remedy-id uint u1)
(define-data-var total-remedies uint u0)

;; Private functions
(define-private (is-valid-safety-level (level uint))
  (and (>= level MIN_SAFETY_LEVEL) (<= level MAX_SAFETY_LEVEL))
)

(define-private (is-valid-effectiveness (rating uint))
  (and (>= rating MIN_EFFECTIVENESS) (<= rating MAX_EFFECTIVENESS))
)

;; Public functions

;; Register as a knowledge contributor
(define-public (register-contributor
  (name (string-ascii 64))
  (credentials (string-ascii 256))
  (cultural-background (string-ascii 128))
)
  (let ((contributor tx-sender))
    (map-set contributor-profiles contributor {
      name: name,
      credentials: credentials,
      cultural-background: cultural-background,
      contributions-count: u0,
      reputation-points: u0,
      verified-expert: false
    })
    (ok true)
  )
)

;; Submit a herbal remedy
(define-public (submit-remedy
  (name (string-ascii 128))
  (traditional-uses (string-ascii 512))
  (preparation-method (string-ascii 512))
  (cultural-origin (string-ascii 128))
  (safety-level uint)
)
  (let ((remedy-id (var-get next-remedy-id))
        (contributor tx-sender))
    
    (asserts! (is-valid-safety-level safety-level) ERR_INVALID_SAFETY_LEVEL)
    
    (map-set herbal-remedies remedy-id {
      name: name,
      traditional-uses: traditional-uses,
      preparation-method: preparation-method,
      cultural-origin: cultural-origin,
      contributor: contributor,
      safety-level: safety-level,
      effectiveness-rating: u0,
      validation-status: "pending",
      creation-block: stacks-block-height,
      usage-count: u0
    })
    
    (var-set next-remedy-id (+ remedy-id u1))
    (var-set total-remedies (+ (var-get total-remedies) u1))
    
    (ok remedy-id)
  )
)

;; Validate remedy (expert only)
(define-public (validate-remedy (remedy-id uint) (approved bool) (effectiveness-rating uint))
  (let ((remedy (unwrap! (map-get? herbal-remedies remedy-id) ERR_REMEDY_NOT_FOUND))
        (validator tx-sender))
    
    (asserts! (is-some (map-get? contributor-profiles validator)) ERR_NOT_CONTRIBUTOR)
    (asserts! (is-valid-effectiveness effectiveness-rating) ERR_INVALID_EFFECTIVENESS)
    
    (map-set herbal-remedies remedy-id (merge remedy {
      validation-status: (if approved "validated" "rejected"),
      effectiveness-rating: effectiveness-rating
    }))
    
    (ok true)
  )
)

;; Read-only functions
(define-read-only (get-remedy (remedy-id uint))
  (map-get? herbal-remedies remedy-id)
)

(define-read-only (get-contributor-profile (contributor principal))
  (map-get? contributor-profiles contributor)
)

(define-read-only (get-total-remedies)
  (var-get total-remedies)
)

(define-read-only (is-remedy-validated (remedy-id uint))
  (match (map-get? herbal-remedies remedy-id)
    remedy (is-eq (get validation-status remedy) "validated")
    false
  )
)

(define-read-only (get-remedy-safety-level (remedy-id uint))
  (match (map-get? herbal-remedies remedy-id)
    remedy (get safety-level remedy)
    u0
  )
)