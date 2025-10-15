;; Route Optimization Engine Contract
;; Optimize transit routes based on rider demand data, analyze usage patterns,
;; coordinate service adjustments, manage capacity planning, and improve efficiency

;; Error constants
(define-constant ERR-NOT-AUTHORIZED (err u100))
(define-constant ERR-NOT-FOUND (err u101))
(define-constant ERR-ALREADY-EXISTS (err u102))
(define-constant ERR-INVALID-PARAMS (err u103))
(define-constant ERR-INVALID-STATUS (err u104))
(define-constant ERR-INSUFFICIENT-DATA (err u105))
(define-constant ERR-ROUTE-CONFLICT (err u106))

;; Contract constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant MIN-RIDERSHIP-DATA u10) ;; Minimum data points for analysis
(define-constant MAX-ROUTE-STOPS u50)
(define-constant OPTIMIZATION-THRESHOLD u80) ;; Efficiency threshold percentage
(define-constant DATA-VALIDITY-BLOCKS u2016) ;; ~14 days

;; Transit routes
(define-map transit-routes
  { route-id: uint }
  {
    route-name: (string-ascii 100),
    operator: principal,
    route-type: (string-ascii 20), ;; "bus", "train", "metro", "tram"
    stops: (list 50 (string-ascii 100)),
    schedule-frequency: uint, ;; Minutes between services
    capacity-per-vehicle: uint,
    vehicles-assigned: uint,
    operational-status: (string-ascii 15), ;; "active", "suspended", "maintenance"
    efficiency-score: uint, ;; 0-100 based on utilization
    last-optimization: uint,
    creation-date: uint
  }
)

;; Ridership data points
(define-map ridership-data
  { data-id: uint }
  {
    route-id: uint,
    stop-name: (string-ascii 100),
    timestamp: uint,
    boarding-count: uint,
    alighting-count: uint,
    occupancy-level: uint, ;; 0-100 percentage
    delay-minutes: uint,
    reporter: principal,
    data-quality: uint, ;; 0-100 accuracy score
    verified: bool
  }
)

;; Route performance metrics
(define-map route-metrics
  { route-id: uint, period: uint }
  {
    total-ridership: uint,
    average-occupancy: uint,
    on-time-performance: uint, ;; Percentage
    revenue-per-km: uint,
    cost-per-passenger: uint,
    environmental-impact: uint, ;; CO2 grams per passenger-km
    passenger-satisfaction: uint, ;; 0-100 rating
    peak-hour-utilization: uint,
    off-peak-utilization: uint
  }
)

;; Optimization recommendations
(define-map optimization-recommendations
  { recommendation-id: uint }
  {
    route-id: uint,
    recommendation-type: (string-ascii 30), ;; "frequency", "capacity", "route-change", "schedule"
    current-value: uint,
    recommended-value: uint,
    expected-improvement: uint, ;; Percentage improvement
    implementation-cost: uint,
    priority-level: uint, ;; 1-5 scale
    generated-date: uint,
    status: (string-ascii 15), ;; "pending", "approved", "implemented", "rejected"
    decision-maker: (optional principal)
  }
)

;; Demand patterns analysis
(define-map demand-patterns
  { pattern-id: uint }
  {
    route-id: uint,
    time-period: (string-ascii 20), ;; "morning-peak", "evening-peak", "off-peak", "weekend"
    demand-level: uint, ;; 0-100 scale
    capacity-utilization: uint, ;; 0-100 percentage
    service-frequency: uint, ;; Current frequency
    optimal-frequency: uint, ;; Recommended frequency
    demand-variability: uint, ;; Standard deviation
    seasonal-factor: uint ;; Adjustment for seasonal variations
  }
)

;; Transit operators
(define-map transit-operators
  { operator: principal }
  {
    operator-name: (string-ascii 100),
    license-number: (string-ascii 50),
    service-areas: (list 10 (string-ascii 50)),
    total-routes: uint,
    total-vehicles: uint,
    efficiency-rating: uint, ;; 0-100
    safety-score: uint, ;; 0-100
    environmental-rating: uint, ;; 0-100
    last-audit: uint,
    verified: bool
  }
)

