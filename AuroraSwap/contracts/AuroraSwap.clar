;; AuroraSwap - Decentralized Exchange Protocol
;; Constant-product AMM on Stacks with Bitcoin finality

;; Constants
(define-constant swap-admin tx-sender)
(define-constant err-unauthorized (err u300))
(define-constant err-paused (err u301))
(define-constant err-insufficient-liquidity (err u302))
(define-constant err-invalid-value (err u303))
(define-constant err-slippage-exceeded (err u304))
(define-constant err-zero-amount (err u305))
(define-constant err-pool-exists (err u306))
(define-constant err-pool-not-found (err u307))
(define-constant err-insufficient-balance (err u308))

(define-constant basis-points u1000)
(define-constant swap-fee u3) ;; 0.3% fee per swap

;; State Variables
(define-data-var pool-id-nonce uint u0)

;; Storage Maps
(define-map aurora-pools
  { pool-id: uint }
  {
    token-first: principal,
    token-second: principal,
    reserve-first: uint,
    reserve-second: uint,
    aurora-supply: uint
  }
)

(define-map aurora-holdings
  { pool-id: uint, liquidity-provider: principal }
  { aurora-amount: uint }
)

(define-map pool-directory
  { deployer: principal, token-first: principal, token-second: principal }
  { pool-id: uint }
)

;; Read-only Functions

(define-read-only (get-pool (pool-id uint))
  (map-get? aurora-pools { pool-id: pool-id })
)

(define-read-only (get-aurora-holding (pool-id uint) (liquidity-provider principal))
  (default-to
    { aurora-amount: u0 }
    (map-get? aurora-holdings { pool-id: pool-id, liquidity-provider: liquidity-provider })
  )
)

(define-read-only (lookup-pool (token-first principal) (token-second principal))
  (map-get? pool-directory { deployer: swap-admin, token-first: token-first, token-second: token-second })
)

(define-read-only (calculate-output (amount-in uint) (reserve-in uint) (reserve-out uint))
  (let
    (
      (amount-in-with-fee (- (* amount-in (- basis-points swap-fee)) u0))
      (numerator (* amount-in-with-fee reserve-out))
      (denominator (+ (* reserve-in basis-points) amount-in-with-fee))
    )
    (ok (/ numerator denominator))
  )
)

(define-read-only (estimate-output (pool-id uint) (token-in principal) (amount-in uint))
  (let
    (
      (pool (unwrap! (get-pool pool-id) err-pool-not-found))
      (token-first (get token-first pool))
      (token-second (get token-second pool))
      (reserve-first (get reserve-first pool))
      (reserve-second (get reserve-second pool))
    )
    (if (is-eq token-in token-first)
      (calculate-output amount-in reserve-first reserve-second)
      (if (is-eq token-in token-second)
        (calculate-output amount-in reserve-second reserve-first)
        err-pool-not-found
      )
    )
  )
)

;; Helper Functions

(define-private (min-of (x uint) (y uint))
  (if (< x y) x y)
)

;; Public Functions

(define-public (initialize-pool (token-first principal) (token-second principal) (seed-first uint) (seed-second uint))
  (let
    (
      (pool-id (var-get pool-id-nonce))
      (initial-aurora (sqrti (* seed-first seed-second)))
    )
    (asserts! (> seed-first u0) err-zero-amount)
    (asserts! (> seed-second u0) err-zero-amount)
    (asserts! (is-none (lookup-pool token-first token-second)) err-pool-exists)

    ;; Store pool state
    (map-set aurora-pools
      { pool-id: pool-id }
      {
        token-first: token-first,
        token-second: token-second,
        reserve-first: seed-first,
        reserve-second: seed-second,
        aurora-supply: initial-aurora
      }
    )

    ;; Register pool
    (map-set pool-directory
      { deployer: swap-admin, token-first: token-first, token-second: token-second }
      { pool-id: pool-id }
    )

    ;; Credit initial aurora tokens
    (map-set aurora-holdings
      { pool-id: pool-id, liquidity-provider: tx-sender }
      { aurora-amount: initial-aurora }
    )

    ;; Advance nonce
    (var-set pool-id-nonce (+ pool-id u1))

    (ok pool-id)
  )
)

