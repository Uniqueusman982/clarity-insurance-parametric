;; title: policy-registry
;; version: 1.0.0
;; summary: Policy registration and analytics tracking system
;; description: Maintains comprehensive registry of insurance policies with statistics, metrics, and historical data tracking

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u200))
(define-constant err-not-found (err u201))
(define-constant err-unauthorized (err u202))
(define-constant err-invalid-params (err u203))
(define-constant err-already-registered (err u204))

;; Policy categories for analytics
(define-constant category-weather u1)
(define-constant category-travel u2)
(define-constant category-financial u3)
(define-constant category-custom u4)

;; Data Variables
(define-data-var registry-nonce uint u0)
(define-data-var total-registered-policies uint u0)
(define-data-var total-active-policies uint u0)
(define-data-var total-closed-policies uint u0)

;; Data Maps

;; Main registry map linking policy IDs to registry entries
(define-map policy-registry
  uint
  {
    policy-id: uint,
    owner: principal,
    category: uint,
    registered-at: uint,
    last-updated: uint,
    is-active: bool,
    metadata: (string-ascii 100),
    tags: (list 5 (string-ascii 20))
  }
)

;; Policy metadata and notes
(define-map policy-notes
  uint
  (list 10 {
    note: (string-ascii 200),
    added-at: uint,
    added-by: principal
  })
)

;; Category statistics
(define-map category-stats
  uint
  {
    total-policies: uint,
    active-policies: uint,
    total-coverage: uint,
    total-premiums: uint
  }
)

;; User registry tracking
(define-map user-registry
  principal
  {
    total-policies: uint,
    active-policies: uint,
    first-policy-date: uint,
    last-policy-date: uint
  }
)

;; Policy timeline events
(define-map policy-events
  uint
  (list 20 {
    event-type: (string-ascii 30),
    timestamp: uint,
    details: (string-ascii 100)
  })
)

;; Global policy index by creation date
(define-map policies-by-date
  uint
  (list 100 uint)
)

;; Search index by owner
(define-map policies-by-owner
  principal
  (list 100 uint)
)

;; Private Functions

(define-private (update-category-stats (category uint) (coverage uint) (premium uint))
  (let
    (
      (current-stats (default-to 
        { total-policies: u0, active-policies: u0, total-coverage: u0, total-premiums: u0 }
        (map-get? category-stats category)))
    )
    (map-set category-stats category
      {
        total-policies: (+ (get total-policies current-stats) u1),
        active-policies: (+ (get active-policies current-stats) u1),
        total-coverage: (+ (get total-coverage current-stats) coverage),
        total-premiums: (+ (get total-premiums current-stats) premium)
      }
    )
  )
)

(define-private (update-user-stats (user principal))
  (let
    (
      (current-stats (map-get? user-registry user))
    )
    (match current-stats
      stats
      (map-set user-registry user
        {
          total-policies: (+ (get total-policies stats) u1),
          active-policies: (+ (get active-policies stats) u1),
          first-policy-date: (get first-policy-date stats),
          last-policy-date: stacks-block-height
        }
      )
      (map-set user-registry user
        {
          total-policies: u1,
          active-policies: u1,
          first-policy-date: stacks-block-height,
          last-policy-date: stacks-block-height
        }
      )
    )
  )
)

(define-private (add-to-owner-index (owner principal) (policy-id uint))
  (let
    (
      (current-list (default-to (list) (map-get? policies-by-owner owner)))
    )
    (map-set policies-by-owner owner 
      (unwrap-panic (as-max-len? (append current-list policy-id) u100)))
  )
)

(define-private (add-to-date-index (date uint) (policy-id uint))
  (let
    (
      (current-list (default-to (list) (map-get? policies-by-date date)))
    )
    (map-set policies-by-date date 
      (unwrap-panic (as-max-len? (append current-list policy-id) u100)))
  )
)

;; Public Functions

;; Register a new policy in the registry
(define-public (register-policy
    (policy-id uint)
    (category uint)
    (metadata (string-ascii 100))
    (tags (list 5 (string-ascii 20)))
    (coverage uint)
    (premium uint))
  (let
    (
      (registry-id (+ (var-get registry-nonce) u1))
    )
    (asserts! (is-none (map-get? policy-registry policy-id)) err-already-registered)
    (asserts! (> coverage u0) err-invalid-params)
    (asserts! (> premium u0) err-invalid-params)
    
    ;; Create registry entry
    (map-set policy-registry policy-id
      {
        policy-id: policy-id,
        owner: tx-sender,
        category: category,
        registered-at: stacks-block-height,
        last-updated: stacks-block-height,
        is-active: true,
        metadata: metadata,
        tags: tags
      }
    )
    
    ;; Initialize events list
    (map-set policy-events policy-id
      (list {
        event-type: "REGISTERED",
        timestamp: stacks-block-height,
        details: metadata
      })
    )
    
    ;; Update statistics
    (var-set registry-nonce registry-id)
    (var-set total-registered-policies (+ (var-get total-registered-policies) u1))
    (var-set total-active-policies (+ (var-get total-active-policies) u1))
    (update-category-stats category coverage premium)
    (update-user-stats tx-sender)
    (add-to-owner-index tx-sender policy-id)
    (add-to-date-index stacks-block-height policy-id)
    
    (ok registry-id)
  )
)

