(define-non-fungible-token streaming-access uint)

(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-token-owner (err u101))
(define-constant err-token-not-found (err u102))
(define-constant err-stream-not-active (err u103))
(define-constant err-invalid-time-window (err u104))
(define-constant err-stream-already-exists (err u105))

(define-constant attendance-reward-rate u10)
(define-constant bonus-threshold-blocks u100)
(define-constant bonus-multiplier u2)
(define-constant err-insufficient-points (err u200))
(define-constant err-invalid-attendance (err u201))

(define-data-var last-token-id uint u0)

(define-map stream-schedules
    uint 
    {
        stream-id: (string-ascii 64),
        start-block: uint,
        end-block: uint,
        creator: principal
    }
)

(define-map token-metadata
    uint
    {
        name: (string-ascii 64),
        description: (string-ascii 256),
        image: (string-ascii 256)
    }
)

(define-read-only (get-last-token-id)
    (var-get last-token-id)
)

(define-read-only (get-token-uri (token-id uint))
    (ok none)
)

(define-read-only (get-owner (token-id uint))
    (ok (nft-get-owner? streaming-access token-id))
)

(define-read-only (get-stream-schedule (token-id uint))
    (map-get? stream-schedules token-id)
)

(define-read-only (get-token-metadata (token-id uint))
    (map-get? token-metadata token-id)
)

(define-read-only (is-stream-active (token-id uint))
    (match (map-get? stream-schedules token-id)
        schedule
        (let ((current-block stacks-block-height))
            (and 
                (>= current-block (get start-block schedule))
                (<= current-block (get end-block schedule))
            )
        )
        false
    )
)

(define-read-only (can-access-stream (token-id uint) (user principal))
    (and
        (is-eq (some user) (nft-get-owner? streaming-access token-id))
        (is-stream-active token-id)
    )
)

(define-read-only (get-current-block-height)
    stacks-block-height
)

(define-read-only (blocks-until-stream-start (token-id uint))
    (match (map-get? stream-schedules token-id)
        schedule
        (let ((current-block stacks-block-height))
            (if (< current-block (get start-block schedule))
                (some (- (get start-block schedule) current-block))
                none
            )
        )
        none
    )
)

(define-read-only (blocks-until-stream-end (token-id uint))
    (match (map-get? stream-schedules token-id)
        schedule
        (let ((current-block stacks-block-height))
            (if (<= current-block (get end-block schedule))
                (some (- (get end-block schedule) current-block))
                none
            )
        )
        none
    )
)

(define-public (create-stream-access 
    (stream-id (string-ascii 64))
    (start-block uint)
    (end-block uint)
    (recipient principal)
    (name (string-ascii 64))
    (description (string-ascii 256))
    (image (string-ascii 256))
)
    (begin
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        (asserts! (< start-block end-block) err-invalid-time-window)
        (asserts! (> end-block stacks-block-height) err-invalid-time-window)
        
        (let ((token-id (+ (var-get last-token-id) u1)))
            (try! (nft-mint? streaming-access token-id recipient))
            
            (map-set stream-schedules token-id {
                stream-id: stream-id,
                start-block: start-block,
                end-block: end-block,
                creator: tx-sender
            })
            
            (map-set token-metadata token-id {
                name: name,
                description: description,
                image: image
            })
            
            (var-set last-token-id token-id)
            (ok token-id)
        )
    )
)

(define-public (transfer (token-id uint) (sender principal) (recipient principal))
    (begin
        (asserts! (is-eq tx-sender sender) err-not-token-owner)
        (try! (nft-transfer? streaming-access token-id sender recipient))
        (ok true)
    )
)

(define-public (validate-stream-access (token-id uint))
    (begin
        (asserts! (is-some (nft-get-owner? streaming-access token-id)) err-token-not-found)
        (asserts! (is-stream-active token-id) err-stream-not-active)
        (ok true)
    )
)

