;; BitOracle - Decentralized Prediction Market on Stacks
;; A Bitcoin-secured prediction market protocol

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-already-exists (err u102))
(define-constant err-market-closed (err u103))
(define-constant err-market-not-resolved (err u104))
(define-constant err-market-already-resolved (err u105))
(define-constant err-invalid-outcome (err u106))
(define-constant err-insufficient-balance (err u107))
(define-constant err-unauthorized (err u108))
(define-constant err-market-not-closed (err u109))

;; Data Variables
(define-data-var market-nonce uint u0)
(define-data-var platform-fee-bps uint u200) ;; 2% platform fee in basis points

;; Market status enumeration
(define-constant status-open u1)
(define-constant status-closed u2)
(define-constant status-resolved u3)

;; Data Maps
(define-map markets
  uint
  {
    creator: principal,
    question: (string-ascii 256),
    description: (string-ascii 512),
    end-block: uint,
    resolution-block: uint,
    status: uint,
    outcome: (optional uint),
    total-pool: uint,
    outcome-count: uint,
    resolver: principal
  }
)

(define-map market-outcomes
  { market-id: uint, outcome-id: uint }
  {
    description: (string-ascii 128),
    total-staked: uint
  }
)

(define-map user-positions
  { market-id: uint, user: principal, outcome-id: uint }
  uint ;; amount staked
)

(define-map user-claimed
  { market-id: uint, user: principal }
  bool
)

;; Read-only functions
(define-read-only (get-market (market-id uint))
  (map-get? markets market-id)
)

(define-read-only (get-outcome (market-id uint) (outcome-id uint))
  (map-get? market-outcomes { market-id: market-id, outcome-id: outcome-id })
)

(define-read-only (get-user-position (market-id uint) (user principal) (outcome-id uint))
  (default-to u0 (map-get? user-positions { market-id: market-id, user: user, outcome-id: outcome-id }))
)

(define-read-only (has-claimed (market-id uint) (user principal))
  (default-to false (map-get? user-claimed { market-id: market-id, user: user }))
)

(define-read-only (get-platform-fee)
  (var-get platform-fee-bps)
)

(define-read-only (calculate-payout (market-id uint) (user principal))
  (let
    (
      (market (unwrap! (get-market market-id) (err err-not-found)))
      (winning-outcome (unwrap! (get outcome market) (err err-market-not-resolved)))
      (user-stake (get-user-position market-id user winning-outcome))
      (winning-pool (get total-staked (unwrap! (get-outcome market-id winning-outcome) (err err-not-found))))
      (total-pool (get total-pool market))
      (fee-amount (/ (* total-pool (var-get platform-fee-bps)) u10000))
      (payout-pool (- total-pool fee-amount))
    )
    (if (is-eq user-stake u0)
      (ok u0)
      (ok (/ (* user-stake payout-pool) winning-pool))
    )
  )
)

;; Public functions
(define-public (create-market 
  (question (string-ascii 256))
  (description (string-ascii 512))
  (end-block uint)
  (resolution-block uint)
  (outcome-descriptions (list 10 (string-ascii 128)))
  (resolver principal)
)
  (let
    (
      (market-id (var-get market-nonce))
      (outcome-count (len outcome-descriptions))
    )
    (asserts! (> end-block block-height) (err err-market-closed))
    (asserts! (> resolution-block end-block) (err err-market-closed))
    (asserts! (> outcome-count u1) (err err-invalid-outcome))
    
    (map-set markets market-id {
      creator: tx-sender,
      question: question,
      description: description,
      end-block: end-block,
      resolution-block: resolution-block,
      status: status-open,
      outcome: none,
      total-pool: u0,
      outcome-count: outcome-count,
      resolver: resolver
    })
    
    (map create-outcome-entry 
      outcome-descriptions
      (list u0 u1 u2 u3 u4 u5 u6 u7 u8 u9)
    )
    
    (var-set market-nonce (+ market-id u1))
    (ok market-id)
  )
)

