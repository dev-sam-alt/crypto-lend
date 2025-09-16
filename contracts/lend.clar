;; CryptoLend Protocol - Decentralized Lending & Borrowing Platform
;; A comprehensive DeFi lending protocol with collateral management and interest accrual

;; Constants
(define-constant PROTOCOL-ADMIN tx-sender)
(define-constant ERR-UNAUTHORIZED (err u400))
(define-constant ERR-LOAN-NOT-FOUND (err u401))
(define-constant ERR-INSUFFICIENT-COLLATERAL (err u402))
(define-constant ERR-LOAN-ACTIVE (err u403))
(define-constant ERR-LOAN-DEFAULTED (err u404))
(define-constant ERR-ALREADY-REPAID (err u405))
(define-constant ERR-INSUFFICIENT-LIQUIDITY (err u406))
(define-constant ERR-INVALID-AMOUNT (err u407))
(define-constant ERR-COLLATERAL-RATIO-LOW (err u408))
(define-constant ERR-PROTOCOL-PAUSED (err u409))
(define-constant ERR-LOAN-NOT-DUE (err u410))

;; Protocol Configuration
(define-constant LOAN-TERM u4320) ;; ~30 days in blocks
(define-constant MIN-COLLATERAL-RATIO u15000) ;; 150% (basis points)
(define-constant LIQUIDATION-THRESHOLD u12000) ;; 120% (basis points)
(define-constant BASE-INTEREST-RATE u500) ;; 5% annual (basis points)
(define-constant LIQUIDATION-PENALTY u1000) ;; 10% penalty (basis points)
(define-constant MIN-LOAN-AMOUNT u10000) ;; Minimum loan size

;; Protocol State
(define-data-var total-liquidity uint u0)
(define-data-var loan-counter uint u0)
(define-data-var protocol-paused bool false)
(define-data-var total-borrowed uint u0)
(define-data-var protocol-reserves uint u0)

;; Storage Maps
(define-map active-loans
    uint
    {
        borrower: principal,
        principal-amount: uint,
        collateral-amount: uint,
        interest-rate: uint,
        loan-start: uint,
        loan-end: uint,
        repaid: bool,
        liquidated: bool,
        accrued-interest: uint,
        collateral-type: (string-ascii 20)
    }
)

(define-map lender-deposits principal uint)
(define-map borrower-collateral principal uint)
(define-map loan-history 
    {borrower: principal, loan-id: uint}
    {amount: uint, repaid-at: (optional uint)}
)

(define-map interest-earned principal uint)
(define-map liquidation-queue uint principal) ;; loan-id -> liquidator

;; Authorization helpers
(define-private (is-protocol-admin)
    (is-eq tx-sender PROTOCOL-ADMIN)
)

(define-private (calculate-interest (principal uint) (rate uint) (blocks uint))
    ;; Simple interest calculation: principal * rate * time / (10000 * blocks-per-year)
    (/ (* (* principal rate) blocks) (* u10000 u52560)) ;; ~365 days in blocks
)

;; Protocol management
(define-public (pause-protocol (paused bool))
    (begin
        (asserts! (is-protocol-admin) ERR-UNAUTHORIZED)
        (var-set protocol-paused paused)
        (ok true)
    )
)

;; Liquidity provision
(define-public (provide-liquidity (amount uint))
    (begin
        (asserts! (not (var-get protocol-paused)) ERR-PROTOCOL-PAUSED)
        (asserts! (> amount u0) ERR-INVALID-AMOUNT)
        
        (map-set lender-deposits tx-sender 
            (+ (default-to u0 (map-get? lender-deposits tx-sender)) amount))
        (var-set total-liquidity (+ (var-get total-liquidity) amount))
        (ok true)
    )
)

;; Withdraw liquidity
(define-public (withdraw-liquidity (amount uint))
    (let (
        (current-deposit (default-to u0 (map-get? lender-deposits tx-sender)))
        (available-liquidity (- (var-get total-liquidity) (var-get total-borrowed)))
    )
        (asserts! (>= current-deposit amount) ERR-INSUFFICIENT-LIQUIDITY)
        (asserts! (>= available-liquidity amount) ERR-INSUFFICIENT-LIQUIDITY)
        
        (map-set lender-deposits tx-sender (- current-deposit amount))
        (var-set total-liquidity (- (var-get total-liquidity) amount))
        (ok true)
    )
)