(define-public (extend-stream-duration (token-id uint) (new-end-block uint))
    (match (map-get? stream-schedules token-id)
        schedule
        (begin
            (asserts! (is-eq tx-sender (get creator schedule)) err-owner-only)
            (asserts! (> new-end-block (get end-block schedule)) err-invalid-time-window)
            
            (map-set stream-schedules token-id (merge schedule { end-block: new-end-block }))
            (ok true)
        )
        err-token-not-found
    )
)

(define-public (batch-create-access 
    (stream-id (string-ascii 64))
    (start-block uint)
    (end-block uint)
    (recipients (list 10 principal))
    (name (string-ascii 64))
    (description (string-ascii 256))
    (image (string-ascii 256))
)
    (begin
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        (asserts! (< start-block end-block) err-invalid-time-window)
        (asserts! (> end-block stacks-block-height) err-invalid-time-window)
        
        (fold create-single-access recipients (ok (list)))
    )
)

(define-private (create-single-access (recipient principal) (previous-result (response (list 10 uint) uint)))
    (match previous-result
        success-list
        (match (create-stream-access-internal recipient)
            token-id
            (ok (unwrap-panic (as-max-len? (append success-list token-id) u10)))
            error
            (err error)
        )
        error
        (err error)
    )
)

(define-private (create-stream-access-internal (recipient principal))
    (let ((token-id (+ (var-get last-token-id) u1)))
        (match (nft-mint? streaming-access token-id recipient)
            success
            (begin
                (var-set last-token-id token-id)
                (ok token-id)
            )
            error
            (err u500)
        )
    )
)


(define-map user-attendance
    { user: principal, token-id: uint }
    {
        total-blocks-attended: uint,
        last-attendance-block: uint,
        attendance-sessions: uint,
        total-points-earned: uint
    }
)

(define-map user-point-balance
    principal
    { available-points: uint, total-earned: uint, total-spent: uint }
)

(define-map stream-attendance-stats
    uint
    {
        total-attendees: uint,
        total-attendance-blocks: uint,
        peak-concurrent-users: uint,
        average-session-length: uint
    }
)

(define-public (record-attendance (token-id uint))
    (let (
        (user tx-sender)
        (current-block stacks-block-height)
        (attendance-key { user: user, token-id: token-id })
        (existing-attendance (default-to 
            { total-blocks-attended: u0, last-attendance-block: u0, attendance-sessions: u0, total-points-earned: u0 }
            (map-get? user-attendance attendance-key)
        ))
        (current-balance (default-to 
            { available-points: u0, total-earned: u0, total-spent: u0 }
            (map-get? user-point-balance user)
        ))
    )
        (asserts! (can-access-stream token-id user) err-stream-not-active)
        
        (let (
            (blocks-attended (+ (get total-blocks-attended existing-attendance) u1))
            (points-to-award (if (>= blocks-attended bonus-threshold-blocks)
                (* attendance-reward-rate bonus-multiplier)
                attendance-reward-rate
            ))
            (new-sessions (if (> (- current-block (get last-attendance-block existing-attendance)) u10)
                (+ (get attendance-sessions existing-attendance) u1)
                (get attendance-sessions existing-attendance)
            ))
        )
            (map-set user-attendance attendance-key {
                total-blocks-attended: blocks-attended,
                last-attendance-block: current-block,
                attendance-sessions: new-sessions,
                total-points-earned: (+ (get total-points-earned existing-attendance) points-to-award)
            })
            
            (map-set user-point-balance user {
                available-points: (+ (get available-points current-balance) points-to-award),
                total-earned: (+ (get total-earned current-balance) points-to-award),
                total-spent: (get total-spent current-balance)
            })
            
            (ok points-to-award)
        )
    )
)

(define-public (redeem-points (points-to-spend uint) (reward-description (string-ascii 128)))
    (let (
        (user tx-sender)
        (current-balance (unwrap! (map-get? user-point-balance user) err-insufficient-points))
    )
        (asserts! (>= (get available-points current-balance) points-to-spend) err-insufficient-points)
        
        (map-set user-point-balance user {
            available-points: (- (get available-points current-balance) points-to-spend),
            total-earned: (get total-earned current-balance),
            total-spent: (+ (get total-spent current-balance) points-to-spend)
        })
        
        (ok true)
    )
)

