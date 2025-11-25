;; title: domainIP - Decentralized Domain Name Trademark Registration
;; version: 1.0.0
;; summary: Registers domain name trademarks as on-chain IP with conflict resolution
;; description: This contract allows users to register domain names as intellectual property,
;;              preventing synthetic squatting and enabling decentralized dispute resolution.

;; Error constants
(define-constant ERR-NOT-AUTHORIZED (err u100))
(define-constant ERR-DOMAIN-ALREADY-REGISTERED (err u101))
(define-constant ERR-DOMAIN-NOT-FOUND (err u102))
(define-constant ERR-INVALID-DOMAIN-NAME (err u103))
(define-constant ERR-DISPUTE-ALREADY-EXISTS (err u104))
(define-constant ERR-DISPUTE-NOT-FOUND (err u105))
(define-constant ERR-INVALID-VOTE (err u106))
(define-constant ERR-DISPUTE-ALREADY-RESOLVED (err u107))
(define-constant ERR-INSUFFICIENT-STAKE (err u108))
(define-constant ERR-TRANSFER-FAILED (err u109))
(define-constant ERR-DISPUTE-PERIOD-ACTIVE (err u110))
(define-constant ERR-ALREADY-VOTED (err u111))

;; Contract constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant MIN-DOMAIN-LENGTH u3)
(define-constant MAX-DOMAIN-LENGTH u64)
(define-constant REGISTRATION-FEE u1000000) ;; 1 STX in microSTX
(define-constant DISPUTE-STAKE u5000000) ;; 5 STX in microSTX
(define-constant DISPUTE-DURATION u144) ;; ~24 hours in blocks (10 min per block)
(define-constant VOTING-QUORUM u3) ;; Minimum votes needed for resolution

;; Data variables
(define-data-var domain-count uint u0)
(define-data-var dispute-count uint u0)

;; Domain registration data structure
(define-map domains
    { domain-name: (string-ascii 64) }
    {
        owner: principal,
        registered-at: uint,
        metadata-url: (optional (string-ascii 256)),
        trademark-info: (string-ascii 256),
        is-active: bool,
        dispute-count: uint
    }
)

;; Domain ownership history for transparency
(define-map domain-history
    { domain-name: (string-ascii 64), version: uint }
    {
        previous-owner: principal,
        new-owner: principal,
        transferred-at: uint,
        reason: (string-ascii 128)
    }
)

;; Dispute resolution data structure
(define-map disputes
    { dispute-id: uint }
    {
        domain-name: (string-ascii 64),
        challenger: principal,
        current-owner: principal,
        reason: (string-ascii 512),
        created-at: uint,
        resolved: bool,
        resolution: (optional (string-ascii 256)),
        votes-for-challenger: uint,
        votes-for-owner: uint,
        stake-amount: uint
    }
)

;; Track who voted on which dispute
(define-map dispute-votes
    { dispute-id: uint, voter: principal }
    { vote-for-challenger: bool, voted-at: uint }
)

;; Voter reputation system
(define-map voter-reputation
    { voter: principal }
    { total-votes: uint, successful-votes: uint, reputation-score: uint }
)

;; Read-only functions

;; Check if a domain is registered
(define-read-only (is-domain-registered (domain-name (string-ascii 64)))
    (is-some (map-get? domains { domain-name: domain-name }))
)

;; Get domain information
(define-read-only (get-domain-info (domain-name (string-ascii 64)))
    (map-get? domains { domain-name: domain-name })
)

;; Get domain owner
(define-read-only (get-domain-owner (domain-name (string-ascii 64)))
    (match (map-get? domains { domain-name: domain-name })
        domain-data (some (get owner domain-data))
        none
    )
)

;; Get dispute information
(define-read-only (get-dispute-info (dispute-id uint))
    (map-get? disputes { dispute-id: dispute-id })
)

;; Get voter information for a dispute
(define-read-only (get-vote-info (dispute-id uint) (voter principal))
    (map-get? dispute-votes { dispute-id: dispute-id, voter: voter })
)

;; Get voter reputation
(define-read-only (get-voter-reputation (voter principal))
    (default-to
        { total-votes: u0, successful-votes: u0, reputation-score: u0 }
        (map-get? voter-reputation { voter: voter })
    )
)

;; Get total registered domains
(define-read-only (get-domain-count)
    (var-get domain-count)
)

;; Get total disputes
(define-read-only (get-dispute-count)
    (var-get dispute-count)
)

;; Get domain history entry
(define-read-only (get-domain-history (domain-name (string-ascii 64)) (version uint))
    (map-get? domain-history { domain-name: domain-name, version: version })
)

;; Private functions

;; Validate domain name format
(define-private (is-valid-domain-name (domain-name (string-ascii 64)))
    (let
        (
            (domain-length (len domain-name))
        )
        (and
            (>= domain-length MIN-DOMAIN-LENGTH)
            (<= domain-length MAX-DOMAIN-LENGTH)
        )
    )
)

