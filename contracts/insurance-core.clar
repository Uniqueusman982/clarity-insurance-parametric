;; title: insurance-core
;; version: 1.0.0
;; summary: Core parametric insurance contract with oracle-driven automated payouts
;; description: Creates insurance policies, defines payout conditions, consumes oracle triggers, and issues instant automated payouts

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-unauthorized (err u102))
(define-constant err-invalid-params (err u103))
(define-constant err-policy-expired (err u104))
(define-constant err-policy-inactive (err u105))
(define-constant err-insufficient-funds (err u106))
(define-constant err-already-triggered (err u107))
(define-constant err-not-expired (err u108))

;; Policy status codes
(define-constant status-active u1)
(define-constant status-triggered u2)
(define-constant status-expired u3)
(define-constant status-cancelled u4)

;; Policy types
(define-constant type-weather u1)
(define-constant type-flight u2)
(define-constant type-risk-index u3)

;; Data Variables
(define-data-var policy-nonce uint u0)
(define-data-var total-premium-collected uint u0)
(define-data-var total-payouts-made uint u0)
(define-data-var platform-treasury uint u0)

;; Data Maps
(define-map policies
  uint
  {
    holder: principal,
    policy-type: uint,
    coverage-amount: uint,
    premium: uint,
    status: uint,
    created-at: uint,
    expires-at: uint,
    trigger-param: (string-ascii 50),
    trigger-threshold: uint,
    payout-amount: uint
  }
)

(define-map policy-payouts
  uint
  {
    paid: bool,
    paid-at: uint,
    triggered-value: uint
  }
)

(define-map authorized-oracles principal bool)

(define-map oracle-data
  (string-ascii 50)
  {
    value: uint,
    updated-at: uint,
    oracle: principal
  }
)

(define-map user-policies principal (list 100 uint))

;; Private Functions
(define-private (is-authorized-oracle (caller principal))
  (default-to false (map-get? authorized-oracles caller))
)

(define-private (check-trigger-condition (policy-id uint) (oracle-value uint))
  (let
    (
      (policy (unwrap! (map-get? policies policy-id) false))
    )
    (>= oracle-value (get trigger-threshold policy))
  )
)

(define-private (add-policy-to-user (user principal) (policy-id uint))
  (let
    (
      (current-policies (default-to (list) (map-get? user-policies user)))
    )
    (map-set user-policies user (unwrap-panic (as-max-len? (append current-policies policy-id) u100)))
  )
)

;; Public Functions

;; Create a new insurance policy
(define-public (create-policy
    (policy-type uint)
    (coverage-amount uint)
    (premium uint)
    (duration uint)
    (trigger-param (string-ascii 50))
    (trigger-threshold uint)
    (payout-amount uint))
  (let
    (
      (policy-id (+ (var-get policy-nonce) u1))
      (current-block stacks-block-height)
    )
    (asserts! (> coverage-amount u0) err-invalid-params)
    (asserts! (> premium u0) err-invalid-params)
    (asserts! (> duration u0) err-invalid-params)
    (asserts! (> payout-amount u0) err-invalid-params)
    (asserts! (<= payout-amount coverage-amount) err-invalid-params)
    
    ;; Transfer premium from user to contract
    (try! (stx-transfer? premium tx-sender (as-contract tx-sender)))
    
    ;; Create policy
    (map-set policies policy-id
      {
        holder: tx-sender,
        policy-type: policy-type,
        coverage-amount: coverage-amount,
        premium: premium,
        status: status-active,
        created-at: current-block,
        expires-at: (+ current-block duration),
        trigger-param: trigger-param,
        trigger-threshold: trigger-threshold,
        payout-amount: payout-amount
      }
    )
    
    ;; Update tracking
    (var-set policy-nonce policy-id)
    (var-set total-premium-collected (+ (var-get total-premium-collected) premium))
    (var-set platform-treasury (+ (var-get platform-treasury) premium))
    (add-policy-to-user tx-sender policy-id)
    
    (ok policy-id)
  )
)

;; Oracle submits trigger data
(define-public (submit-oracle-data (param (string-ascii 50)) (value uint))
  (begin
    (asserts! (is-authorized-oracle tx-sender) err-unauthorized)
    
    ;; Store oracle data
    (map-set oracle-data param
      {
        value: value,
        updated-at: stacks-block-height,
        oracle: tx-sender
      }
    )
    
    (ok true)
  )
)