;; Vehicle fleet management
(define-map vehicle-fleet
  { vehicle-id: uint }
  {
    operator: principal,
    vehicle-type: (string-ascii 20),
    capacity: uint,
    fuel-efficiency: uint, ;; km per liter or kWh per 100km
    maintenance-status: (string-ascii 15), ;; "operational", "maintenance", "repair"
    current-route: (optional uint),
    utilization-rate: uint, ;; 0-100 percentage
    emissions-per-km: uint, ;; grams CO2 per km
    last-service: uint,
    registration-date: uint
  }
)

;; Real-time service alerts
(define-map service-alerts
  { alert-id: uint }
  {
    route-id: uint,
    alert-type: (string-ascii 20), ;; "delay", "cancellation", "detour", "maintenance"
    severity: uint, ;; 1-5 scale
    description: (string-ascii 300),
    affected-stops: (list 20 (string-ascii 100)),
    start-time: uint,
    estimated-end-time: (optional uint),
    reporter: principal,
    status: (string-ascii 10), ;; "active", "resolved"
    impact-level: uint ;; 1-100 passenger impact
  }
)

;; Data variables
(define-data-var next-route-id uint u1)
(define-data-var next-data-id uint u1)
(define-data-var next-recommendation-id uint u1)
(define-data-var next-pattern-id uint u1)
(define-data-var next-vehicle-id uint u1)
(define-data-var next-alert-id uint u1)
(define-data-var total-routes uint u0)
(define-data-var total-operators uint u0)
(define-data-var system-efficiency uint u75) ;; Overall system efficiency

;; Register transit operator
(define-public (register-operator
    (operator-name (string-ascii 100))
    (license-number (string-ascii 50))
    (service-areas (list 10 (string-ascii 50)))
  )
  (begin
    (asserts! (> (len operator-name) u0) ERR-INVALID-PARAMS)
    (asserts! (> (len license-number) u0) ERR-INVALID-PARAMS)
    (asserts! (is-none (map-get? transit-operators { operator: tx-sender })) ERR-ALREADY-EXISTS)
    
    (map-set transit-operators
      { operator: tx-sender }
      {
        operator-name: operator-name,
        license-number: license-number,
        service-areas: service-areas,
        total-routes: u0,
        total-vehicles: u0,
        efficiency-rating: u75,
        safety-score: u100,
        environmental-rating: u75,
        last-audit: stacks-block-height,
        verified: false
      }
    )
    
    (var-set total-operators (+ (var-get total-operators) u1))
    (ok true)
  )
)

;; Create new transit route
(define-public (create-route
    (route-name (string-ascii 100))
    (route-type (string-ascii 20))
    (stops (list 50 (string-ascii 100)))
    (schedule-frequency uint)
    (capacity-per-vehicle uint)
    (vehicles-assigned uint)
  )
  (let
    (
      (route-id (var-get next-route-id))
      (operator-data (unwrap! (map-get? transit-operators { operator: tx-sender }) ERR-NOT-FOUND))
    )
    (asserts! (> (len route-name) u0) ERR-INVALID-PARAMS)
    (asserts! (> (len stops) u0) ERR-INVALID-PARAMS)
    (asserts! (> schedule-frequency u0) ERR-INVALID-PARAMS)
    (asserts! (> capacity-per-vehicle u0) ERR-INVALID-PARAMS)
    (asserts! (get verified operator-data) ERR-NOT-AUTHORIZED)
    
    (map-set transit-routes
      { route-id: route-id }
      {
        route-name: route-name,
        operator: tx-sender,
        route-type: route-type,
        stops: stops,
        schedule-frequency: schedule-frequency,
        capacity-per-vehicle: capacity-per-vehicle,
        vehicles-assigned: vehicles-assigned,
        operational-status: "active",
        efficiency-score: u50, ;; Initial neutral score
        last-optimization: stacks-block-height,
        creation-date: stacks-block-height
      }
    )
    
    ;; Update operator stats
    (map-set transit-operators
      { operator: tx-sender }
      (merge operator-data { total-routes: (+ (get total-routes operator-data) u1) })
    )
    
    (var-set next-route-id (+ route-id u1))
    (var-set total-routes (+ (var-get total-routes) u1))
    (ok route-id)
  )
)

