(define-non-fungible-token streaming-access uint)

(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-token-owner (err u101))
(define-constant err-token-not-found (err u102))
(define-constant err-stream-not-active (err u103))
(define-constant err-invalid-time-window (err u104))
(define-constant err-stream-already-exists (err u105))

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
