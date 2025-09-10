;; drone-registry
;; A comprehensive smart contract for managing drone registration, status tracking, and coordination
;; in a decentralized delivery network. Handles drone registration, location updates, status management,
;; and performance tracking with reputation scoring.

;; Error constants
(define-constant ERR-NOT-AUTHORIZED (err u1001))
(define-constant ERR-DRONE-NOT-FOUND (err u1002))
(define-constant ERR-ALREADY-REGISTERED (err u1003))
(define-constant ERR-INVALID-CAPACITY (err u1004))
(define-constant ERR-INVALID-RANGE (err u1005))
(define-constant ERR-INVALID-LOCATION (err u1006))
(define-constant ERR-INVALID-STATUS (err u1007))
(define-constant ERR-DRONE-NOT-AVAILABLE (err u1008))
(define-constant ERR-INVALID-COORDINATES (err u1009))
(define-constant ERR-INSUFFICIENT-REPUTATION (err u1010))

;; Status constants
(define-constant STATUS-ACTIVE "active")
(define-constant STATUS-BUSY "busy")
(define-constant STATUS-MAINTENANCE "maintenance")
(define-constant STATUS-OFFLINE "offline")
(define-constant STATUS-SUSPENDED "suspended")

;; Configuration constants
(define-constant MIN-CAPACITY u10)     ;; Minimum capacity in grams
(define-constant MAX-CAPACITY u10000)  ;; Maximum capacity in grams
(define-constant MIN-RANGE u5)         ;; Minimum range in kilometers
(define-constant MAX-RANGE u200)       ;; Maximum range in kilometers
(define-constant MIN-REPUTATION u0)    ;; Minimum reputation score
(define-constant MAX-REPUTATION u100)  ;; Maximum reputation score
(define-constant INITIAL-REPUTATION u50) ;; Starting reputation for new drones

;; Data variables
(define-data-var drone-counter uint u0)
(define-data-var contract-owner principal tx-sender)

;; Drone data structure
(define-map drones
    principal
    {
        drone-id: uint,
        capacity: uint,                    ;; Payload capacity in grams
        max-range: uint,                   ;; Maximum flight range in kilometers
        current-location: (string-ascii 100), ;; GPS coordinates or location identifier
        status: (string-ascii 20),         ;; Current operational status
        total-deliveries: uint,            ;; Total completed deliveries
        successful-deliveries: uint,       ;; Successfully completed deliveries
        reputation-score: uint,            ;; Performance score (0-100)
        registration-block: uint,          ;; Block height when registered
        last-update-block: uint,           ;; Last status update block
        maintenance-due: uint,             ;; Block when maintenance is due
        earnings: uint,                    ;; Total earnings in micro-STX
        is-certified: bool,                ;; Certification status
        operator-rating: uint              ;; Average operator rating (0-100)
    }
)

;; Drone location tracking for proximity searches
(define-map drone-locations
    principal
    {
        latitude: int,     ;; Latitude * 1000000 for precision
        longitude: int,    ;; Longitude * 1000000 for precision
        altitude: uint,    ;; Altitude in meters
        last-updated: uint ;; Block height of last update
    }
)

;; Drone maintenance records
(define-map maintenance-records
    { drone-owner: principal, maintenance-id: uint }
    {
        maintenance-type: (string-ascii 50),
        start-block: uint,
        end-block: (optional uint),
        cost: uint,
        description: (string-ascii 200)
    }
)

;; Track maintenance counter per drone
(define-map maintenance-counters principal uint)

;; Geographic regions for service areas
(define-map service-areas
    principal
    {
        region-name: (string-ascii 50),
        min-lat: int,
        max-lat: int,
        min-lon: int,
        max-lon: int,
        service-fee-multiplier: uint ;; Multiplier for pricing (100 = 1.0x)
    }
)

;; Helper function to validate capacity
(define-private (is-valid-capacity (capacity uint))
    (and (>= capacity MIN-CAPACITY) (<= capacity MAX-CAPACITY))
)

;; Helper function to validate range
(define-private (is-valid-range (range uint))
    (and (>= range MIN-RANGE) (<= range MAX-RANGE))
)

;; Helper function to validate status
(define-private (is-valid-status (status (string-ascii 20)))
    (or (is-eq status STATUS-ACTIVE)
        (is-eq status STATUS-BUSY)
        (is-eq status STATUS-MAINTENANCE)
        (is-eq status STATUS-OFFLINE)
        (is-eq status STATUS-SUSPENDED))
)

;; Helper function to validate location string
(define-private (is-valid-location (location (string-ascii 100)))
    (> (len location) u0)
)

;; Helper function to calculate reputation score
(define-private (calculate-reputation (total uint) (successful uint))
    (if (is-eq total u0)
        INITIAL-REPUTATION
        (/ (* successful u100) total)
    )
)

;; Helper function to check if drone needs maintenance
(define-private (needs-maintenance (drone-owner principal))
    (match (map-get? drones drone-owner)
        drone-info
        (>= block-height (get maintenance-due drone-info))
        false
    )
)

