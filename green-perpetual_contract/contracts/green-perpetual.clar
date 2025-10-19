;; title: green-perpetual
;; version: 1.0.0
;; summary: Perpetual swaps and funding rates for carbon credit trading
;; description: A smart contract enabling perpetual swaps with funding rate mechanism for carbon credit trading on Stacks blockchain

;; constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-insufficient-collateral (err u102))
(define-constant err-invalid-position (err u103))
(define-constant err-position-exists (err u104))
(define-constant err-invalid-amount (err u105))
(define-constant err-liquidation-threshold (err u106))
(define-constant err-unauthorized (err u107))
(define-constant err-funding-rate-error (err u108))

;; Precision constants (using 6 decimals)
(define-constant precision u1000000)
(define-constant funding-rate-precision u1000000000)

;; Risk parameters
(define-constant liquidation-ratio u8000) ;; 80% (8000/10000)
(define-constant maintenance-margin u2000) ;; 20% (2000/10000)
(define-constant max-leverage u10) ;; 10x max leverage

;; data vars
(define-data-var funding-rate-interval uint u86400) ;; 24 hours in seconds
(define-data-var current-funding-rate int 0) ;; Current funding rate (can be positive or negative)
(define-data-var last-funding-timestamp uint u0)
(define-data-var total-long-positions uint u0)
(define-data-var total-short-positions uint u0)
(define-data-var carbon-credit-price uint u1000000) ;; Price in micro-STX per carbon credit
(define-data-var protocol-fee-rate uint u30) ;; 0.3% (30/10000)
(define-data-var accumulated-fees uint u0)

;; data maps

;; Position tracking
(define-map positions
  { trader: principal }
  {
    size: uint,                    ;; Position size in carbon credits
    collateral: uint,              ;; Collateral in micro-STX
    entry-price: uint,             ;; Entry price per carbon credit
    is-long: bool,                 ;; true = long, false = short
    last-funding-timestamp: uint,  ;; Last time funding was paid
    accumulated-funding: int       ;; Accumulated funding (positive = received, negative = paid)
  }
)

;; Collateral balances
(define-map collateral-balances
  { user: principal }
  { balance: uint }
)

;; Funding rate history
(define-map funding-rate-history
  { timestamp: uint }
  { rate: int, long-open-interest: uint, short-open-interest: uint }
)

;; read only functions

;; Get position details for a trader
(define-read-only (get-position (trader principal))
  (map-get? positions { trader: trader })
)

;; Get collateral balance for a user
(define-read-only (get-collateral-balance (user principal))
  (default-to { balance: u0 } (map-get? collateral-balances { user: user }))
)

;; Get current carbon credit price
(define-read-only (get-carbon-credit-price)
  (ok (var-get carbon-credit-price))
)

;; Get current funding rate
(define-read-only (get-current-funding-rate)
  (ok (var-get current-funding-rate))
)

;; Get total open interest
(define-read-only (get-open-interest)
  (ok {
    long: (var-get total-long-positions),
    short: (var-get total-short-positions)
  })
)

;; Calculate position value
(define-read-only (calculate-position-value (size uint) (price uint))
  (ok (/ (* size price) precision))
)

;; Calculate unrealized PnL
(define-read-only (get-unrealized-pnl (trader principal))
  (match (get-position trader)
    position
      (let
        (
          (current-price (var-get carbon-credit-price))
          (entry-price (get entry-price position))
          (size (get size position))
          (is-long (get is-long position))
        )
        (if is-long
          ;; Long position: PnL = size * (current-price - entry-price) / precision
          (ok (/ (* (to-int size) (- (to-int current-price) (to-int entry-price))) (to-int precision)))
          ;; Short position: PnL = size * (entry-price - current-price) / precision
          (ok (/ (* (to-int size) (- (to-int entry-price) (to-int current-price))) (to-int precision)))
        )
      )
    err-not-found
  )
)

;; Calculate funding payment for a position
(define-read-only (calculate-funding-payment (trader principal))
  (match (get-position trader)
    position
      (let
        (
          (time-elapsed (- stacks-block-height (get last-funding-timestamp position)))
          (position-size (get size position))
          (funding-rate (var-get current-funding-rate))
          (is-long (get is-long position))
        )
        ;; Funding payment = position-size * funding-rate * time-elapsed / (precision * funding-interval)
        ;; Longs pay when rate is positive, shorts pay when rate is negative
        (if is-long
          (ok (/ (* (* (to-int position-size) funding-rate) (to-int time-elapsed))
                 (to-int (* funding-rate-precision (var-get funding-rate-interval)))))
          (ok (/ (* (* (to-int position-size) (* -1 funding-rate)) (to-int time-elapsed))
                 (to-int (* funding-rate-precision (var-get funding-rate-interval)))))
        )
      )
    err-not-found
  )
)

