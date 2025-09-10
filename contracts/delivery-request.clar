;; delivery-request
;; A comprehensive smart contract for managing delivery requests, drone assignments, and payment processing
;; in a decentralized drone delivery network. Handles order creation, matching, execution, and dispute resolution.

;; Error constants
(define-constant ERR-NOT-AUTHORIZED (err u2001))
(define-constant ERR-DELIVERY-NOT-FOUND (err u2002))
(define-constant ERR-INVALID-STATUS (err u2003))
(define-constant ERR-INVALID-WEIGHT (err u2004))
(define-constant ERR-INVALID-PAYMENT (err u2005))
(define-constant ERR-ALREADY-ASSIGNED (err u2006))
(define-constant ERR-DELIVERY-COMPLETED (err u2007))
(define-constant ERR-INSUFFICIENT-FUNDS (err u2008))
(define-constant ERR-INVALID-LOCATION (err u2009))
(define-constant ERR-DELIVERY-EXPIRED (err u2010))
(define-constant ERR-UNAUTHORIZED-DRONE (err u2011))
(define-constant ERR-INVALID-COORDINATES (err u2012))
(define-constant ERR-PAYMENT-LOCKED (err u2013))
(define-constant ERR-DISPUTE-ACTIVE (err u2014))
(define-constant ERR-INVALID-RATING (err u2015))

;; Delivery status constants
(define-constant STATUS-PENDING "pending")
(define-constant STATUS-ASSIGNED "assigned")
(define-constant STATUS-IN-TRANSIT "in-transit")
(define-constant STATUS-DELIVERED "delivered")
(define-constant STATUS-CANCELLED "cancelled")
(define-constant STATUS-DISPUTED "disputed")
(define-constant STATUS-EXPIRED "expired")

;; Configuration constants
(define-constant MIN-WEIGHT u1)          ;; Minimum package weight in grams
(define-constant MAX-WEIGHT u5000)       ;; Maximum package weight in grams
(define-constant MIN-PAYMENT u1000)      ;; Minimum payment in micro-STX
(define-constant MAX-PAYMENT u100000000) ;; Maximum payment in micro-STX
(define-constant DELIVERY-TIMEOUT u144)  ;; Delivery timeout in blocks (~24 hours)
(define-constant ESCROW-RELEASE-DELAY u72) ;; Escrow release delay in blocks (~12 hours)
(define-constant PLATFORM-FEE-RATE u5)   ;; Platform fee as percentage (5%)
(define-constant DISPUTE-RESOLUTION-TIME u288) ;; Dispute resolution time (~48 hours)

;; Data variables
(define-data-var delivery-counter uint u0)
(define-data-var contract-owner principal tx-sender)
(define-data-var platform-fee-collected uint u0)
(define-data-var total-volume uint u0)

;; Delivery request data structure
(define-map deliveries
    uint
    {
        customer: principal,
        drone-operator: (optional principal),
        pickup-location: (string-ascii 100),
        destination: (string-ascii 100),
        pickup-coordinates: (optional { lat: int, lon: int }),
        dest-coordinates: (optional { lat: int, lon: int }),
        package-weight: uint,              ;; Weight in grams
        package-description: (string-ascii 200),
        payment-amount: uint,              ;; Total payment in micro-STX
        platform-fee: uint,                ;; Platform fee in micro-STX
        drone-fee: uint,                   ;; Drone operator fee in micro-STX
        status: (string-ascii 20),
        created-block: uint,
        assigned-block: (optional uint),
        pickup-block: (optional uint),
        delivered-block: (optional uint),
        expiry-block: uint,
        priority-level: uint,              ;; 1=low, 2=medium, 3=high, 4=urgent
        special-instructions: (string-ascii 300),
        estimated-distance: (optional uint), ;; Distance in meters
        customer-rating: (optional uint),   ;; Customer rating for drone (1-5)
        drone-rating: (optional uint)       ;; Drone rating for customer (1-5)
    }
)