;; Submit ridership data
(define-public (submit-ridership-data
    (route-id uint)
    (stop-name (string-ascii 100))
    (boarding-count uint)
    (alighting-count uint)
    (occupancy-level uint)
    (delay-minutes uint)
  )
  (let
    (
      (data-id (var-get next-data-id))
    )
    (asserts! (is-some (map-get? transit-routes { route-id: route-id })) ERR-NOT-FOUND)
    (asserts! (> (len stop-name) u0) ERR-INVALID-PARAMS)
    (asserts! (<= occupancy-level u100) ERR-INVALID-PARAMS)
    
    (map-set ridership-data
      { data-id: data-id }
      {
        route-id: route-id,
        stop-name: stop-name,
        timestamp: stacks-block-height,
        boarding-count: boarding-count,
        alighting-count: alighting-count,
        occupancy-level: occupancy-level,
        delay-minutes: delay-minutes,
        reporter: tx-sender,
        data-quality: u80, ;; Default quality score
        verified: false
      }
    )
    
    (var-set next-data-id (+ data-id u1))
    (ok data-id)
  )
)

;; Generate optimization recommendation
(define-public (generate-optimization-recommendation
    (route-id uint)
    (recommendation-type (string-ascii 30))
    (current-value uint)
    (recommended-value uint)
    (expected-improvement uint)
    (implementation-cost uint)
    (priority-level uint)
  )
  (let
    (
      (recommendation-id (var-get next-recommendation-id))
      (route-data (unwrap! (map-get? transit-routes { route-id: route-id }) ERR-NOT-FOUND))
    )
    (asserts! (is-eq (get operator route-data) tx-sender) ERR-NOT-AUTHORIZED)
    (asserts! (> (len recommendation-type) u0) ERR-INVALID-PARAMS)
    (asserts! (and (>= priority-level u1) (<= priority-level u5)) ERR-INVALID-PARAMS)
    
    (map-set optimization-recommendations
      { recommendation-id: recommendation-id }
      {
        route-id: route-id,
        recommendation-type: recommendation-type,
        current-value: current-value,
        recommended-value: recommended-value,
        expected-improvement: expected-improvement,
        implementation-cost: implementation-cost,
        priority-level: priority-level,
        generated-date: stacks-block-height,
        status: "pending",
        decision-maker: none
      }
    )
    
    (var-set next-recommendation-id (+ recommendation-id u1))
    (ok recommendation-id)
  )
)

;; Update route efficiency
(define-public (update-route-efficiency (route-id uint) (new-efficiency uint))
  (begin
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
    (asserts! (<= new-efficiency u100) ERR-INVALID-PARAMS)
    
    (let
      (
        (route-data (unwrap! (map-get? transit-routes { route-id: route-id }) ERR-NOT-FOUND))
      )
      (map-set transit-routes
        { route-id: route-id }
        (merge route-data {
          efficiency-score: new-efficiency,
          last-optimization: stacks-block-height
        })
      )
      (ok true)
    )
  )
)