(define-read-only (get-user-points (user principal))
    (map-get? user-point-balance user)
)

(define-read-only (get-attendance-record (user principal) (token-id uint))
    (map-get? user-attendance { user: user, token-id: token-id })
)

(define-read-only (calculate-engagement-score (user principal) (token-id uint))
    (match (map-get? user-attendance { user: user, token-id: token-id })
        attendance
        (let (
            (blocks-attended (get total-blocks-attended attendance))
            (sessions (get attendance-sessions attendance))
        )
            (some (/ (* blocks-attended u100) (if (> sessions u0) sessions u1)))
        )
        none
    )
)

(define-map gift-history
    { token-id: uint, gifter: principal }
    { recipient: principal, gift-block: uint, message: (string-ascii 128) }
)

(define-map user-gift-stats
    principal
    { total-gifts-sent: uint, total-gifts-received: uint, referral-rewards: uint }
)

(define-map marketplace-listings
    uint
    { seller: principal, price: uint, listed-at-block: uint, active: bool }
)

(define-constant err-listing-not-found (err u300))
(define-constant err-insufficient-payment (err u301))
(define-constant err-not-seller (err u302))
(define-constant err-listing-inactive (err u303))
(define-constant referral-reward-points u50)

(define-public (gift-stream-access (token-id uint) (recipient principal) (message (string-ascii 128)))
    (let (
        (sender tx-sender)
        (gifter-stats (default-to { total-gifts-sent: u0, total-gifts-received: u0, referral-rewards: u0 }
            (map-get? user-gift-stats sender)))
        (recipient-stats (default-to { total-gifts-sent: u0, total-gifts-received: u0, referral-rewards: u0 }
            (map-get? user-gift-stats recipient)))
        (current-balance (default-to { available-points: u0, total-earned: u0, total-spent: u0 }
            (map-get? user-point-balance sender)))
    )
        (try! (transfer token-id sender recipient))
        
        (map-set gift-history { token-id: token-id, gifter: sender }
            { recipient: recipient, gift-block: stacks-block-height, message: message })
        
        (map-set user-gift-stats sender (merge gifter-stats 
            { total-gifts-sent: (+ (get total-gifts-sent gifter-stats) u1) }))
        
        (map-set user-gift-stats recipient (merge recipient-stats 
            { total-gifts-received: (+ (get total-gifts-received recipient-stats) u1) }))
        
        (map-set user-point-balance sender {
            available-points: (+ (get available-points current-balance) referral-reward-points),
            total-earned: (+ (get total-earned current-balance) referral-reward-points),
            total-spent: (get total-spent current-balance)
        })
        
        (ok true)
    )
)

(define-public (list-for-sale (token-id uint) (price uint))
    (begin
        (asserts! (is-eq (some tx-sender) (nft-get-owner? streaming-access token-id)) err-not-token-owner)
        (map-set marketplace-listings token-id {
            seller: tx-sender,
            price: price,
            listed-at-block: stacks-block-height,
            active: true
        })
        (ok true)
    )
)

(define-public (purchase-listing (token-id uint))
    (let (
        (listing (unwrap! (map-get? marketplace-listings token-id) err-listing-not-found))
        (seller (get seller listing))
    )
        (asserts! (get active listing) err-listing-inactive)
        (try! (transfer token-id seller tx-sender))
        (map-set marketplace-listings token-id (merge listing { active: false }))
        (ok true)
    )
)

(define-public (cancel-listing (token-id uint))
    (let ((listing (unwrap! (map-get? marketplace-listings token-id) err-listing-not-found)))
        (asserts! (is-eq tx-sender (get seller listing)) err-not-seller)
        (map-set marketplace-listings token-id (merge listing { active: false }))
        (ok true)
    )
)

(define-read-only (get-gift-history (token-id uint) (gifter principal))
    (map-get? gift-history { token-id: token-id, gifter: gifter })
)