;; Public function to register a new drone
(define-public (register-drone (capacity uint) (max-range uint) (initial-location (string-ascii 100)))
    (let
        (
            (current-counter (var-get drone-counter))
            (new-drone-id (+ current-counter u1))
        )
        (asserts! (is-none (map-get? drones tx-sender)) ERR-ALREADY-REGISTERED)
        (asserts! (is-valid-capacity capacity) ERR-INVALID-CAPACITY)
        (asserts! (is-valid-range max-range) ERR-INVALID-RANGE)
        (asserts! (is-valid-location initial-location) ERR-INVALID-LOCATION)
        
        ;; Register the drone
        (map-set drones tx-sender
            {
                drone-id: new-drone-id,
                capacity: capacity,
                max-range: max-range,
                current-location: initial-location,
                status: STATUS-ACTIVE,
                total-deliveries: u0,
                successful-deliveries: u0,
                reputation-score: INITIAL-REPUTATION,
                registration-block: block-height,
                last-update-block: block-height,
                maintenance-due: (+ block-height u1000), ;; Maintenance due in 1000 blocks
                earnings: u0,
                is-certified: false,
                operator-rating: INITIAL-REPUTATION
            }
        )
        
        ;; Initialize maintenance counter
        (map-set maintenance-counters tx-sender u0)
        
        ;; Update counter
        (var-set drone-counter new-drone-id)
        
        (ok new-drone-id)
    )
)

;; Public function to update drone status
(define-public (update-drone-status (new-status (string-ascii 20)))
    (let
        (
            (drone-info (unwrap! (map-get? drones tx-sender) ERR-DRONE-NOT-FOUND))
        )
        (asserts! (is-valid-status new-status) ERR-INVALID-STATUS)
        
        ;; Update the drone status
        (map-set drones tx-sender
            (merge drone-info {
                status: new-status,
                last-update-block: block-height
            })
        )
        
        (ok true)
    )
)

;; Public function to update drone location
(define-public (update-location (new-location (string-ascii 100)))
    (let
        (
            (drone-info (unwrap! (map-get? drones tx-sender) ERR-DRONE-NOT-FOUND))
        )
        (asserts! (is-valid-location new-location) ERR-INVALID-LOCATION)
        
        ;; Update location in drones map
        (map-set drones tx-sender
            (merge drone-info {
                current-location: new-location,
                last-update-block: block-height
            })
        )
        
        (ok true)
    )
)

;; Public function to update precise coordinates
(define-public (update-coordinates (lat int) (lon int) (alt uint))
    (begin
        (asserts! (is-some (map-get? drones tx-sender)) ERR-DRONE-NOT-FOUND)
        (asserts! (and (>= lat -90000000) (<= lat 90000000)) ERR-INVALID-COORDINATES)
        (asserts! (and (>= lon -180000000) (<= lon 180000000)) ERR-INVALID-COORDINATES)
        
        (map-set drone-locations tx-sender
            {
                latitude: lat,
                longitude: lon,
                altitude: alt,
                last-updated: block-height
            }
        )
        
        (ok true)
    )
)

;; Public function to record delivery completion
(define-public (record-delivery (successful bool))
    (let
        (
            (drone-info (unwrap! (map-get? drones tx-sender) ERR-DRONE-NOT-FOUND))
            (new-total (+ (get total-deliveries drone-info) u1))
            (new-successful (if successful 
                              (+ (get successful-deliveries drone-info) u1)
                              (get successful-deliveries drone-info)
                          ))
            (new-reputation (calculate-reputation new-total new-successful))
        )
        
        ;; Update delivery statistics
        (map-set drones tx-sender
            (merge drone-info {
                total-deliveries: new-total,
                successful-deliveries: new-successful,
                reputation-score: new-reputation,
                last-update-block: block-height
            })
        )
        
        (ok new-reputation)
    )
)

;; Public function to start maintenance
(define-public (start-maintenance (maintenance-type (string-ascii 50)) (description (string-ascii 200)))
    (let
        (
            (drone-info (unwrap! (map-get? drones tx-sender) ERR-DRONE-NOT-FOUND))
            (current-counter (default-to u0 (map-get? maintenance-counters tx-sender)))
            (new-maintenance-id (+ current-counter u1))
        )
        ;; Update drone status to maintenance
        (try! (update-drone-status STATUS-MAINTENANCE))
        
        ;; Create maintenance record
        (map-set maintenance-records 
            { drone-owner: tx-sender, maintenance-id: new-maintenance-id }
            {
                maintenance-type: maintenance-type,
                start-block: block-height,
                end-block: none,
                cost: u0,
                description: description
            }
        )
        
        ;; Update maintenance counter
        (map-set maintenance-counters tx-sender new-maintenance-id)
        
        (ok new-maintenance-id)
    )
)

;; Read-only function to get drone information
(define-read-only (get-drone-info (drone-owner principal))
    (map-get? drones drone-owner)
)

;; Read-only function to get drone status
(define-read-only (get-drone-status (drone-owner principal))
    (match (map-get? drones drone-owner)
        drone-info (some (get status drone-info))
        none
    )
)

;; Read-only function to check if drone is registered
(define-read-only (is-drone-registered (drone-owner principal))
    (is-some (map-get? drones drone-owner))
)

;; Read-only function to get drone coordinates
(define-read-only (get-drone-coordinates (drone-owner principal))
    (map-get? drone-locations drone-owner)
)

;; Read-only function to get total registered drones
(define-read-only (get-total-drones)
    (var-get drone-counter)
)

;; Read-only function to get maintenance records
(define-read-only (get-maintenance-record (drone-owner principal) (maintenance-id uint))
    (map-get? maintenance-records { drone-owner: drone-owner, maintenance-id: maintenance-id })
)
