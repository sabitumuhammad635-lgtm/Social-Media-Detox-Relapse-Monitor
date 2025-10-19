;; title: twitter-replacement-app-graveyard
;; version: 1.0.0
;; summary: Catalogs the growing collection of 'healthier' social media alternatives that lasted exactly 2.3 days each
;; description: This contract tracks attempts to replace Twitter with healthier alternatives and their inevitable failures

;; Error constants
(define-constant ERR-NOT-AUTHORIZED (err u200))
(define-constant ERR-INVALID-INPUT (err u201))
(define-constant ERR-APP-NOT-FOUND (err u202))
(define-constant ERR-APP-ALREADY-ABANDONED (err u203))
(define-constant ERR-APP-ALREADY-EXISTS (err u204))
(define-constant ERR-INVALID-RATING (err u205))
(define-constant ERR-CALCULATION-ERROR (err u206))
(define-constant ERR-LIST-FULL (err u207))

;; Contract owner
(define-constant CONTRACT-OWNER tx-sender)

;; Constants for validation and calculations
(define-constant MAX-APP-NAME-LENGTH u50)
(define-constant MAX-DESCRIPTION-LENGTH u200)
(define-constant MAX-FAILURE-REASON-LENGTH u300)
(define-constant MIN-RATING u1)
(define-constant MAX-RATING u10)
(define-constant MAX-APPS-PER-USER u20)
(define-constant AVERAGE-LIFESPAN-BLOCKS u2300) ;; Approximately 2.3 days in blocks

;; Global statistics
(define-data-var total-alternative-apps uint u0)
(define-data-var total-abandoned-apps uint u0)
(define-data-var shortest-lifespan uint u999999)
(define-data-var longest-lifespan uint u0)
(define-data-var average-lifespan uint AVERAGE-LIFESPAN-BLOCKS)
(define-data-var most-popular-failure-category uint u1) ;; 1=confusing, 2=boring, 3=no-network, 4=missing-features, 5=other

;; Map to track user's alternative app attempts
(define-map user-app-records
  { user: principal }
  {
    total-apps-tried: uint,
    total-abandoned: uint,
    currently-active-apps: uint,
    shortest-attempt: uint,
    longest-attempt: uint,
    average-attempt-duration: uint,
    failure-pattern-score: uint, ;; Higher = more predictable failures
    optimism-level: uint ;; 1-10, how optimistic they are about alternatives
  }
)

;; Map to track individual alternative apps
(define-map alternative-apps
  { user: principal, app-id: uint }
  {
    app-name: (string-ascii 50),
    description: (string-ascii 200),
    category: uint, ;; 1=twitter-like, 2=decentralized, 3=mindful, 4=niche, 5=other
    install-block: uint,
    abandon-block: (optional uint),
    lifespan: (optional uint),
    initial-enthusiasm: uint, ;; 1-10 rating
    final-disappointment: (optional uint), ;; 1-10 rating
    failure-reason: (optional (string-ascii 300)),
    failure-category: (optional uint), ;; 1=confusing, 2=boring, 3=no-network, 4=missing-features, 5=other
    would-recommend: (optional bool),
    abandoned: bool
  }
)

;; Map to track app popularity and statistics
(define-map app-statistics
  { app-name: (string-ascii 50) }
  {
    total-users: uint,
    average-lifespan: uint,
    average-enthusiasm: uint,
    average-disappointment: uint,
    most-common-failure: uint,
    recommendation-rate: uint
  }
)

;; Map to track failure patterns
(define-map failure-analytics
  { user: principal }
  {
    failure-categories: (list 5 uint), ;; Count for each failure category
    predictability-score: uint,
    learning-curve: int, ;; Positive = getting better at picking, Negative = getting worse
    reality-check-factor: uint ;; How much their expectations differ from reality
  }
)

;; Map to track temporal patterns
(define-map temporal-patterns
  { user: principal }
  {
    weekend-vs-weekday-install: uint, ;; Ratio of weekend to weekday installs
    seasonal-pattern: (list 4 uint), ;; Install counts by season
    time-of-day-preference: uint, ;; Most common install time (0-23)
    post-twitter-session-installs: uint ;; Apps installed right after using Twitter
  }
)