;; Check if position is eligible for liquidation
(define-read-only (is-liquidatable (trader principal))
  (match (get-position trader)
    position
      (match (get-unrealized-pnl trader)
        pnl
          (let
            (
              (collateral (get collateral position))
              (position-value (unwrap! (calculate-position-value (get size position) (var-get carbon-credit-price)) (ok false)))
              (total-value (if (>= pnl 0)
                            (+ collateral (to-uint pnl))
                            (if (>= collateral (to-uint (* -1 pnl)))
                              (- collateral (to-uint (* -1 pnl)))
                              u0)))
              (liquidation-threshold (/ (* position-value liquidation-ratio) u10000))
            )
            (ok (< total-value liquidation-threshold))
          )
        error (ok false)
      )
    (ok false)
  )
)

;; public functions

;; Deposit collateral
(define-public (deposit-collateral (amount uint))
  (begin
    (asserts! (> amount u0) err-invalid-amount)
    (try! (stx-transfer? amount tx-sender (as-contract tx-sender)))
    (let
      (
        (current-balance (get balance (get-collateral-balance tx-sender)))
        (new-balance (+ current-balance amount))
      )
      (map-set collateral-balances { user: tx-sender } { balance: new-balance })
      (ok new-balance)
    )
  )
)

;; Withdraw collateral (only if no position or sufficient collateral remains)
(define-public (withdraw-collateral (amount uint))
  (let
    (
      (current-balance (get balance (get-collateral-balance tx-sender)))
    )
    (asserts! (> amount u0) err-invalid-amount)
    (asserts! (>= current-balance amount) err-insufficient-collateral)

    ;; Check if user has a position
    (match (get-position tx-sender)
      position
        ;; User has a position, ensure remaining collateral is sufficient
        (let
          (
            (position-value (unwrap! (calculate-position-value (get size position) (var-get carbon-credit-price)) err-invalid-position))
            (required-margin (/ (* position-value maintenance-margin) u10000))
            (position-collateral (get collateral position))
          )
          (asserts! (>= (- position-collateral amount) required-margin) err-insufficient-collateral)

          ;; Update position collateral
          (map-set positions { trader: tx-sender }
            (merge position { collateral: (- position-collateral amount) }))

          ;; Update collateral balance and transfer
          (map-set collateral-balances { user: tx-sender } { balance: (- current-balance amount) })
          (try! (as-contract (stx-transfer? amount tx-sender tx-sender)))
          (ok (- current-balance amount))
        )
      ;; No position, just withdraw
      (begin
        (map-set collateral-balances { user: tx-sender } { balance: (- current-balance amount) })
        (try! (as-contract (stx-transfer? amount tx-sender tx-sender)))
        (ok (- current-balance amount))
      )
    )
  )
)

;; Open a position (long or short)
(define-public (open-position (size uint) (is-long bool) (collateral-amount uint))
  (let
    (
      (existing-position (get-position tx-sender))
      (current-price (var-get carbon-credit-price))
      (position-value (unwrap! (calculate-position-value size current-price) err-invalid-amount))
      (user-balance (get balance (get-collateral-balance tx-sender)))
      (fee (/ (* position-value (var-get protocol-fee-rate)) u10000))
    )
    ;; Validations
    (asserts! (is-none existing-position) err-position-exists)
    (asserts! (> size u0) err-invalid-amount)
    (asserts! (> collateral-amount u0) err-invalid-amount)
    (asserts! (>= user-balance collateral-amount) err-insufficient-collateral)

    ;; Check leverage (position value / collateral should not exceed max leverage)
    (asserts! (<= position-value (* collateral-amount max-leverage)) err-insufficient-collateral)

    ;; Check minimum margin requirement
    (let
      (
        (required-margin (/ (* position-value maintenance-margin) u10000))
        (collateral-after-fee (- collateral-amount fee))
      )
      (asserts! (>= collateral-after-fee required-margin) err-insufficient-collateral)

      ;; Create position
      (map-set positions { trader: tx-sender }
        {
          size: size,
          collateral: collateral-after-fee,
          entry-price: current-price,
          is-long: is-long,
          last-funding-timestamp: stacks-block-height,
          accumulated-funding: 0
        }
      )

      ;; Update collateral balance
      (map-set collateral-balances { user: tx-sender }
        { balance: (- user-balance collateral-amount) })

      ;; Update open interest
      (if is-long
        (var-set total-long-positions (+ (var-get total-long-positions) size))
        (var-set total-short-positions (+ (var-get total-short-positions) size))
      )

      ;; Accumulate fees
      (var-set accumulated-fees (+ (var-get accumulated-fees) fee))

      (ok true)
    )
  )
)