;; Update voter reputation after dispute resolution
(define-private (update-voter-reputation (voter principal) (voted-correctly bool))
    (let
        (
            (current-rep (get-voter-reputation voter))
            (new-total (+ (get total-votes current-rep) u1))
            (new-successful (if voted-correctly
                (+ (get successful-votes current-rep) u1)
                (get successful-votes current-rep)))
            (new-score (/ (* new-successful u100) new-total))
        )
        (map-set voter-reputation
            { voter: voter }
            {
                total-votes: new-total,
                successful-votes: new-successful,
                reputation-score: new-score
            }
        )
    )
)

;; Public functions

;; Register a new domain name trademark
(define-public (register-domain
    (domain-name (string-ascii 64))
    (trademark-info (string-ascii 256))
    (metadata-url (optional (string-ascii 256))))
    (let
        (
            (caller tx-sender)
        )
        ;; Validate domain name
        (asserts! (is-valid-domain-name domain-name) ERR-INVALID-DOMAIN-NAME)

        ;; Check if domain is already registered
        (asserts! (not (is-domain-registered domain-name)) ERR-DOMAIN-ALREADY-REGISTERED)

        ;; Transfer registration fee
        (try! (stx-transfer? REGISTRATION-FEE caller CONTRACT-OWNER))

        ;; Register the domain
        (map-set domains
            { domain-name: domain-name }
            {
                owner: caller,
                registered-at: stacks-block-height,
                metadata-url: metadata-url,
                trademark-info: trademark-info,
                is-active: true,
                dispute-count: u0
            }
        )

        ;; Increment domain count
        (var-set domain-count (+ (var-get domain-count) u1))

        (ok true)
    )
)

;; Transfer domain ownership
(define-public (transfer-domain
    (domain-name (string-ascii 64))
    (new-owner principal)
    (reason (string-ascii 128)))
    (let
        (
            (domain-info (unwrap! (get-domain-info domain-name) ERR-DOMAIN-NOT-FOUND))
            (caller tx-sender)
        )
        ;; Only current owner can transfer
        (asserts! (is-eq caller (get owner domain-info)) ERR-NOT-AUTHORIZED)

        ;; Check no active disputes
        (asserts! (get is-active domain-info) ERR-DISPUTE-PERIOD-ACTIVE)

        ;; Record history
        (map-set domain-history
            { domain-name: domain-name, version: (get dispute-count domain-info) }
            {
                previous-owner: caller,
                new-owner: new-owner,
                transferred-at: stacks-block-height,
                reason: reason
            }
        )

        ;; Update domain ownership
        (map-set domains
            { domain-name: domain-name }
            (merge domain-info { owner: new-owner })
        )

        (ok true)
    )
)

;; Update domain metadata
(define-public (update-domain-metadata
    (domain-name (string-ascii 64))
    (new-metadata-url (optional (string-ascii 256))))
    (let
        (
            (domain-info (unwrap! (get-domain-info domain-name) ERR-DOMAIN-NOT-FOUND))
            (caller tx-sender)
        )
        ;; Only owner can update
        (asserts! (is-eq caller (get owner domain-info)) ERR-NOT-AUTHORIZED)

        ;; Update metadata
        (map-set domains
            { domain-name: domain-name }
            (merge domain-info { metadata-url: new-metadata-url })
        )

        (ok true)
    )
)

;; File a dispute against a domain registration
(define-public (file-dispute
    (domain-name (string-ascii 64))
    (reason (string-ascii 512)))
    (let
        (
            (domain-info (unwrap! (get-domain-info domain-name) ERR-DOMAIN-NOT-FOUND))
            (caller tx-sender)
            (new-dispute-id (var-get dispute-count))
        )
        ;; Challenger cannot be the current owner
        (asserts! (not (is-eq caller (get owner domain-info))) ERR-NOT-AUTHORIZED)

        ;; Domain must be active
        (asserts! (get is-active domain-info) ERR-DISPUTE-ALREADY-RESOLVED)

        ;; Transfer dispute stake
        (try! (stx-transfer? DISPUTE-STAKE caller (as-contract tx-sender)))

        ;; Create dispute
        (map-set disputes
            { dispute-id: new-dispute-id }
            {
                domain-name: domain-name,
                challenger: caller,
                current-owner: (get owner domain-info),
                reason: reason,
                created-at: stacks-block-height,
                resolved: false,
                resolution: none,
                votes-for-challenger: u0,
                votes-for-owner: u0,
                stake-amount: DISPUTE-STAKE
            }
        )

        ;; Update domain dispute count and set inactive during dispute
        (map-set domains
            { domain-name: domain-name }
            (merge domain-info
                {
                    dispute-count: (+ (get dispute-count domain-info) u1),
                    is-active: false
                }
            )
        )

        ;; Increment dispute count
        (var-set dispute-count (+ new-dispute-id u1))

        (ok new-dispute-id)
    )
)