;; Public function to add a new alternative app
(define-public (add-alternative-app (app-name (string-ascii 50)) (description (string-ascii 200)) (category uint) (initial-enthusiasm uint))
  (let
    (
      (user tx-sender)
      (user-record (default-to
        {
          total-apps-tried: u0,
          total-abandoned: u0,
          currently-active-apps: u0,
          shortest-attempt: u999999,
          longest-attempt: u0,
          average-attempt-duration: u0,
          failure-pattern-score: u0,
          optimism-level: u5
        }
        (map-get? user-app-records { user: user })
      ))
      (new-app-id (+ (get total-apps-tried user-record) u1))
    )
    ;; Validate inputs
    (asserts! (and (> (len app-name) u0) (<= (len app-name) MAX-APP-NAME-LENGTH)) ERR-INVALID-INPUT)
    (asserts! (and (> (len description) u0) (<= (len description) MAX-DESCRIPTION-LENGTH)) ERR-INVALID-INPUT)
    (asserts! (and (>= category u1) (<= category u5)) ERR-INVALID-INPUT)
    (asserts! (and (>= initial-enthusiasm MIN-RATING) (<= initial-enthusiasm MAX-RATING)) ERR-INVALID-RATING)
    (asserts! (< (get total-apps-tried user-record) MAX-APPS-PER-USER) ERR-LIST-FULL)
    
    ;; Update user record
    (map-set user-app-records
      { user: user }
      (merge user-record {
        total-apps-tried: new-app-id,
        currently-active-apps: (+ (get currently-active-apps user-record) u1),
        optimism-level: (calculate-optimism-level initial-enthusiasm (get optimism-level user-record))
      })
    )
    
    ;; Create new alternative app record
    (map-set alternative-apps
      { user: user, app-id: new-app-id }
      {
        app-name: app-name,
        description: description,
        category: category,
        install-block: stacks-block-height,
        abandon-block: none,
        lifespan: none,
        initial-enthusiasm: initial-enthusiasm,
        final-disappointment: none,
        failure-reason: none,
        failure-category: none,
        would-recommend: none,
        abandoned: false
      }
    )
    
    ;; Update app statistics
    (unwrap! (update-app-statistics app-name initial-enthusiasm none none none) ERR-CALCULATION-ERROR)
    
    ;; Update global statistics
    (var-set total-alternative-apps (+ (var-get total-alternative-apps) u1))
    
    (ok new-app-id)
  )
)

;; Public function to abandon an alternative app
(define-public (abandon-app (app-id uint) (final-disappointment uint) (failure-reason (string-ascii 300)) (failure-category uint) (would-recommend bool))
  (let
    (
      (user tx-sender)
      (app-record (unwrap! (map-get? alternative-apps { user: user, app-id: app-id }) ERR-APP-NOT-FOUND))
      (user-record (unwrap! (map-get? user-app-records { user: user }) ERR-APP-NOT-FOUND))
      (lifespan (- stacks-block-height (get install-block app-record)))
    )
    ;; Validate inputs
    (asserts! (and (>= final-disappointment MIN-RATING) (<= final-disappointment MAX-RATING)) ERR-INVALID-RATING)
    (asserts! (and (> (len failure-reason) u0) (<= (len failure-reason) MAX-FAILURE-REASON-LENGTH)) ERR-INVALID-INPUT)
    (asserts! (and (>= failure-category u1) (<= failure-category u5)) ERR-INVALID-INPUT)
    (asserts! (not (get abandoned app-record)) ERR-APP-ALREADY-ABANDONED)
    
    ;; Update app record with abandonment data
    (map-set alternative-apps
      { user: user, app-id: app-id }
      (merge app-record {
        abandon-block: (some stacks-block-height),
        lifespan: (some lifespan),
        final-disappointment: (some final-disappointment),
        failure-reason: (some failure-reason),
        failure-category: (some failure-category),
        would-recommend: (some would-recommend),
        abandoned: true
      })
    )
    
    ;; Update user statistics
    (unwrap! (update-user-abandonment-stats user user-record lifespan) ERR-CALCULATION-ERROR)
    
    ;; Update failure analytics
    (unwrap! (update-failure-analytics user failure-category final-disappointment (get initial-enthusiasm app-record)) ERR-CALCULATION-ERROR)
    
    ;; Update app statistics
    (unwrap! (update-app-statistics (get app-name app-record) (get initial-enthusiasm app-record) (some final-disappointment) (some failure-category) (some would-recommend)) ERR-CALCULATION-ERROR)
    
    ;; Update global statistics
    (var-set total-abandoned-apps (+ (var-get total-abandoned-apps) u1))
    (update-global-lifespan-stats lifespan)
    (update-global-failure-category failure-category)
    
    (ok lifespan)
  )
)