;; Add a note to a policy
(define-public (add-policy-note
    (policy-id uint)
    (note (string-ascii 200)))
  (let
    (
      (registry-entry (unwrap! (map-get? policy-registry policy-id) err-not-found))
      (current-notes (default-to (list) (map-get? policy-notes policy-id)))
      (new-note {
        note: note,
        added-at: stacks-block-height,
        added-by: tx-sender
      })
    )
    (asserts! (is-eq tx-sender (get owner registry-entry)) err-unauthorized)
    
    (map-set policy-notes policy-id
      (unwrap-panic (as-max-len? (append current-notes new-note) u10))
    )
    
    (ok true)
  )
)

;; Add an event to policy timeline
(define-public (add-policy-event
    (policy-id uint)
    (event-type (string-ascii 30))
    (details (string-ascii 100)))
  (let
    (
      (registry-entry (unwrap! (map-get? policy-registry policy-id) err-not-found))
      (current-events (default-to (list) (map-get? policy-events policy-id)))
      (new-event {
        event-type: event-type,
        timestamp: stacks-block-height,
        details: details
      })
    )
    (asserts! (is-eq tx-sender (get owner registry-entry)) err-unauthorized)
    
    (map-set policy-events policy-id
      (unwrap-panic (as-max-len? (append current-events new-event) u20))
    )
    
    ;; Update last-updated timestamp
    (map-set policy-registry policy-id
      (merge registry-entry { last-updated: stacks-block-height })
    )
    
    (ok true)
  )
)

;; Mark policy as closed
(define-public (close-policy (policy-id uint))
  (let
    (
      (registry-entry (unwrap! (map-get? policy-registry policy-id) err-not-found))
    )
    (asserts! (is-eq tx-sender (get owner registry-entry)) err-unauthorized)
    (asserts! (get is-active registry-entry) err-invalid-params)
    
    ;; Update registry
    (map-set policy-registry policy-id
      (merge registry-entry { 
        is-active: false,
        last-updated: stacks-block-height
      })
    )
    
    ;; Update global counters
    (var-set total-active-policies (- (var-get total-active-policies) u1))
    (var-set total-closed-policies (+ (var-get total-closed-policies) u1))
    
    ;; Update category stats
    (let
      (
        (cat-stats (unwrap-panic (map-get? category-stats (get category registry-entry))))
      )
      (map-set category-stats (get category registry-entry)
        (merge cat-stats { 
          active-policies: (- (get active-policies cat-stats) u1) 
        })
      )
    )
    
    ;; Update user stats
    (let
      (
        (user-stats (unwrap-panic (map-get? user-registry (get owner registry-entry))))
      )
      (map-set user-registry (get owner registry-entry)
        (merge user-stats { 
          active-policies: (- (get active-policies user-stats) u1) 
        })
      )
    )
    
    (ok true)
  )
)

;; Read Only Functions

(define-read-only (get-registry-entry (policy-id uint))
  (map-get? policy-registry policy-id)
)

(define-read-only (get-policy-notes (policy-id uint))
  (default-to (list) (map-get? policy-notes policy-id))
)

(define-read-only (get-policy-events (policy-id uint))
  (default-to (list) (map-get? policy-events policy-id))
)

(define-read-only (get-category-stats (category uint))
  (map-get? category-stats category)
)

(define-read-only (get-user-stats (user principal))
  (map-get? user-registry user)
)

(define-read-only (get-policies-by-owner (owner principal))
  (default-to (list) (map-get? policies-by-owner owner))
)

(define-read-only (get-policies-by-date (date uint))
  (default-to (list) (map-get? policies-by-date date))
)

(define-read-only (get-global-stats)
  {
    total-registered: (var-get total-registered-policies),
    total-active: (var-get total-active-policies),
    total-closed: (var-get total-closed-policies),
    registry-nonce: (var-get registry-nonce)
  }
)

(define-read-only (is-policy-active (policy-id uint))
  (match (map-get? policy-registry policy-id)
    entry (ok (get is-active entry))
    err-not-found
  )
)
