;; title: instagram-reinstall-velocity-calculator
;; version: 1.0.0
;; summary: Measures decreasing intervals between 'permanent' app deletions and shame-filled reinstalls
;; description: This contract tracks Instagram detox attempts and calculates the velocity of relapses

;; Error constants
(define-constant ERR-NOT-AUTHORIZED (err u100))
(define-constant ERR-INVALID-INPUT (err u101))
(define-constant ERR-DETOX-NOT-FOUND (err u102))
(define-constant ERR-ALREADY-RELAPSED (err u103))
(define-constant ERR-NO-ACTIVE-DETOX (err u104))
(define-constant ERR-SHAME-LEVEL-INVALID (err u105))
(define-constant ERR-CALCULATION-ERROR (err u106))

;; Contract owner
(define-constant CONTRACT-OWNER tx-sender)

;; Maximum values for validation
(define-constant MAX-SHAME-LEVEL u10)
(define-constant MIN-SHAME-LEVEL u1)
(define-constant MAX-DETOX-DURATION u1000000) ;; ~11.5 days in blocks

;; Data variables for global statistics
(define-data-var total-detox-attempts uint u0)
(define-data-var total-relapses uint u0)
(define-data-var shortest-detox-duration uint u999999)
(define-data-var longest-detox-duration uint u0)
(define-data-var average-shame-level uint u5)

;; Map to track user detox attempts
(define-map user-detox-records
  { user: principal }
  {
    current-detox-id: uint,
    total-attempts: uint,
    total-relapses: uint,
    shortest-duration: uint,
    longest-duration: uint,
    current-streak: uint,
    best-streak: uint,
    total-shame-points: uint
  }
)

;; Map to track individual detox attempts
(define-map detox-attempts
  { user: principal, detox-id: uint }
  {
    start-block: uint,
    end-block: (optional uint),
    duration: (optional uint),
    shame-level: (optional uint),
    relapsed: bool,
    notes: (string-ascii 200)
  }
)

;; Map to calculate velocity patterns
(define-map velocity-data
  { user: principal }
  {
    last-three-durations: (list 3 uint),
    velocity-trend: int, ;; Positive = improving, Negative = declining
    acceleration: int,
    prediction-next: uint
  }
)

;; Map for shame level tracking
(define-map shame-statistics
  { user: principal }
  {
    shame-distribution: (list 10 uint), ;; Count for each shame level 1-10
    average-shame: uint,
    peak-shame: uint,
    shame-trend: int
  }
)

;; Public function to start a detox attempt
(define-public (start-detox (notes (string-ascii 200)))
  (let
    (
      (user tx-sender)
      (user-record (default-to 
        {
          current-detox-id: u0,
          total-attempts: u0,
          total-relapses: u0,
          shortest-duration: u999999,
          longest-duration: u0,
          current-streak: u0,
          best-streak: u0,
          total-shame-points: u0
        }
        (map-get? user-detox-records { user: user })
      ))
      (new-detox-id (+ (get current-detox-id user-record) u1))
    )
    ;; Validate input
    (asserts! (> (len notes) u0) ERR-INVALID-INPUT)
    
    ;; Update user record
    (map-set user-detox-records
      { user: user }
      (merge user-record {
        current-detox-id: new-detox-id,
        total-attempts: (+ (get total-attempts user-record) u1)
      })
    )
    
    ;; Create new detox attempt
    (map-set detox-attempts
      { user: user, detox-id: new-detox-id }
      {
        start-block: stacks-block-height,
        end-block: none,
        duration: none,
        shame-level: none,
        relapsed: false,
        notes: notes
      }
    )
    
    ;; Update global statistics
    (var-set total-detox-attempts (+ (var-get total-detox-attempts) u1))
    
    (ok new-detox-id)
  )
)

;; Public function to record a relapse
(define-public (record-relapse (detox-id uint) (shame-level uint) (relapse-notes (string-ascii 200)))
  (let
    (
      (user tx-sender)
      (detox-attempt (unwrap! (map-get? detox-attempts { user: user, detox-id: detox-id }) ERR-DETOX-NOT-FOUND))
      (user-record (unwrap! (map-get? user-detox-records { user: user }) ERR-DETOX-NOT-FOUND))
      (duration (- stacks-block-height (get start-block detox-attempt)))
    )
    ;; Validate inputs
    (asserts! (and (>= shame-level MIN-SHAME-LEVEL) (<= shame-level MAX-SHAME-LEVEL)) ERR-SHAME-LEVEL-INVALID)
    (asserts! (not (get relapsed detox-attempt)) ERR-ALREADY-RELAPSED)
    (asserts! (> (len relapse-notes) u0) ERR-INVALID-INPUT)
    
    ;; Update detox attempt with relapse data
    (map-set detox-attempts
      { user: user, detox-id: detox-id }
      (merge detox-attempt {
        end-block: (some stacks-block-height),
        duration: (some duration),
        shame-level: (some shame-level),
        relapsed: true,
        notes: relapse-notes
      })
    )
    
    ;; Update user statistics
    (unwrap! (update-user-statistics user user-record duration shame-level) ERR-CALCULATION-ERROR)
    
    ;; Update velocity calculations
    (unwrap! (update-velocity-data user duration) ERR-CALCULATION-ERROR)
    
    ;; Update shame statistics
    (unwrap! (update-shame-statistics user shame-level) ERR-CALCULATION-ERROR)
    
    ;; Update global statistics
    (var-set total-relapses (+ (var-get total-relapses) u1))
    (update-global-duration-stats duration)
    
    (ok duration)
  )
)