;; Public function to get user's app graveyard
(define-read-only (get-user-graveyard (user principal))
  (let
    (
      (user-record (map-get? user-app-records { user: user }))
      (failure-data (map-get? failure-analytics { user: user }))
      (temporal-data (map-get? temporal-patterns { user: user }))
    )
    {
      user-record: user-record,
      failure-analytics: failure-data,
      temporal-patterns: temporal-data
    }
  )
)

;; Public function to get specific app details
(define-read-only (get-app-details (user principal) (app-id uint))
  (map-get? alternative-apps { user: user, app-id: app-id })
)

;; Public function to get app statistics
(define-read-only (get-app-stats (app-name (string-ascii 50)))
  (map-get? app-statistics { app-name: app-name })
)

;; Public function to get global graveyard statistics
(define-read-only (get-global-graveyard-stats)
  {
    total-apps: (var-get total-alternative-apps),
    total-abandoned: (var-get total-abandoned-apps),
    abandonment-rate: (calculate-abandonment-rate),
    shortest-lifespan: (var-get shortest-lifespan),
    longest-lifespan: (var-get longest-lifespan),
    average-lifespan: (var-get average-lifespan),
    most-popular-failure: (var-get most-popular-failure-category)
  }
)

;; Public function to get failure pattern prediction
(define-read-only (get-failure-prediction (user principal) (category uint) (initial-enthusiasm uint))
  (let
    (
      (analytics (map-get? failure-analytics { user: user }))
      (user-record (map-get? user-app-records { user: user }))
    )
    (match analytics
      some-analytics {
        predicted-lifespan: (calculate-predicted-lifespan category initial-enthusiasm (get predictability-score some-analytics)),
        failure-probability: (calculate-failure-probability category some-analytics),
        recommended-action: (get-recommendation user-record some-analytics)
      }
      {
        predicted-lifespan: AVERAGE-LIFESPAN-BLOCKS,
        failure-probability: u70, ;; Default 70% chance of failure
        recommended-action: u1 ;; 1=try-it, 2=be-cautious, 3=dont-bother
      }
    )
  )
)

;; Private function to update user abandonment statistics
(define-private (update-user-abandonment-stats (user principal) (user-record { total-apps-tried: uint, total-abandoned: uint, currently-active-apps: uint, shortest-attempt: uint, longest-attempt: uint, average-attempt-duration: uint, failure-pattern-score: uint, optimism-level: uint }) (lifespan uint))
  (let
    (
      (new-total-abandoned (+ (get total-abandoned user-record) u1))
      (new-shortest (if (< lifespan (get shortest-attempt user-record)) lifespan (get shortest-attempt user-record)))
      (new-longest (if (> lifespan (get longest-attempt user-record)) lifespan (get longest-attempt user-record)))
      (new-average (calculate-new-average (get average-attempt-duration user-record) lifespan new-total-abandoned))
    )
    (map-set user-app-records
      { user: user }
      (merge user-record {
        total-abandoned: new-total-abandoned,
        currently-active-apps: (- (get currently-active-apps user-record) u1),
        shortest-attempt: new-shortest,
        longest-attempt: new-longest,
        average-attempt-duration: new-average,
        failure-pattern-score: (calculate-pattern-score new-total-abandoned (get total-apps-tried user-record))
      })
    )
    (ok true)
  )
)

;; Private function to update failure analytics
(define-private (update-failure-analytics (user principal) (failure-category uint) (disappointment uint) (initial-enthusiasm uint))
  (let
    (
      (current-analytics (default-to
        {
          failure-categories: (list u0 u0 u0 u0 u0),
          predictability-score: u0,
          learning-curve: 0,
          reality-check-factor: u5
        }
        (map-get? failure-analytics { user: user })
      ))
      (reality-gap (if (> initial-enthusiasm disappointment) (- initial-enthusiasm disappointment) u0))
    )
    (map-set failure-analytics
      { user: user }
      (merge current-analytics {
        predictability-score: (+ (get predictability-score current-analytics) u1),
        reality-check-factor: (calculate-reality-check reality-gap (get reality-check-factor current-analytics))
      })
    )
    (ok true)
  )
)

