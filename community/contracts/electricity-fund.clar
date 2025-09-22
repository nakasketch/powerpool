;; PowerPool - Community Electricity Fund Management
;; Shared Wallet Contract for Community Energy Funding

;; Constants
(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_UNAUTHORIZED (err u100))
(define-constant ERR_INSUFFICIENT_FUNDS (err u101))
(define-constant ERR_THRESHOLD_NOT_MET (err u102))
(define-constant ERR_ALREADY_MEMBER (err u103))
(define-constant ERR_NOT_MEMBER (err u104))
(define-constant ERR_INVALID_AMOUNT (err u105))
(define-constant ERR_POOL_INACTIVE (err u106))
(define-constant ERR_WITHDRAWAL_FAILED (err u107))

;; Data Variables
(define-data-var pool-threshold uint u1000000) ;; 1 STX in microSTX
(define-data-var pool-active bool true)
(define-data-var total-pool-balance uint u0)
(define-data-var member-count uint u0)
(define-data-var withdrawal-count uint u0)

;; Data Maps
(define-map pool-members principal {
    contribution: uint,
    tier: uint,
    joined-at: uint,
    is-active: bool
})

(define-map member-contributions principal uint)
(define-map tier-requirements uint uint) ;; tier -> minimum contribution
(define-map withdrawal-requests uint {
    requester: principal,
    amount: uint,
    reason: (string-ascii 256),
    votes-for: uint,
    votes-against: uint,
    executed: bool,
    created-at: uint
})

(define-map member-votes {member: principal, request-id: uint} bool)

;; Initialize tier requirements
(map-set tier-requirements u1 u100000)   ;; Tier 1: 0.1 STX minimum
(map-set tier-requirements u2 u500000)   ;; Tier 2: 0.5 STX minimum  
(map-set tier-requirements u3 u1000000)  ;; Tier 3: 1.0 STX minimum

;; Read-only functions
(define-read-only (get-pool-balance)
    (var-get total-pool-balance)
)

(define-read-only (get-pool-threshold)
    (var-get pool-threshold)
)

(define-read-only (get-member-info (member principal))
    (map-get? pool-members member)
)

(define-read-only (get-member-contribution (member principal))
    (default-to u0 (map-get? member-contributions member))
)

(define-read-only (is-member (member principal))
    (is-some (map-get? pool-members member))
)

(define-read-only (get-member-count)
    (var-get member-count)
)

(define-read-only (is-threshold-met)
    (>= (var-get total-pool-balance) (var-get pool-threshold))
)

(define-read-only (get-withdrawal-request (request-id uint))
    (map-get? withdrawal-requests request-id)
)

(define-read-only (calculate-member-tier (contribution uint))
    (if (>= contribution (unwrap-panic (map-get? tier-requirements u3)))
        u3
        (if (>= contribution (unwrap-panic (map-get? tier-requirements u2)))
            u2
            u1
        )
    )
)

;; Fixed update-member-tier to handle errors properly instead of using unwrap-panic
(define-private (update-member-tier (member principal) (new-contribution uint))
    (match (map-get? pool-members member)
        current-member 
        (let ((new-tier (calculate-member-tier new-contribution)))
            (map-set pool-members member (merge current-member {
                contribution: new-contribution,
                tier: new-tier
            }))
            (ok new-tier)
        )
        ERR_NOT_MEMBER
    )
)

;; Public functions
(define-public (join-pool)
    (let (
        (member tx-sender)
    )
        (asserts! (var-get pool-active) ERR_POOL_INACTIVE)
        (asserts! (not (is-member member)) ERR_ALREADY_MEMBER)
        
        ;; Updated to use stacks-block-height instead of block-height
        (map-set pool-members member {
            contribution: u0,
            tier: u1,
            joined-at: stacks-block-height,
            is-active: true
        })
        
        (map-set member-contributions member u0)
        (var-set member-count (+ (var-get member-count) u1))
        
        (ok true)
    )
)