;; Process automatic payout based on oracle trigger
(define-public (process-payout (policy-id uint))
  (let
    (
      (policy (unwrap! (map-get? policies policy-id) err-not-found))
      (oracle-info (unwrap! (map-get? oracle-data (get trigger-param policy)) err-not-found))
      (payout-info (map-get? policy-payouts policy-id))
    )
    ;; Verify policy is active
    (asserts! (is-eq (get status policy) status-active) err-policy-inactive)
    
    ;; Check not already paid
    (asserts! (is-none payout-info) err-already-triggered)
    
    ;; Check not expired
    (asserts! (< stacks-block-height (get expires-at policy)) err-policy-expired)
    
    ;; Check trigger condition
    (asserts! (check-trigger-condition policy-id (get value oracle-info)) err-invalid-params)
    
    ;; Ensure sufficient treasury funds
    (asserts! (>= (var-get platform-treasury) (get payout-amount policy)) err-insufficient-funds)
    
    ;; Execute payout
    (try! (as-contract (stx-transfer? (get payout-amount policy) tx-sender (get holder policy))))
    
    ;; Update policy status
    (map-set policies policy-id (merge policy { status: status-triggered }))
    
    ;; Record payout
    (map-set policy-payouts policy-id
      {
        paid: true,
        paid-at: stacks-block-height,
        triggered-value: (get value oracle-info)
      }
    )
    
    ;; Update statistics
    (var-set total-payouts-made (+ (var-get total-payouts-made) (get payout-amount policy)))
    (var-set platform-treasury (- (var-get platform-treasury) (get payout-amount policy)))
    
    (ok true)
  )
)

;; Cancel policy before expiration (partial refund)
(define-public (cancel-policy (policy-id uint))
  (let
    (
      (policy (unwrap! (map-get? policies policy-id) err-not-found))
      (refund-amount (/ (get premium policy) u2))
    )
    (asserts! (is-eq tx-sender (get holder policy)) err-unauthorized)
    (asserts! (is-eq (get status policy) status-active) err-policy-inactive)
    (asserts! (< stacks-block-height (get expires-at policy)) err-policy-expired)
    
    ;; Refund 50% of premium
    (try! (as-contract (stx-transfer? refund-amount tx-sender (get holder policy))))
    
    ;; Update policy status
    (map-set policies policy-id (merge policy { status: status-cancelled }))
    (var-set platform-treasury (- (var-get platform-treasury) refund-amount))
    
    (ok refund-amount)
  )
)

;; Mark expired policies
(define-public (expire-policy (policy-id uint))
  (let
    (
      (policy (unwrap! (map-get? policies policy-id) err-not-found))
    )
    (asserts! (is-eq (get status policy) status-active) err-policy-inactive)
    (asserts! (>= stacks-block-height (get expires-at policy)) err-not-expired)
    
    ;; Update policy status
    (map-set policies policy-id (merge policy { status: status-expired }))
    
    (ok true)
  )
)

;; Admin function to authorize oracle
(define-public (authorize-oracle (oracle principal))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (ok (map-set authorized-oracles oracle true))
  )
)

;; Admin function to revoke oracle
(define-public (revoke-oracle (oracle principal))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (ok (map-delete authorized-oracles oracle))
  )
)

;; Admin function to add funds to treasury
(define-public (fund-treasury (amount uint))
  (begin
    (try! (stx-transfer? amount tx-sender (as-contract tx-sender)))
    (var-set platform-treasury (+ (var-get platform-treasury) amount))
    (ok true)
  )
)

;; Read Only Functions

(define-read-only (get-policy (policy-id uint))
  (map-get? policies policy-id)
)

(define-read-only (get-policy-payout (policy-id uint))
  (map-get? policy-payouts policy-id)
)

(define-read-only (get-oracle-data (param (string-ascii 50)))
  (map-get? oracle-data param)
)

(define-read-only (get-user-policies (user principal))
  (default-to (list) (map-get? user-policies user))
)

(define-read-only (is-oracle-authorized (oracle principal))
  (is-authorized-oracle oracle)
)

(define-read-only (get-platform-stats)
  {
    total-policies: (var-get policy-nonce),
    total-premium-collected: (var-get total-premium-collected),
    total-payouts-made: (var-get total-payouts-made),
    treasury-balance: (var-get platform-treasury)
  }
)

(define-read-only (get-contract-balance)
  (stx-get-balance (as-contract tx-sender))
)