;; Create service alert
(define-public (create-service-alert
    (route-id uint)
    (alert-type (string-ascii 20))
    (severity uint)
    (description (string-ascii 300))
    (affected-stops (list 20 (string-ascii 100)))
    (estimated-end-time (optional uint))
  )
  (let
    (
      (alert-id (var-get next-alert-id))
      (route-data (unwrap! (map-get? transit-routes { route-id: route-id }) ERR-NOT-FOUND))
    )
    (asserts! (is-eq (get operator route-data) tx-sender) ERR-NOT-AUTHORIZED)
    (asserts! (and (>= severity u1) (<= severity u5)) ERR-INVALID-PARAMS)
    (asserts! (> (len description) u0) ERR-INVALID-PARAMS)
    
    (map-set service-alerts
      { alert-id: alert-id }
      {
        route-id: route-id,
        alert-type: alert-type,
        severity: severity,
        description: description,
        affected-stops: affected-stops,
        start-time: stacks-block-height,
        estimated-end-time: estimated-end-time,
        reporter: tx-sender,
        status: "active",
        impact-level: (* severity u20) ;; Simplified impact calculation
      }
    )
    
    (var-set next-alert-id (+ alert-id u1))
    (ok alert-id)
  )
)

;; Add vehicle to fleet
(define-public (add-vehicle
    (vehicle-type (string-ascii 20))
    (capacity uint)
    (fuel-efficiency uint)
    (emissions-per-km uint)
  )
  (let
    (
      (vehicle-id (var-get next-vehicle-id))
      (operator-data (unwrap! (map-get? transit-operators { operator: tx-sender }) ERR-NOT-FOUND))
    )
    (asserts! (> (len vehicle-type) u0) ERR-INVALID-PARAMS)
    (asserts! (> capacity u0) ERR-INVALID-PARAMS)
    (asserts! (get verified operator-data) ERR-NOT-AUTHORIZED)
    
    (map-set vehicle-fleet
      { vehicle-id: vehicle-id }
      {
        operator: tx-sender,
        vehicle-type: vehicle-type,
        capacity: capacity,
        fuel-efficiency: fuel-efficiency,
        maintenance-status: "operational",
        current-route: none,
        utilization-rate: u0,
        emissions-per-km: emissions-per-km,
        last-service: stacks-block-height,
        registration-date: stacks-block-height
      }
    )
    
    ;; Update operator vehicle count
    (map-set transit-operators
      { operator: tx-sender }
      (merge operator-data { total-vehicles: (+ (get total-vehicles operator-data) u1) })
    )
    
    (var-set next-vehicle-id (+ vehicle-id u1))
    (ok vehicle-id)
  )
)

;; Helper functions
(define-private (calculate-route-efficiency (route-id uint))
  ;; Simplified efficiency calculation - in production would analyze ridership data
  u75
)

;; Read-only functions
(define-read-only (get-route (route-id uint))
  (map-get? transit-routes { route-id: route-id })
)

(define-read-only (get-operator (operator principal))
  (map-get? transit-operators { operator: operator })
)

(define-read-only (get-ridership-data (data-id uint))
  (map-get? ridership-data { data-id: data-id })
)

(define-read-only (get-route-metrics (route-id uint) (period uint))
  (map-get? route-metrics { route-id: route-id, period: period })
)

(define-read-only (get-recommendation (recommendation-id uint))
  (map-get? optimization-recommendations { recommendation-id: recommendation-id })
)

(define-read-only (get-service-alert (alert-id uint))
  (map-get? service-alerts { alert-id: alert-id })
)

(define-read-only (get-vehicle (vehicle-id uint))
  (map-get? vehicle-fleet { vehicle-id: vehicle-id })
)

(define-read-only (get-system-stats)
  {
    total-routes: (var-get total-routes),
    total-operators: (var-get total-operators),
    system-efficiency: (var-get system-efficiency),
    next-route-id: (var-get next-route-id),
    next-data-id: (var-get next-data-id)
  }
)

;; Admin functions
(define-public (verify-operator (operator principal))
  (begin
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
    (let
      (
        (operator-data (unwrap! (map-get? transit-operators { operator: operator }) ERR-NOT-FOUND))
      )
      (map-set transit-operators
        { operator: operator }
        (merge operator-data { verified: true })
      )
      (ok true)
    )
  )
)

(define-public (update-system-efficiency (new-efficiency uint))
  (begin
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
    (asserts! (<= new-efficiency u100) ERR-INVALID-PARAMS)
    (var-set system-efficiency new-efficiency)
    (ok new-efficiency)
  )
)