;; Payment escrow for each delivery
(define-map delivery-escrow
    uint
    {
        total-amount: uint,
        platform-fee-paid: bool,
        drone-fee-paid: bool,
        refund-requested: bool,
        locked-until: uint
    }
)

;; Delivery dispute records
(define-map delivery-disputes
    uint
    {
        disputer: principal,               ;; Who raised the dispute
        reason: (string-ascii 200),
        evidence: (string-ascii 500),
        created-block: uint,
        resolution-block: (optional uint),
        resolution: (optional (string-ascii 200)),
        resolved-by: (optional principal)
    }
)

;; Customer delivery history tracking
(define-map customer-stats
    principal
    {
        total-deliveries: uint,
        successful-deliveries: uint,
        cancelled-deliveries: uint,
        disputed-deliveries: uint,
        total-spent: uint,
        average-rating: uint
    }
)

;; Drone operator delivery history
(define-map operator-stats
    principal
    {
        total-assignments: uint,
        successful-deliveries: uint,
        cancelled-deliveries: uint,
        disputed-deliveries: uint,
        total-earned: uint,
        average-rating: uint
    }
)

;; Helper function to validate weight
(define-private (is-valid-weight (weight uint))
    (and (>= weight MIN-WEIGHT) (<= weight MAX-WEIGHT))
)

;; Helper function to validate payment amount
(define-private (is-valid-payment (amount uint))
    (and (>= amount MIN-PAYMENT) (<= amount MAX-PAYMENT))
)

;; Helper function to validate location string
(define-private (is-valid-location (location (string-ascii 100)))
    (> (len location) u0)
)

;; Helper function to validate status
(define-private (is-valid-status (status (string-ascii 20)))
    (or (is-eq status STATUS-PENDING)
        (is-eq status STATUS-ASSIGNED)
        (is-eq status STATUS-IN-TRANSIT)
        (is-eq status STATUS-DELIVERED)
        (is-eq status STATUS-CANCELLED)
        (is-eq status STATUS-DISPUTED)
        (is-eq status STATUS-EXPIRED))
)

;; Helper function to calculate platform fee
(define-private (calculate-platform-fee (amount uint))
    (/ (* amount PLATFORM-FEE-RATE) u100)
)

;; Helper function to check if delivery is expired
(define-private (is-delivery-expired (delivery-id uint))
    (match (map-get? deliveries delivery-id)
        delivery-info
        (>= block-height (get expiry-block delivery-info))
        false
    )
)

;; Helper function to update customer statistics
(define-private (update-customer-stats (customer principal) (successful bool) (amount uint))
    (let
        (
            (current-stats (default-to {
                total-deliveries: u0,
                successful-deliveries: u0,
                cancelled-deliveries: u0,
                disputed-deliveries: u0,
                total-spent: u0,
                average-rating: u0
            } (map-get? customer-stats customer)))
        )
        (map-set customer-stats customer
            (merge current-stats {
                total-deliveries: (+ (get total-deliveries current-stats) u1),
                successful-deliveries: (if successful 
                                         (+ (get successful-deliveries current-stats) u1)
                                         (get successful-deliveries current-stats)),
                total-spent: (+ (get total-spent current-stats) amount)
            })
        )
    )
)