;; Deposit collateral
(define-public (deposit-collateral (amount uint) (collateral-type (string-ascii 20)))
    (begin
        (asserts! (not (var-get protocol-paused)) ERR-PROTOCOL-PAUSED)
        (asserts! (> amount u0) ERR-INVALID-AMOUNT)
        
        (map-set borrower-collateral tx-sender 
            (+ (default-to u0 (map-get? borrower-collateral tx-sender)) amount))
        (ok true)
    )
)

;; Request loan
(define-public (request-loan (loan-amount uint) (collateral-type (string-ascii 20)))
    (let (
        (borrower-collateral-balance (default-to u0 (map-get? borrower-collateral tx-sender)))
        (required-collateral (/ (* loan-amount MIN-COLLATERAL-RATIO) u10000))
        (available-liquidity (- (var-get total-liquidity) (var-get total-borrowed)))
        (loan-id (var-get loan-counter))
        (current-interest-rate BASE-INTEREST-RATE)
    )
        (asserts! (not (var-get protocol-paused)) ERR-PROTOCOL-PAUSED)
        (asserts! (>= loan-amount MIN-LOAN-AMOUNT) ERR-INVALID-AMOUNT)
        (asserts! (>= borrower-collateral-balance required-collateral) ERR-INSUFFICIENT-COLLATERAL)
        (asserts! (>= available-liquidity loan-amount) ERR-INSUFFICIENT-LIQUIDITY)
        
        ;; Create loan record
        (map-set active-loans loan-id {
            borrower: tx-sender,
            principal-amount: loan-amount,
            collateral-amount: required-collateral,
            interest-rate: current-interest-rate,
            loan-start: block-height,
            loan-end: (+ block-height LOAN-TERM),
            repaid: false,
            liquidated: false,
            accrued-interest: u0,
            collateral-type: collateral-type
        })
        
        ;; Update protocol state
        (var-set loan-counter (+ loan-id u1))
        (var-set total-borrowed (+ (var-get total-borrowed) loan-amount))
        
        ;; Lock borrower's collateral
        (map-set borrower-collateral tx-sender 
            (- borrower-collateral-balance required-collateral))
        
        ;; Record loan history
        (map-set loan-history {borrower: tx-sender, loan-id: loan-id}
            {amount: loan-amount, repaid-at: none})
        
        (ok loan-id)
    )
)

;; Repay loan
(define-public (repay-loan (loan-id uint))
    (let (
        (loan (unwrap! (map-get? active-loans loan-id) ERR-LOAN-NOT-FOUND))
        (time-elapsed (- block-height (get loan-start loan)))
        (interest-due (calculate-interest 
            (get principal-amount loan) 
            (get interest-rate loan) 
            time-elapsed))
        (total-due (+ (get principal-amount loan) interest-due))
    )
        (asserts! (is-eq tx-sender (get borrower loan)) ERR-UNAUTHORIZED)
        (asserts! (not (get repaid loan)) ERR-ALREADY-REPAID)
        (asserts! (not (get liquidated loan)) ERR-LOAN-DEFAULTED)
        
        ;; Update loan status
        (map-set active-loans loan-id 
            (merge loan {repaid: true, accrued-interest: interest-due}))
        
        ;; Release collateral back to borrower
        (map-set borrower-collateral (get borrower loan)
            (+ (default-to u0 (map-get? borrower-collateral (get borrower loan)))
               (get collateral-amount loan)))
        
        ;; Update protocol state
        (var-set total-borrowed (- (var-get total-borrowed) (get principal-amount loan)))
        (var-set protocol-reserves (+ (var-get protocol-reserves) 
            (/ (* interest-due u2000) u10000))) ;; 20% to reserves
        
        ;; Distribute interest to lenders (80%)
        (let ((lender-interest (- interest-due (/ (* interest-due u2000) u10000))))
            (map-set interest-earned tx-sender 
                (+ (default-to u0 (map-get? interest-earned tx-sender)) lender-interest)))
        
        ;; Update loan history
        (map-set loan-history {borrower: tx-sender, loan-id: loan-id}
            {amount: (get principal-amount loan), repaid-at: (some block-height)})
        
        (ok total-due)
    )
)