(define-private (create-outcome-entry (description (string-ascii 128)) (index uint))
  (let
    ((market-id (- (var-get market-nonce) u1)))
    (map-set market-outcomes
      { market-id: market-id, outcome-id: index }
      { description: description, total-staked: u0 }
    )
    true
  )
)

(define-public (place-bet (market-id uint) (outcome-id uint) (amount uint))
  (let
    (
      (market (unwrap! (get-market market-id) (err err-not-found)))
      (current-position (get-user-position market-id tx-sender outcome-id))
      (outcome (unwrap! (get-outcome market-id outcome-id) (err err-invalid-outcome)))
    )
    (asserts! (is-eq (get status market) status-open) (err err-market-closed))
    (asserts! (<= block-height (get end-block market)) (err err-market-closed))
    (asserts! (< outcome-id (get outcome-count market)) (err err-invalid-outcome))
    (asserts! (> amount u0) (err err-insufficient-balance))
    
    ;; Transfer STX from user to contract
    (unwrap! (stx-transfer? amount tx-sender (as-contract tx-sender)) (err err-insufficient-balance))
    
    ;; Update user position
    (map-set user-positions
      { market-id: market-id, user: tx-sender, outcome-id: outcome-id }
      (+ current-position amount)
    )
    
    ;; Update outcome total
    (map-set market-outcomes
      { market-id: market-id, outcome-id: outcome-id }
      (merge outcome { total-staked: (+ (get total-staked outcome) amount) })
    )
    
    ;; Update market total pool
    (map-set markets market-id
      (merge market { total-pool: (+ (get total-pool market) amount) })
    )
    
    (ok true)
  )
)

(define-public (resolve-market (market-id uint) (winning-outcome uint))
  (let
    (
      (market (unwrap! (get-market market-id) (err err-not-found)))
    )
    (asserts! (is-eq tx-sender (get resolver market)) (err err-unauthorized))
    (asserts! (is-eq (get status market) status-open) (err err-market-already-resolved))
    (asserts! (>= block-height (get end-block market)) (err err-market-not-closed))
    (asserts! (< winning-outcome (get outcome-count market)) (err err-invalid-outcome))
    
    (map-set markets market-id
      (merge market {
        status: status-resolved,
        outcome: (some winning-outcome)
      })
    )
    
    (ok true)
  )
)

(define-public (claim-winnings (market-id uint))
  (let
    (
      (market (unwrap! (get-market market-id) (err err-not-found)))
      (winning-outcome (unwrap! (get outcome market) (err err-market-not-resolved)))
      (payout (unwrap! (calculate-payout market-id tx-sender) (err err-not-found)))
    )
    (asserts! (is-eq (get status market) status-resolved) (err err-market-not-resolved))
    (asserts! (not (has-claimed market-id tx-sender)) (err err-already-exists))
    (asserts! (> payout u0) (err err-insufficient-balance))
    
    ;; Mark as claimed
    (map-set user-claimed
      { market-id: market-id, user: tx-sender }
      true
    )
    
    ;; Transfer winnings from contract to user
    (unwrap! (as-contract (stx-transfer? payout tx-sender tx-sender)) (err err-insufficient-balance))
    
    (ok payout)
  )
)

(define-public (close-market (market-id uint))
  (let
    (
      (market (unwrap! (get-market market-id) (err err-not-found)))
    )
    (asserts! (is-eq tx-sender (get resolver market)) (err err-unauthorized))
    (asserts! (>= block-height (get end-block market)) (err err-market-not-closed))
    
    (map-set markets market-id
      (merge market { status: status-closed })
    )
    
    (ok true)
  )
)

;; Admin functions
(define-public (set-platform-fee (new-fee-bps uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) (err err-owner-only))
    (asserts! (<= new-fee-bps u1000) (err err-invalid-outcome)) ;; Max 10%
    (var-set platform-fee-bps new-fee-bps)
    (ok true)
  )
)