;; Public function to create a new delivery request
(define-public (create-delivery 
    (pickup-location (string-ascii 100))
    (destination (string-ascii 100))
    (package-weight uint)
    (package-description (string-ascii 200))
    (payment-amount uint)
    (priority-level uint)
    (special-instructions (string-ascii 300))
)
    (let
        (
            (current-counter (var-get delivery-counter))
            (new-delivery-id (+ current-counter u1))
            (platform-fee (calculate-platform-fee payment-amount))
            (drone-fee (- payment-amount platform-fee))
            (expiry-block (+ block-height DELIVERY-TIMEOUT))
        )
        ;; Validation checks
        (asserts! (is-valid-location pickup-location) ERR-INVALID-LOCATION)
        (asserts! (is-valid-location destination) ERR-INVALID-LOCATION)
        (asserts! (is-valid-weight package-weight) ERR-INVALID-WEIGHT)
        (asserts! (is-valid-payment payment-amount) ERR-INVALID-PAYMENT)
        (asserts! (and (>= priority-level u1) (<= priority-level u4)) ERR-INVALID-STATUS)
        
        ;; Transfer payment to escrow
        (try! (stx-transfer? payment-amount tx-sender (as-contract tx-sender)))
        
        ;; Create delivery record
        (map-set deliveries new-delivery-id
            {
                customer: tx-sender,
                drone-operator: none,
                pickup-location: pickup-location,
                destination: destination,
                pickup-coordinates: none,
                dest-coordinates: none,
                package-weight: package-weight,
                package-description: package-description,
                payment-amount: payment-amount,
                platform-fee: platform-fee,
                drone-fee: drone-fee,
                status: STATUS-PENDING,
                created-block: block-height,
                assigned-block: none,
                pickup-block: none,
                delivered-block: none,
                expiry-block: expiry-block,
                priority-level: priority-level,
                special-instructions: special-instructions,
                estimated-distance: none,
                customer-rating: none,
                drone-rating: none
            }
        )
        
        ;; Create escrow record
        (map-set delivery-escrow new-delivery-id
            {
                total-amount: payment-amount,
                platform-fee-paid: false,
                drone-fee-paid: false,
                refund-requested: false,
                locked-until: u0
            }
        )
        
        ;; Update counters
        (var-set delivery-counter new-delivery-id)
        (var-set total-volume (+ (var-get total-volume) package-weight))
        
        (ok new-delivery-id)
    )
)

;; Public function for drone operators to accept delivery
(define-public (accept-delivery (delivery-id uint))
    (let
        (
            (delivery-info (unwrap! (map-get? deliveries delivery-id) ERR-DELIVERY-NOT-FOUND))
        )
        ;; Validation checks
        (asserts! (is-eq (get status delivery-info) STATUS-PENDING) ERR-INVALID-STATUS)
        (asserts! (is-none (get drone-operator delivery-info)) ERR-ALREADY-ASSIGNED)
        (asserts! (not (is-delivery-expired delivery-id)) ERR-DELIVERY-EXPIRED)
        
        ;; Update delivery with drone assignment
        (map-set deliveries delivery-id
            (merge delivery-info {
                drone-operator: (some tx-sender),
                status: STATUS-ASSIGNED,
                assigned-block: (some block-height)
            })
        )
        
        (ok true)
    )
)

;; Public function to confirm pickup
(define-public (confirm-pickup (delivery-id uint))
    (let
        (
            (delivery-info (unwrap! (map-get? deliveries delivery-id) ERR-DELIVERY-NOT-FOUND))
        )
        ;; Only assigned drone can confirm pickup
        (asserts! (is-eq (some tx-sender) (get drone-operator delivery-info)) ERR-UNAUTHORIZED-DRONE)
        (asserts! (is-eq (get status delivery-info) STATUS-ASSIGNED) ERR-INVALID-STATUS)
        
        ;; Update status to in-transit
        (map-set deliveries delivery-id
            (merge delivery-info {
                status: STATUS-IN-TRANSIT,
                pickup-block: (some block-height)
            })
        )
        
        (ok true)
    )
)