;; Private function to update app statistics
(define-private (update-app-statistics (app-name (string-ascii 50)) (initial-enthusiasm uint) (final-disappointment (optional uint)) (failure-category (optional uint)) (would-recommend (optional bool)))
  (let
    (
      (current-stats (default-to
        {
          total-users: u0,
          average-lifespan: u0,
          average-enthusiasm: u0,
          average-disappointment: u0,
          most-common-failure: u1,
          recommendation-rate: u0
        }
        (map-get? app-statistics { app-name: app-name })
      ))
      (new-total-users (+ (get total-users current-stats) u1))
    )
    (map-set app-statistics
      { app-name: app-name }
      (merge current-stats {
        total-users: new-total-users,
        average-enthusiasm: (calculate-new-average (get average-enthusiasm current-stats) initial-enthusiasm new-total-users)
      })
    )
    (ok true)
  )
)

;; Private function to calculate optimism level
(define-private (calculate-optimism-level (enthusiasm uint) (current-optimism uint))
  (let
    (
      (optimism-boost (/ enthusiasm u2))
    )
    (if (> (+ current-optimism optimism-boost) u10)
      u10
      (+ current-optimism optimism-boost)
    )
  )
)

;; Private function to calculate new average
(define-private (calculate-new-average (current-avg uint) (new-value uint) (count uint))
  (if (is-eq count u0)
    new-value
    (/ (+ (* current-avg (- count u1)) new-value) count)
  )
)

;; Private function to calculate pattern score
(define-private (calculate-pattern-score (abandoned uint) (total uint))
  (if (is-eq total u0)
    u0
    (/ (* abandoned u100) total)
  )
)

;; Private function to calculate reality check factor
(define-private (calculate-reality-check (reality-gap uint) (current-factor uint))
  (let
    (
      (adjustment (/ reality-gap u2))
    )
    (if (> (+ current-factor adjustment) u10)
      u10
      (+ current-factor adjustment)
    )
  )
)

;; Private function to update global lifespan statistics
(define-private (update-global-lifespan-stats (lifespan uint))
  (begin
    (if (< lifespan (var-get shortest-lifespan))
      (var-set shortest-lifespan lifespan)
      true
    )
    (if (> lifespan (var-get longest-lifespan))
      (var-set longest-lifespan lifespan)
      true
    )
    ;; Update average (simplified)
    (var-set average-lifespan (/ (+ (var-get average-lifespan) lifespan) u2))
  )
)

;; Private function to update global failure category statistics
(define-private (update-global-failure-category (category uint))
  (if (and (>= category u1) (<= category u5))
    (var-set most-popular-failure-category category)
    true
  )
)

;; Private function to calculate abandonment rate
(define-private (calculate-abandonment-rate)
  (let
    (
      (total (var-get total-alternative-apps))
      (abandoned (var-get total-abandoned-apps))
    )
    (if (is-eq total u0)
      u0
      (/ (* abandoned u100) total)
    )
  )
)

;; Private function to calculate predicted lifespan
(define-private (calculate-predicted-lifespan (category uint) (enthusiasm uint) (predictability uint))
  (let
    (
      (base-lifespan AVERAGE-LIFESPAN-BLOCKS)
      (enthusiasm-modifier (/ (* enthusiasm u20) u10)) ;; 20% per enthusiasm point
      (category-modifier (if (is-eq category u2) u150 u100)) ;; Decentralized apps last 50% longer
    )
    (/ (* base-lifespan enthusiasm-modifier category-modifier) u10000)
  )
)

;; Private function to calculate failure probability
(define-private (calculate-failure-probability (category uint) (analytics { failure-categories: (list 5 uint), predictability-score: uint, learning-curve: int, reality-check-factor: uint }))
  (let
    (
      (base-probability u70) ;; Base 70% failure rate
      (predictability-bonus (/ (get predictability-score analytics) u5))
    )
    (if (> (+ base-probability predictability-bonus) u95)
      u95
      (+ base-probability predictability-bonus)
    )
  )
)

;; Private function to get recommendation
(define-private (get-recommendation (user-record (optional { total-apps-tried: uint, total-abandoned: uint, currently-active-apps: uint, shortest-attempt: uint, longest-attempt: uint, average-attempt-duration: uint, failure-pattern-score: uint, optimism-level: uint })) (analytics { failure-categories: (list 5 uint), predictability-score: uint, learning-curve: int, reality-check-factor: uint }))
  (match user-record
    some-record
      (if (> (get failure-pattern-score some-record) u80)
        u3 ;; Don't bother - high failure rate
        (if (> (get optimism-level some-record) u7)
          u1 ;; Try it - high optimism
          u2 ;; Be cautious
        )
      )
    u1 ;; Try it - no history
  )
)