;; Close a position
(define-public (close-position)
  (match (get-position tx-sender)
    position
      (let
        (
          (current-price (var-get carbon-credit-price))
          (pnl (unwrap! (get-unrealized-pnl tx-sender) err-invalid-position))
          (funding-payment (unwrap! (calculate-funding-payment tx-sender) err-funding-rate-error))
          (collateral (get collateral position))
          (size (get size position))
          (is-long (get is-long position))
          (position-value (unwrap! (calculate-position-value size current-price) err-invalid-position))
          (fee (/ (* position-value (var-get protocol-fee-rate)) u10000))
        )

        ;; Calculate final settlement
        (let
          (
            (settlement (if (>= pnl 0)
                          (- (+ collateral (to-uint pnl)) fee)
                          (if (>= collateral (+ (to-uint (* -1 pnl)) fee))
                            (- collateral (+ (to-uint (* -1 pnl)) fee))
                            u0)))
            (final-settlement (if (>= funding-payment 0)
                               (+ settlement (to-uint funding-payment))
                               (if (>= settlement (to-uint (* -1 funding-payment)))
                                 (- settlement (to-uint (* -1 funding-payment)))
                                 u0)))
            (user-balance (get balance (get-collateral-balance tx-sender)))
          )

          ;; Remove position
          (map-delete positions { trader: tx-sender })

          ;; Update open interest
          (if is-long
            (var-set total-long-positions (- (var-get total-long-positions) size))
            (var-set total-short-positions (- (var-get total-short-positions) size))
          )

          ;; Update user collateral balance
          (map-set collateral-balances { user: tx-sender }
            { balance: (+ user-balance final-settlement) })

          ;; Accumulate fees
          (var-set accumulated-fees (+ (var-get accumulated-fees) fee))

          (ok final-settlement)
        )
      )
    err-not-found
  )
)

;; Update funding rate (should be called periodically)
(define-public (update-funding-rate)
  (let
    (
      (long-oi (var-get total-long-positions))
      (short-oi (var-get total-short-positions))
      (total-oi (+ long-oi short-oi))
    )
    ;; Calculate funding rate based on imbalance
    ;; If more longs than shorts, longs pay shorts (positive rate)
    ;; If more shorts than longs, shorts pay longs (negative rate)
    (let
      (
        (new-rate (if (> total-oi u0)
                    ;; Rate = (long-oi - short-oi) / total-oi * funding-rate-precision
                    (/ (* (- (to-int long-oi) (to-int short-oi)) (to-int funding-rate-precision))
                       (to-int total-oi))
                    0))
      )
      (var-set current-funding-rate new-rate)
      (var-set last-funding-timestamp stacks-block-height)

      ;; Store in history
      (map-set funding-rate-history { timestamp: stacks-block-height }
        { rate: new-rate, long-open-interest: long-oi, short-open-interest: short-oi })

      (ok new-rate)
    )
  )
)

;; Liquidate an undercollateralized position
(define-public (liquidate-position (trader principal))
  (match (get-position trader)
    position
      (begin
        ;; Check if position is liquidatable
        (asserts! (unwrap! (is-liquidatable trader) err-liquidation-threshold) err-liquidation-threshold)

        (let
          (
            (size (get size position))
            (is-long (get is-long position))
            (collateral (get collateral position))
            (liquidator-reward (/ collateral u10)) ;; 10% liquidation reward
            (liquidator-balance (get balance (get-collateral-balance tx-sender)))
          )

          ;; Remove position
          (map-delete positions { trader: trader })

          ;; Update open interest
          (if is-long
            (var-set total-long-positions (- (var-get total-long-positions) size))
            (var-set total-short-positions (- (var-get total-short-positions) size))
          )

          ;; Reward liquidator
          (map-set collateral-balances { user: tx-sender }
            { balance: (+ liquidator-balance liquidator-reward) })

          ;; Remaining collateral goes to protocol fees
          (var-set accumulated-fees (+ (var-get accumulated-fees) (- collateral liquidator-reward)))

          (ok liquidator-reward)
        )
      )
    err-not-found
  )
)

;; Admin: Update carbon credit price oracle (in production, this would be from a price feed)
(define-public (update-carbon-credit-price (new-price uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (> new-price u0) err-invalid-amount)
    (var-set carbon-credit-price new-price)
    (ok new-price)
  )
)

;; Admin: Update protocol fee rate
(define-public (set-protocol-fee-rate (new-rate uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (<= new-rate u1000) err-invalid-amount) ;; Max 10% fee
    (var-set protocol-fee-rate new-rate)
    (ok new-rate)
  )
)

;; Admin: Withdraw accumulated fees
(define-public (withdraw-fees (amount uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (<= amount (var-get accumulated-fees)) err-insufficient-collateral)
    (var-set accumulated-fees (- (var-get accumulated-fees) amount))
    (try! (as-contract (stx-transfer? amount tx-sender contract-owner)))
    (ok amount)
  )
)