;; Vote on a dispute (decentralized resolution)
(define-public (vote-on-dispute
    (dispute-id uint)
    (vote-for-challenger bool))
    (let
        (
            (dispute-info (unwrap! (get-dispute-info dispute-id) ERR-DISPUTE-NOT-FOUND))
            (caller tx-sender)
        )
        ;; Dispute must not be resolved
        (asserts! (not (get resolved dispute-info)) ERR-DISPUTE-ALREADY-RESOLVED)

        ;; Check voter hasn't already voted
        (asserts! (is-none (get-vote-info dispute-id caller)) ERR-ALREADY-VOTED)

        ;; Dispute must be within voting period
        (asserts! (<= (- stacks-block-height (get created-at dispute-info)) DISPUTE-DURATION)
            ERR-DISPUTE-ALREADY-RESOLVED)

        ;; Record vote
        (map-set dispute-votes
            { dispute-id: dispute-id, voter: caller }
            { vote-for-challenger: vote-for-challenger, voted-at: stacks-block-height }
        )

        ;; Update vote counts
        (map-set disputes
            { dispute-id: dispute-id }
            (merge dispute-info
                {
                    votes-for-challenger: (if vote-for-challenger
                        (+ (get votes-for-challenger dispute-info) u1)
                        (get votes-for-challenger dispute-info)),
                    votes-for-owner: (if vote-for-challenger
                        (get votes-for-owner dispute-info)
                        (+ (get votes-for-owner dispute-info) u1))
                }
            )
        )

        (ok true)
    )
)

;; Resolve a dispute after voting period
(define-public (resolve-dispute (dispute-id uint))
    (let
        (
            (dispute-info (unwrap! (get-dispute-info dispute-id) ERR-DISPUTE-NOT-FOUND))
            (domain-info (unwrap! (get-domain-info (get domain-name dispute-info)) ERR-DOMAIN-NOT-FOUND))
            (total-votes (+ (get votes-for-challenger dispute-info) (get votes-for-owner dispute-info)))
            (challenger-wins (> (get votes-for-challenger dispute-info) (get votes-for-owner dispute-info)))
        )
        ;; Dispute must not be already resolved
        (asserts! (not (get resolved dispute-info)) ERR-DISPUTE-ALREADY-RESOLVED)

        ;; Check minimum quorum reached or voting period expired
        (asserts! (or
            (>= total-votes VOTING-QUORUM)
            (> (- stacks-block-height (get created-at dispute-info)) DISPUTE-DURATION))
            ERR-INVALID-VOTE)

        ;; Transfer stake based on outcome
        (if challenger-wins
            (begin
                ;; Transfer domain to challenger
                (map-set domains
                    { domain-name: (get domain-name dispute-info) }
                    (merge domain-info
                        {
                            owner: (get challenger dispute-info),
                            is-active: true
                        }
                    )
                )

                ;; Return stake to challenger
                (try! (as-contract (stx-transfer?
                    (get stake-amount dispute-info)
                    tx-sender
                    (get challenger dispute-info))))

                ;; Record history
                (map-set domain-history
                    { domain-name: (get domain-name dispute-info), version: (get dispute-count domain-info) }
                    {
                        previous-owner: (get current-owner dispute-info),
                        new-owner: (get challenger dispute-info),
                        transferred-at: stacks-block-height,
                        reason: "Dispute resolved in favor of challenger"
                    }
                )
            )
            (begin
                ;; Reactivate domain for current owner
                (map-set domains
                    { domain-name: (get domain-name dispute-info) }
                    (merge domain-info { is-active: true })
                )

                ;; Return stake to current owner
                (try! (as-contract (stx-transfer?
                    (get stake-amount dispute-info)
                    tx-sender
                    (get current-owner dispute-info))))
            )
        )

        ;; Mark dispute as resolved
        (map-set disputes
            { dispute-id: dispute-id }
            (merge dispute-info
                {
                    resolved: true,
                    resolution: (some (if challenger-wins
                        "Domain transferred to challenger"
                        "Domain ownership maintained"))
                }
            )
        )

        (ok challenger-wins)
    )
)

;; Renounce domain ownership (release to public domain)
(define-public (renounce-domain (domain-name (string-ascii 64)))
    (let
        (
            (domain-info (unwrap! (get-domain-info domain-name) ERR-DOMAIN-NOT-FOUND))
            (caller tx-sender)
        )
        ;; Only owner can renounce
        (asserts! (is-eq caller (get owner domain-info)) ERR-NOT-AUTHORIZED)

        ;; Remove domain registration
        (map-delete domains { domain-name: domain-name })

        ;; Record in history
        (map-set domain-history
            { domain-name: domain-name, version: (get dispute-count domain-info) }
            {
                previous-owner: caller,
                new-owner: CONTRACT-OWNER,
                transferred-at: stacks-block-height,
                reason: "Domain renounced by owner"
            }
        )

        (ok true)
    )
)
