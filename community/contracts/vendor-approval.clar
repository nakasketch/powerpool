;; PowerPool Vendor Approval & Governance
;; Members vote on vendors and auto-disburse funds to selected vendor

;; Constants
(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_UNAUTHORIZED (err u200))
(define-constant ERR_VENDOR_NOT_FOUND (err u201))
(define-constant ERR_VOTING_CLOSED (err u202))
(define-constant ERR_ALREADY_VOTED (err u203))
(define-constant ERR_INSUFFICIENT_VOTES (err u204))
(define-constant ERR_INVALID_VENDOR (err u205))
(define-constant ERR_FUNDS_DISBURSED (err u206))
(define-constant VOTE_WEIGHT_EQUAL u1)
(define-constant VOTE_WEIGHT_CONTRIBUTION u2)

;; Data Variables
(define-data-var voting-count uint u0)
(define-data-var vote-weight-type uint VOTE_WEIGHT_EQUAL)
(define-data-var pool-balance uint u0)

;; Data Maps
;; Vendors
(define-map vendors
  uint
  {
    name: (string-ascii 64),
    address: principal,
    service-type: (string-ascii 64),
    amount-needed: uint,
    created-at: uint
  })

;; Voting rounds
(define-map voting-rounds
  uint
  {
    vendor-id: uint,
    pool-balance-snapshot: uint,
    total-votes: uint,
    votes-received: uint,
    voting-open: bool,
    funds-disbursed: bool,
    created-at: uint
  })

;; Member votes per round
(define-map member-votes {member: principal, voting-round: uint} bool)

;; Member weights (contributions)
(define-map member-weights principal uint)

;; Read-only functions
(define-read-only (get-vendor (vendor-id uint))
  (map-get? vendors vendor-id)
)

(define-read-only (get-voting-round (round-id uint))
  (map-get? voting-rounds round-id)
)

(define-read-only (has-voted (member principal) (round-id uint))
  (is-some (map-get? member-votes {member: member, voting-round: round-id}))
)

(define-read-only (get-member-weight (member principal))
  (default-to u1 (map-get? member-weights member))
)

(define-read-only (get-vote-weight-type)
  (var-get vote-weight-type)
)

;; Public functions
(define-public (register-vendor (name (string-ascii 64)) (service-type (string-ascii 64)) (amount-needed uint))
  (let ((vendor-id (var-get voting-count)))
    (asserts! (> amount-needed u0) ERR_INVALID_VENDOR)
    
    (map-set vendors vendor-id {
      name: name,
      address: tx-sender,
      service-type: service-type,
      amount-needed: amount-needed,
      created-at: stacks-block-height
    })
    
    (ok vendor-id)
  )
)

(define-public (open-voting (vendor-id uint) (total-votes uint))
  (let ((vendor (unwrap! (map-get? vendors vendor-id) ERR_VENDOR_NOT_FOUND))
        (round-id (var-get voting-count)))
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
    
    (map-set voting-rounds round-id {
      vendor-id: vendor-id,
      pool-balance-snapshot: (var-get pool-balance),
      total-votes: total-votes,
      votes-received: u0,
      voting-open: true,
      funds-disbursed: false,
      created-at: stacks-block-height
    })
    
    (var-set voting-count (+ round-id u1))
    (ok round-id)
  )
)

(define-public (vote-for-vendor (round-id uint) (member-contribution uint))
  (let ((member tx-sender)
        (round (unwrap! (map-get? voting-rounds round-id) ERR_VENDOR_NOT_FOUND))
        (vote-key {member: member, voting-round: round-id})
        (vote-weight (if (is-eq (var-get vote-weight-type) VOTE_WEIGHT_EQUAL)
                      u1
                      member-contribution)))
    
    (asserts! (get voting-open round) ERR_VOTING_CLOSED)
    (asserts! (is-none (map-get? member-votes vote-key)) ERR_ALREADY_VOTED)
    
    ;; Record vote
    (map-set member-votes vote-key true)
    
    ;; Update votes received
    (map-set voting-rounds round-id (merge round {
      votes-received: (+ (get votes-received round) vote-weight)
    }))
    
    (ok true)
  )
)

(define-public (close-voting (round-id uint))
  (let ((round (unwrap! (map-get? voting-rounds round-id) ERR_VENDOR_NOT_FOUND)))
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
    (asserts! (get voting-open round) ERR_VOTING_CLOSED)
    
    (map-set voting-rounds round-id (merge round {
      voting-open: false
    }))
    
    (ok true)
  )
)

(define-public (disburse-to-vendor (round-id uint))
  (let ((round (unwrap! (map-get? voting-rounds round-id) ERR_VENDOR_NOT_FOUND))
        (vendor (unwrap! (map-get? vendors (get vendor-id round)) ERR_VENDOR_NOT_FOUND))
        (majority-threshold (/ (get total-votes round) u2)))
    
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
    (asserts! (not (get voting-open round)) ERR_VOTING_CLOSED)
    (asserts! (not (get funds-disbursed round)) ERR_FUNDS_DISBURSED)
    (asserts! (> (get votes-received round) majority-threshold) ERR_INSUFFICIENT_VOTES)
    (asserts! (<= (get amount-needed vendor) (get pool-balance-snapshot round)) ERR_INSUFFICIENT_VOTES)
    
    ;; Transfer funds to vendor
    (try! (stx-transfer? (get amount-needed vendor) (as-contract tx-sender) (get address vendor)))
    
    ;; Update pool balance
    (var-set pool-balance (- (var-get pool-balance) (get amount-needed vendor)))
    
    ;; Mark as disbursed
    (map-set voting-rounds round-id (merge round {
      funds-disbursed: true
    }))
    
    (ok {
      vendor-name: (get name vendor),
      amount-sent: (get amount-needed vendor),
      remaining-balance: (var-get pool-balance)
    })
  )
)

(define-public (set-vote-weight-type (weight-type uint))
  (begin
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
    (asserts! (or (is-eq weight-type VOTE_WEIGHT_EQUAL) (is-eq weight-type VOTE_WEIGHT_CONTRIBUTION)) ERR_INVALID_VENDOR)
    
    (var-set vote-weight-type weight-type)
    (ok weight-type)
  )
)

(define-public (set-member-weight (member principal) (weight uint))
  (begin
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
    
    (map-set member-weights member weight)
    (ok weight)
  )
)

(define-public (update-pool-balance (new-balance uint))
  (begin
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
    
    (var-set pool-balance new-balance)
    (ok new-balance)
  )
)