;; Liquidate undercollateralized loan
(define-public (liquidate-loan (loan-id uint))
    (let (
        (loan (unwrap! (map-get? active-loans loan-id) ERR-LOAN-NOT-FOUND))
        (current-collateral-ratio (/ (* (get collateral-amount loan) u10000) 
                                     (get principal-amount loan)))
        (liquidation-bonus (/ (* (get collateral-amount loan) LIQUIDATION-PENALTY) u10000))
    )
        (asserts! (not (var-get protocol-paused)) ERR-PROTOCOL-PAUSED)
        (asserts! (not (get repaid loan)) ERR-ALREADY-REPAID)
        (asserts! (not (get liquidated loan)) ERR-LOAN-DEFAULTED)
        (asserts! (or (< current-collateral-ratio LIQUIDATION-THRESHOLD)
                     (> block-height (get loan-end loan))) ERR-COLLATERAL-RATIO-LOW)
        
        ;; Mark loan as liquidated
        (map-set active-loans loan-id (merge loan {liquidated: true}))
        
        ;; Transfer collateral to liquidator (minus penalty to reserves)
        (map-set borrower-collateral tx-sender 
            (+ (default-to u0 (map-get? borrower-collateral tx-sender))
               (- (get collateral-amount loan) liquidation-bonus)))
        
        ;; Add penalty to protocol reserves
        (var-set protocol-reserves (+ (var-get protocol-reserves) liquidation-bonus))
        
        ;; Update total borrowed
        (var-set total-borrowed (- (var-get total-borrowed) (get principal-amount loan)))
        
        ;; Record liquidator
        (map-set liquidation-queue loan-id tx-sender)
        
        (ok true)
    )
)

;; Extend loan term (with additional interest)
(define-public (extend-loan (loan-id uint) (additional-blocks uint))
    (let (
        (loan (unwrap! (map-get? active-loans loan-id) ERR-LOAN-NOT-FOUND))
        (extension-fee (/ (* (get principal-amount loan) u100) u10000)) ;; 1% extension fee
    )
        (asserts! (is-eq tx-sender (get borrower loan)) ERR-UNAUTHORIZED)
        (asserts! (not (get repaid loan)) ERR-ALREADY-REPAID)
        (asserts! (not (get liquidated loan)) ERR-LOAN-DEFAULTED)
        (asserts! (<= additional-blocks LOAN-TERM) ERR-INVALID-AMOUNT)
        
        ;; Update loan end date
        (map-set active-loans loan-id 
            (merge loan {loan-end: (+ (get loan-end loan) additional-blocks)}))
        
        ;; Collect extension fee
        (var-set protocol-reserves (+ (var-get protocol-reserves) extension-fee))
        
        (ok true)
    )
)

;; Claim earned interest
(define-public (claim-interest)
    (let (
        (earned-interest (default-to u0 (map-get? interest-earned tx-sender)))
    )
        (asserts! (> earned-interest u0) ERR-INVALID-AMOUNT)
        
        (map-set interest-earned tx-sender u0)
        (ok earned-interest)
    )
)

;; Read-only functions
(define-read-only (get-loan-details (loan-id uint))
    (map-get? active-loans loan-id)
)

(define-read-only (get-borrower-collateral (borrower principal))
    (default-to u0 (map-get? borrower-collateral borrower))
)

(define-read-only (get-lender-deposits (lender principal))
    (default-to u0 (map-get? lender-deposits lender))
)

(define-read-only (get-loan-health (loan-id uint))
    (match (map-get? active-loans loan-id)
        loan (let (
                (collateral-ratio (/ (* (get collateral-amount loan) u10000) 
                                   (get principal-amount loan)))
                (time-remaining (if (> (get loan-end loan) block-height)
                                  (- (get loan-end loan) block-height)
                                  u0))
            )
            (some {
                collateral-ratio: collateral-ratio,
                liquidation-risk: (< collateral-ratio LIQUIDATION-THRESHOLD),
                time-remaining: time-remaining,
                overdue: (> block-height (get loan-end loan))
            }))
        none)
)

(define-read-only (get-protocol-stats)
    {
        total-liquidity: (var-get total-liquidity),
        total-borrowed: (var-get total-borrowed),
        utilization-rate: (if (> (var-get total-liquidity) u0)
                            (/ (* (var-get total-borrowed) u10000) (var-get total-liquidity))
                            u0),
        protocol-reserves: (var-get protocol-reserves),
        total-loans: (var-get loan-counter),
        protocol-paused: (var-get protocol-paused)
    }
)

(define-read-only (get-interest-earned (lender principal))
    (default-to u0 (map-get? interest-earned lender))
)

(define-read-only (calculate-loan-cost (principal uint) (blocks uint))
    (let ((interest (calculate-interest principal BASE-INTEREST-RATE blocks)))
        {
            principal: principal,
            interest: interest,
            total: (+ principal interest),
            required-collateral: (/ (* principal MIN-COLLATERAL-RATIO) u10000)
        }
    )
)