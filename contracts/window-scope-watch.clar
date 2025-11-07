;; window-scope-watch contract
;; Detects cross-project tab hopping and monitors window scope activity

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-already-exists (err u102))
(define-constant err-invalid-input (err u103))
(define-constant err-threshold-exceeded (err u104))
(define-constant max-scope-name-length u64)
(define-constant max-context-history u100)

;; Data Variables
(define-data-var global-switch-threshold uint u5)
(define-data-var total-switches uint u0)
(define-data-var active-users uint u0)
(define-data-var monitoring-enabled bool true)

;; Data Maps
(define-map window-scopes
  { user: principal, scope-id: uint }
  {
    scope-name: (string-ascii 64),
    project-name: (string-ascii 64),
    timestamp: uint,
    is-active: bool,
    switch-count: uint
  }
)

(define-map user-profiles
  { user: principal }
  {
    total-scopes: uint,
    current-scope-id: uint,
    last-switch-time: uint,
    warning-count: uint,
    is-registered: bool
  }
)

(define-map context-switches
  { user: principal, switch-id: uint }
  {
    from-scope-id: uint,
    to-scope-id: uint,
    timestamp: uint,
    duration: uint
  }
)

(define-map scope-statistics
  { scope-id: uint }
  {
    total-visits: uint,
    total-duration: uint,
    average-session: uint,
    last-accessed: uint
  }
)

;; Read-only functions
(define-read-only (get-window-scope (user principal) (scope-id uint))
  (map-get? window-scopes { user: user, scope-id: scope-id })
)

(define-read-only (get-user-profile (user principal))
  (map-get? user-profiles { user: user })
)

(define-read-only (get-context-switch (user principal) (switch-id uint))
  (map-get? context-switches { user: user, switch-id: switch-id })
)

(define-read-only (get-scope-stats (scope-id uint))
  (map-get? scope-statistics { scope-id: scope-id })
)

(define-read-only (get-switch-threshold)
  (ok (var-get global-switch-threshold))
)

(define-read-only (get-total-switches)
  (ok (var-get total-switches))
)

(define-read-only (get-active-users)
  (ok (var-get active-users))
)

(define-read-only (is-monitoring-enabled)
  (ok (var-get monitoring-enabled))
)

(define-read-only (check-switch-limit (user principal))
  (let
    (
      (profile (unwrap! (map-get? user-profiles { user: user }) (err err-not-found)))
      (threshold (var-get global-switch-threshold))
    )
    (ok (< (get warning-count profile) threshold))
  )
)

;; Public functions
(define-public (register-user)
  (let
    (
      (user tx-sender)
      (existing-profile (map-get? user-profiles { user: user }))
    )
    (asserts! (is-none existing-profile) err-already-exists)
    (map-set user-profiles
      { user: user }
      {
        total-scopes: u0,
        current-scope-id: u0,
        last-switch-time: stacks-block-height,
        warning-count: u0,
        is-registered: true
      }
    )
    (var-set active-users (+ (var-get active-users) u1))
    (ok true)
  )
)

(define-public (create-window-scope (scope-name (string-ascii 64)) (project-name (string-ascii 64)))
  (let
    (
      (user tx-sender)
      (profile (unwrap! (map-get? user-profiles { user: user }) err-not-found))
      (new-scope-id (+ (get total-scopes profile) u1))
    )
    (asserts! (var-get monitoring-enabled) err-invalid-input)
    (asserts! (> (len scope-name) u0) err-invalid-input)
    (asserts! (<= (len scope-name) max-scope-name-length) err-invalid-input)
    
    (map-set window-scopes
      { user: user, scope-id: new-scope-id }
      {
        scope-name: scope-name,
        project-name: project-name,
        timestamp: stacks-block-height,
        is-active: true,
        switch-count: u0
      }
    )
    
    (map-set user-profiles
      { user: user }
      (merge profile { total-scopes: new-scope-id })
    )
    
    (map-set scope-statistics
      { scope-id: new-scope-id }
      {
        total-visits: u1,
        total-duration: u0,
        average-session: u0,
        last-accessed: stacks-block-height
      }
    )
    
    (ok new-scope-id)
  )
)

(define-public (switch-scope (to-scope-id uint))
  (let
    (
      (user tx-sender)
      (profile (unwrap! (map-get? user-profiles { user: user }) err-not-found))
      (from-scope-id (get current-scope-id profile))
      (to-scope (unwrap! (map-get? window-scopes { user: user, scope-id: to-scope-id }) err-not-found))
      (duration (- stacks-block-height (get last-switch-time profile)))
      (new-warning-count (+ (get warning-count profile) u1))
    )
    (asserts! (var-get monitoring-enabled) err-invalid-input)
    (asserts! (not (is-eq from-scope-id to-scope-id)) err-invalid-input)
    (asserts! (< new-warning-count (var-get global-switch-threshold)) err-threshold-exceeded)
    
    ;; Record the context switch
    (map-set context-switches
      { user: user, switch-id: (var-get total-switches) }
      {
        from-scope-id: from-scope-id,
        to-scope-id: to-scope-id,
        timestamp: stacks-block-height,
        duration: duration
      }
    )
    
    ;; Update user profile
    (map-set user-profiles
      { user: user }
      (merge profile {
        current-scope-id: to-scope-id,
        last-switch-time: stacks-block-height,
        warning-count: new-warning-count
      })
    )
    
    ;; Update statistics
    (let
      (
        (stats (default-to
          { total-visits: u0, total-duration: u0, average-session: u0, last-accessed: u0 }
          (map-get? scope-statistics { scope-id: to-scope-id })
        ))
      )
      (map-set scope-statistics
        { scope-id: to-scope-id }
        {
          total-visits: (+ (get total-visits stats) u1),
          total-duration: (+ (get total-duration stats) duration),
          average-session: (/ (+ (get total-duration stats) duration) (+ (get total-visits stats) u1)),
          last-accessed: stacks-block-height
        }
      )
    )
    
    (var-set total-switches (+ (var-get total-switches) u1))
    (ok true)
  )
)

(define-public (reset-warning-count)
  (let
    (
      (user tx-sender)
      (profile (unwrap! (map-get? user-profiles { user: user }) err-not-found))
    )
    (map-set user-profiles
      { user: user }
      (merge profile { warning-count: u0 })
    )
    (ok true)
  )
)

(define-public (deactivate-scope (scope-id uint))
  (let
    (
      (user tx-sender)
      (scope (unwrap! (map-get? window-scopes { user: user, scope-id: scope-id }) err-not-found))
    )
    (map-set window-scopes
      { user: user, scope-id: scope-id }
      (merge scope { is-active: false })
    )
    (ok true)
  )
)

;; Admin functions
(define-public (set-switch-threshold (new-threshold uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (var-set global-switch-threshold new-threshold)
    (ok true)
  )
)

(define-public (toggle-monitoring (enabled bool))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (var-set monitoring-enabled enabled)
    (ok true)
  )
)