(define-public (add-to-pool (pool-id uint) (amount-first uint) (amount-second uint) (min-aurora uint))
  (let
    (
      (pool (unwrap! (get-pool pool-id) err-pool-not-found))
      (reserve-first (get reserve-first pool))
      (reserve-second (get reserve-second pool))
      (aurora-supply (get aurora-supply pool))
      (aurora-minted (min-of
        (/ (* amount-first aurora-supply) reserve-first)
        (/ (* amount-second aurora-supply) reserve-second)
      ))
      (current-aurora (get aurora-amount (get-aurora-holding pool-id tx-sender)))
    )
    (asserts! (> amount-first u0) err-zero-amount)
    (asserts! (> amount-second u0) err-zero-amount)
    (asserts! (>= aurora-minted min-aurora) err-slippage-exceeded)

    ;; Update reserves
    (map-set aurora-pools
      { pool-id: pool-id }
      (merge pool {
        reserve-first: (+ reserve-first amount-first),
        reserve-second: (+ reserve-second amount-second),
        aurora-supply: (+ aurora-supply aurora-minted)
      })
    )

    ;; Update aurora holding
    (map-set aurora-holdings
      { pool-id: pool-id, liquidity-provider: tx-sender }
      { aurora-amount: (+ current-aurora aurora-minted) }
    )

    (ok aurora-minted)
  )
)

(define-public (remove-from-pool (pool-id uint) (aurora-burned uint) (min-first uint) (min-second uint))
  (let
    (
      (pool (unwrap! (get-pool pool-id) err-pool-not-found))
      (reserve-first (get reserve-first pool))
      (reserve-second (get reserve-second pool))
      (aurora-supply (get aurora-supply pool))
      (current-aurora (get aurora-amount (get-aurora-holding pool-id tx-sender)))
      (out-first (/ (* aurora-burned reserve-first) aurora-supply))
      (out-second (/ (* aurora-burned reserve-second) aurora-supply))
    )
    (asserts! (> aurora-burned u0) err-zero-amount)
    (asserts! (>= current-aurora aurora-burned) err-insufficient-balance)
    (asserts! (>= out-first min-first) err-slippage-exceeded)
    (asserts! (>= out-second min-second) err-slippage-exceeded)

    ;; Update reserves
    (map-set aurora-pools
      { pool-id: pool-id }
      (merge pool {
        reserve-first: (- reserve-first out-first),
        reserve-second: (- reserve-second out-second),
        aurora-supply: (- aurora-supply aurora-burned)
      })
    )

    ;; Update aurora holding
    (map-set aurora-holdings
      { pool-id: pool-id, liquidity-provider: tx-sender }
      { aurora-amount: (- current-aurora aurora-burned) }
    )

    (ok { out-first: out-first, out-second: out-second })
  )
)

(define-public (exchange-first-for-second (pool-id uint) (amount-in uint) (min-out uint))
  (let
    (
      (pool (unwrap! (get-pool pool-id) err-pool-not-found))
      (reserve-first (get reserve-first pool))
      (reserve-second (get reserve-second pool))
      (amount-out (unwrap! (calculate-output amount-in reserve-first reserve-second) err-invalid-value))
    )
    (asserts! (> amount-in u0) err-zero-amount)
    (asserts! (>= amount-out min-out) err-slippage-exceeded)

    ;; Update reserves
    (map-set aurora-pools
      { pool-id: pool-id }
      (merge pool {
        reserve-first: (+ reserve-first amount-in),
        reserve-second: (- reserve-second amount-out)
      })
    )

    (ok amount-out)
  )
)

(define-public (exchange-second-for-first (pool-id uint) (amount-in uint) (min-out uint))
  (let
    (
      (pool (unwrap! (get-pool pool-id) err-pool-not-found))
      (reserve-first (get reserve-first pool))
      (reserve-second (get reserve-second pool))
      (amount-out (unwrap! (calculate-output amount-in reserve-second reserve-first) err-invalid-value))
    )
    (asserts! (> amount-in u0) err-zero-amount)
    (asserts! (>= amount-out min-out) err-slippage-exceeded)

    ;; Update reserves
    (map-set aurora-pools
      { pool-id: pool-id }
      (merge pool {
        reserve-first: (- reserve-first amount-out),
        reserve-second: (+ reserve-second amount-in)
      })
    )

    (ok amount-out)
  )
)