(define-public (deposit-funds (amount uint))
    (let (
        (member tx-sender)
        (current-contribution (get-member-contribution member))
        (new-contribution (+ current-contribution amount))
    )
        (asserts! (var-get pool-active) ERR_POOL_INACTIVE)
        (asserts! (> amount u0) ERR_INVALID_AMOUNT)
        (asserts! (is-member member) ERR_NOT_MEMBER)
        
        ;; Transfer STX to contract
        (try! (stx-transfer? amount member (as-contract tx-sender)))
        
        ;; Fixed error handling - update-member-tier now properly handles errors
        (map-set member-contributions member new-contribution)
        (try! (update-member-tier member new-contribution))
        
        ;; Update total pool balance
        (var-set total-pool-balance (+ (var-get total-pool-balance) amount))
        
        (ok {
            new-contribution: new-contribution,
            new-tier: (calculate-member-tier new-contribution),
            pool-balance: (var-get total-pool-balance)
        })
    )
)

(define-public (request-withdrawal (amount uint) (reason (string-ascii 256)))
    (let (
        (member tx-sender)
        (request-id (var-get withdrawal-count))
    )
        (asserts! (var-get pool-active) ERR_POOL_INACTIVE)
        (asserts! (is-member member) ERR_NOT_MEMBER)
        (asserts! (> amount u0) ERR_INVALID_AMOUNT)
        (asserts! (<= amount (var-get total-pool-balance)) ERR_INSUFFICIENT_FUNDS)
        
        ;; Updated to use stacks-block-height instead of block-height
        (map-set withdrawal-requests request-id {
            requester: member,
            amount: amount,
            reason: reason,
            votes-for: u0,
            votes-against: u0,
            executed: false,
            created-at: stacks-block-height
        })
        
        (var-set withdrawal-count (+ request-id u1))
        
        (ok request-id)
    )
)

(define-public (vote-on-withdrawal (request-id uint) (vote-for bool))
    (let (
        (member tx-sender)
        (request (unwrap! (map-get? withdrawal-requests request-id) ERR_INVALID_AMOUNT))
        (vote-key {member: member, request-id: request-id})
    )
        (asserts! (is-member member) ERR_NOT_MEMBER)
        (asserts! (not (get executed request)) ERR_WITHDRAWAL_FAILED)
        (asserts! (is-none (map-get? member-votes vote-key)) ERR_ALREADY_MEMBER)
        
        ;; Record the vote
        (map-set member-votes vote-key true)
        
        ;; Update vote counts
        (if vote-for
            (map-set withdrawal-requests request-id (merge request {
                votes-for: (+ (get votes-for request) u1)
            }))
            (map-set withdrawal-requests request-id (merge request {
                votes-against: (+ (get votes-against request) u1)
            }))
        )
        
        (ok true)
    )
)

(define-public (execute-withdrawal (request-id uint))
    (let (
        (request (unwrap! (map-get? withdrawal-requests request-id) ERR_INVALID_AMOUNT))
        (total-members (var-get member-count))
        (required-votes (/ total-members u2)) ;; Simple majority
    )
        (asserts! (not (get executed request)) ERR_WITHDRAWAL_FAILED)
        (asserts! (> (get votes-for request) required-votes) ERR_THRESHOLD_NOT_MET)
        (asserts! (<= (get amount request) (var-get total-pool-balance)) ERR_INSUFFICIENT_FUNDS)
        
        ;; Transfer funds to requester
        (try! (as-contract (stx-transfer? (get amount request) tx-sender (get requester request))))
        
        ;; Update pool balance
        (var-set total-pool-balance (- (var-get total-pool-balance) (get amount request)))
        
        ;; Mark as executed
        (map-set withdrawal-requests request-id (merge request {executed: true}))
        
        (ok {
            amount: (get amount request),
            recipient: (get requester request),
            remaining-balance: (var-get total-pool-balance)
        })
    )
)

(define-public (emergency-withdraw (recipient principal) (amount uint))
    (begin
        (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
        (asserts! (<= amount (var-get total-pool-balance)) ERR_INSUFFICIENT_FUNDS)
        
        (try! (as-contract (stx-transfer? amount tx-sender recipient)))
        (var-set total-pool-balance (- (var-get total-pool-balance) amount))
        
        (ok amount)
    )
)

(define-public (set-pool-threshold (new-threshold uint))
    (begin
        (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
        (var-set pool-threshold new-threshold)
        (ok new-threshold)
    )
)

(define-public (toggle-pool-status)
    (begin
        (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
        (var-set pool-active (not (var-get pool-active)))
        (ok (var-get pool-active))
    )
)