(define-read-only (get-user-gift-stats (user principal))
    (map-get? user-gift-stats user)
)

(define-read-only (get-marketplace-listing (token-id uint))
    (map-get? marketplace-listings token-id)
)

(define-map user-subscriptions
    { subscriber: principal, creator: principal }
    {
        subscription-tier: uint,
        auto-renew: bool,
        consecutive-renewals: uint,
        last-renewal-block: uint,
        total-streams-attended: uint,
        subscription-start-block: uint
    }
)

(define-map subscription-tiers
    { creator: principal, tier-level: uint }
    { price-points: uint, duration-blocks: uint, tier-name: (string-ascii 32) }
)

(define-constant err-subscription-not-found (err u400))
(define-constant err-invalid-tier (err u401))
(define-constant err-renewal-too-early (err u402))
(define-constant streak-bonus-threshold u5)
(define-constant streak-bonus-points u100)

(define-public (create-subscription-tier 
    (tier-level uint)
    (price-points uint)
    (duration-blocks uint)
    (tier-name (string-ascii 32))
)
    (begin
        (map-set subscription-tiers { creator: tx-sender, tier-level: tier-level }
            { price-points: price-points, duration-blocks: duration-blocks, tier-name: tier-name })
        (ok true)
    )
)

(define-public (subscribe-to-creator (creator principal) (tier-level uint) (auto-renew bool))
    (let (
        (subscriber tx-sender)
        (tier (unwrap! (map-get? subscription-tiers { creator: creator, tier-level: tier-level }) err-invalid-tier))
        (current-balance (default-to { available-points: u0, total-earned: u0, total-spent: u0 }
            (map-get? user-point-balance subscriber)))
    )
        (asserts! (>= (get available-points current-balance) (get price-points tier)) err-insufficient-points)
        
        (map-set user-point-balance subscriber {
            available-points: (- (get available-points current-balance) (get price-points tier)),
            total-earned: (get total-earned current-balance),
            total-spent: (+ (get total-spent current-balance) (get price-points tier))
        })
        
        (map-set user-subscriptions { subscriber: subscriber, creator: creator }
            {
                subscription-tier: tier-level,
                auto-renew: auto-renew,
                consecutive-renewals: u1,
                last-renewal-block: stacks-block-height,
                total-streams-attended: u0,
                subscription-start-block: stacks-block-height
            }
        )
        (ok true)
    )
)

(define-public (renew-subscription (creator principal))
    (let (
        (subscriber tx-sender)
        (sub (unwrap! (map-get? user-subscriptions { subscriber: subscriber, creator: creator }) err-subscription-not-found))
        (tier (unwrap! (map-get? subscription-tiers { creator: creator, tier-level: (get subscription-tier sub) }) err-invalid-tier))
        (current-balance (default-to { available-points: u0, total-earned: u0, total-spent: u0 }
            (map-get? user-point-balance subscriber)))
        (new-streak (+ (get consecutive-renewals sub) u1))
        (bonus-points (if (>= new-streak streak-bonus-threshold) streak-bonus-points u0))
    )
        (asserts! (>= (get available-points current-balance) (get price-points tier)) err-insufficient-points)
        
        (map-set user-point-balance subscriber {
            available-points: (+ (- (get available-points current-balance) (get price-points tier)) bonus-points),
            total-earned: (+ (get total-earned current-balance) bonus-points),
            total-spent: (+ (get total-spent current-balance) (get price-points tier))
        })
        
        (map-set user-subscriptions { subscriber: subscriber, creator: creator }
            (merge sub { consecutive-renewals: new-streak, last-renewal-block: stacks-block-height })
        )
        (ok new-streak)
    )
)

(define-read-only (get-subscription-status (subscriber principal) (creator principal))
    (map-get? user-subscriptions { subscriber: subscriber, creator: creator })
)

(define-read-only (get-subscription-tier-info (creator principal) (tier-level uint))
    (map-get? subscription-tiers { creator: creator, tier-level: tier-level })
)