;; Public function to get user statistics
(define-read-only (get-user-stats (user principal))
  (let
    (
      (user-record (map-get? user-detox-records { user: user }))
      (velocity (map-get? velocity-data { user: user }))
      (shame-stats (map-get? shame-statistics { user: user }))
    )
    {
      user-record: user-record,
      velocity-data: velocity,
      shame-statistics: shame-stats
    }
  )
)

;; Public function to get detox attempt details
(define-read-only (get-detox-attempt (user principal) (detox-id uint))
  (map-get? detox-attempts { user: user, detox-id: detox-id })
)

;; Public function to calculate current detox duration
(define-read-only (get-current-detox-duration (user principal))
  (let
    (
      (user-record (unwrap! (map-get? user-detox-records { user: user }) ERR-DETOX-NOT-FOUND))
      (current-detox (unwrap! (map-get? detox-attempts 
        { user: user, detox-id: (get current-detox-id user-record) }) ERR-DETOX-NOT-FOUND))
    )
    (if (get relapsed current-detox)
      ERR-NO-ACTIVE-DETOX
      (ok (- stacks-block-height (get start-block current-detox)))
    )
  )
)

;; Public function to get velocity prediction
(define-read-only (get-relapse-prediction (user principal))
  (let
    (
      (velocity (map-get? velocity-data { user: user }))
    )
    (match velocity
      some-velocity (ok (get prediction-next some-velocity))
      (err ERR-DETOX-NOT-FOUND)
    )
  )
)

;; Public function to get global statistics
(define-read-only (get-global-stats)
  {
    total-attempts: (var-get total-detox-attempts),
    total-relapses: (var-get total-relapses),
    success-rate: (calculate-success-rate),
    shortest-duration: (var-get shortest-detox-duration),
    longest-duration: (var-get longest-detox-duration),
    average-shame: (var-get average-shame-level)
  }
)

;; Private function to update user statistics
(define-private (update-user-statistics (user principal) (user-record { current-detox-id: uint, total-attempts: uint, total-relapses: uint, shortest-duration: uint, longest-duration: uint, current-streak: uint, best-streak: uint, total-shame-points: uint }) (duration uint) (shame-level uint))
  (let
    (
      (new-shortest (if (< duration (get shortest-duration user-record)) duration (get shortest-duration user-record)))
      (new-longest (if (> duration (get longest-duration user-record)) duration (get longest-duration user-record)))
      (new-total-shame (+ (get total-shame-points user-record) shame-level))
    )
    (map-set user-detox-records
      { user: user }
      (merge user-record {
        total-relapses: (+ (get total-relapses user-record) u1),
        shortest-duration: new-shortest,
        longest-duration: new-longest,
        current-streak: u0, ;; Reset current streak on relapse
        total-shame-points: new-total-shame
      })
    )
    (ok true)
  )
)

;; Private function to update velocity data
(define-private (update-velocity-data (user principal) (duration uint))
  (let
    (
      (current-velocity (default-to 
        {
          last-three-durations: (list),
          velocity-trend: 0,
          acceleration: 0,
          prediction-next: duration
        }
        (map-get? velocity-data { user: user })
      ))
      (updated-durations (unwrap! (as-max-len? (append (get last-three-durations current-velocity) duration) u3) ERR-CALCULATION-ERROR))
      (trend (calculate-trend updated-durations))
      (prediction (calculate-prediction updated-durations trend))
    )
    (map-set velocity-data
      { user: user }
      {
        last-three-durations: updated-durations,
        velocity-trend: trend,
        acceleration: (- trend (get velocity-trend current-velocity)),
        prediction-next: prediction
      }
    )
    (ok true)
  )
)

;; Private function to update shame statistics
(define-private (update-shame-statistics (user principal) (shame-level uint))
  (let
    (
      (current-stats (default-to
        {
          shame-distribution: (list u0 u0 u0 u0 u0 u0 u0 u0 u0 u0),
          average-shame: u5,
          peak-shame: shame-level,
          shame-trend: 0
        }
        (map-get? shame-statistics { user: user })
      ))
      (new-peak (if (> shame-level (get peak-shame current-stats)) shame-level (get peak-shame current-stats)))
    )
    (map-set shame-statistics
      { user: user }
      (merge current-stats {
        peak-shame: new-peak
      })
    )
    (ok true)
  )
)

;; Private function to update global duration statistics
(define-private (update-global-duration-stats (duration uint))
  (begin
    (if (< duration (var-get shortest-detox-duration))
      (var-set shortest-detox-duration duration)
      true
    )
    (if (> duration (var-get longest-detox-duration))
      (var-set longest-detox-duration duration)
      true
    )
  )
)

;; Private function to calculate trend from durations
(define-private (calculate-trend (durations (list 3 uint)))
  (let
    (
      (length (len durations))
    )
    (if (<= length u1)
      0
      (if (< (unwrap-panic (element-at? durations (- length u1))) 
             (unwrap-panic (element-at? durations u0)))
        -1 ;; Declining (getting worse)
        1  ;; Improving
      )
    )
  )
)

;; Private function to calculate prediction
(define-private (calculate-prediction (durations (list 3 uint)) (trend int))
  (let
    (
      (length (len durations))
    )
    (if (is-eq length u0)
      u100 ;; Default prediction
      (let
        (
          (last-duration (unwrap-panic (element-at? durations (- length u1))))
        )
        (if (is-eq trend -1)
          (/ (* last-duration u8) u10) ;; Getting 20% worse
          (/ (* last-duration u12) u10) ;; Getting 20% better
        )
      )
    )
  )
)

;; Private function to calculate success rate
(define-private (calculate-success-rate)
  (let
    (
      (attempts (var-get total-detox-attempts))
      (relapses (var-get total-relapses))
    )
    (if (is-eq attempts u0)
      u0
      (/ (* (- attempts relapses) u100) attempts)
    )
  )
)