;; Public function to confirm delivery completion
(define-public (confirm-delivery (delivery-id uint))
    (let
        (
            (delivery-info (unwrap! (map-get? deliveries delivery-id) ERR-DELIVERY-NOT-FOUND))
            (escrow-info (unwrap! (map-get? delivery-escrow delivery-id) ERR-DELIVERY-NOT-FOUND))
        )
        ;; Only assigned drone can confirm delivery
        (asserts! (is-eq (some tx-sender) (get drone-operator delivery-info)) ERR-UNAUTHORIZED-DRONE)
        (asserts! (is-eq (get status delivery-info) STATUS-IN-TRANSIT) ERR-INVALID-STATUS)
        
        ;; Update delivery status
        (map-set deliveries delivery-id
            (merge delivery-info {
                status: STATUS-DELIVERED,
                delivered-block: (some block-height)
            })
        )
        
        ;; Release payments
        (try! (release-payment delivery-id))
        
        ;; Update statistics
        (update-customer-stats (get customer delivery-info) true (get payment-amount delivery-info))
        
        (ok true)
    )
)

;; Private function to release escrowed payments
(define-private (release-payment (delivery-id uint))
    (let
        (
            (delivery-info (unwrap! (map-get? deliveries delivery-id) ERR-DELIVERY-NOT-FOUND))
            (escrow-info (unwrap! (map-get? delivery-escrow delivery-id) ERR-DELIVERY-NOT-FOUND))
            (drone-operator (unwrap! (get drone-operator delivery-info) ERR-UNAUTHORIZED-DRONE))
        )
        ;; Transfer platform fee
        (try! (as-contract (stx-transfer? (get platform-fee delivery-info) tx-sender (var-get contract-owner))))
        
        ;; Transfer drone fee
        (try! (as-contract (stx-transfer? (get drone-fee delivery-info) tx-sender drone-operator)))
        
        ;; Update escrow status
        (map-set delivery-escrow delivery-id
            (merge escrow-info {
                platform-fee-paid: true,
                drone-fee-paid: true
            })
        )
        
        ;; Update platform fee collected
        (var-set platform-fee-collected (+ (var-get platform-fee-collected) (get platform-fee delivery-info)))
        
        (ok true)
    )
)

;; Public function to cancel delivery (customer only)
(define-public (cancel-delivery (delivery-id uint))
    (let
        (
            (delivery-info (unwrap! (map-get? deliveries delivery-id) ERR-DELIVERY-NOT-FOUND))
            (escrow-info (unwrap! (map-get? delivery-escrow delivery-id) ERR-DELIVERY-NOT-FOUND))
        )
        ;; Only customer can cancel
        (asserts! (is-eq tx-sender (get customer delivery-info)) ERR-NOT-AUTHORIZED)
        ;; Can only cancel pending deliveries
        (asserts! (is-eq (get status delivery-info) STATUS-PENDING) ERR-INVALID-STATUS)
        
        ;; Update status
        (map-set deliveries delivery-id
            (merge delivery-info { status: STATUS-CANCELLED })
        )
        
        ;; Refund customer
        (try! (as-contract (stx-transfer? (get total-amount escrow-info) tx-sender (get customer delivery-info))))
        
        (ok true)
    )
)

;; Read-only function to get delivery information
(define-read-only (get-delivery-info (delivery-id uint))
    (map-get? deliveries delivery-id)
)

;; Read-only function to get delivery status
(define-read-only (get-delivery-status (delivery-id uint))
    (match (map-get? deliveries delivery-id)
        delivery-info (some (get status delivery-info))
        none
    )
)

;; Read-only function to get customer statistics
(define-read-only (get-customer-stats (customer principal))
    (map-get? customer-stats customer)
)

;; Read-only function to get operator statistics
(define-read-only (get-operator-stats (operator principal))
    (map-get? operator-stats operator)
)

;; Read-only function to get total deliveries
(define-read-only (get-total-deliveries)
    (var-get delivery-counter)
)

;; Read-only function to get platform statistics
(define-read-only (get-platform-stats)
    {
        total-deliveries: (var-get delivery-counter),
        total-volume: (var-get total-volume),
        total-fees-collected: (var-get platform-fee-collected)
    }
)
