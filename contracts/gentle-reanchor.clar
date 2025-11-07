;; gentle-reanchor contract
;; Offers anchor back to the primary task with summary

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u200))
(define-constant err-not-found (err u201))
(define-constant err-already-exists (err u202))
(define-constant err-invalid-input (err u203))
(define-constant err-unauthorized (err u204))
(define-constant max-task-description-length u256)
(define-constant max-summary-length u512)
(define-constant max-anchors-per-user u50)

;; Data Variables
(define-data-var total-anchors uint u0)
(define-data-var total-reanchor-attempts uint u0)
(define-data-var successful-reanchors uint u0)
(define-data-var notification-cooldown uint u10)
(define-data-var system-enabled bool true)

;; Data Maps
(define-map task-anchors
  { user: principal, anchor-id: uint }
  {
    task-name: (string-ascii 128),
    task-description: (string-ascii 256),
    priority: uint,
    created-at: uint,
    is-primary: bool,
    is-active: bool,
    reanchor-count: uint
  }
)

(define-map user-anchor-data
  { user: principal }
  {
    total-anchors: uint,
    primary-anchor-id: uint,
    last-notification: uint,
    total-notifications: uint,
    success-rate: uint,
    is-registered: bool
  }
)

(define-map anchor-summaries
  { user: principal, anchor-id: uint }
  {
    summary-text: (string-ascii 512),
    generated-at: uint,
    view-count: uint,
    helpful: bool
  }
)

(define-map reanchor-history
  { user: principal, attempt-id: uint }
  {
    anchor-id: uint,
    timestamp: uint,
    was-successful: bool,
    time-away: uint
  }
)

(define-map notification-preferences
  { user: principal }
  {
    enabled: bool,
    frequency: uint,
    gentle-mode: bool,
    auto-summary: bool
  }
)

;; Read-only functions
(define-read-only (get-task-anchor (user principal) (anchor-id uint))
  (map-get? task-anchors { user: user, anchor-id: anchor-id })
)

(define-read-only (get-user-anchor-data (user principal))
  (map-get? user-anchor-data { user: user })
)

(define-read-only (get-anchor-summary (user principal) (anchor-id uint))
  (map-get? anchor-summaries { user: user, anchor-id: anchor-id })
)

(define-read-only (get-reanchor-history (user principal) (attempt-id uint))
  (map-get? reanchor-history { user: user, attempt-id: attempt-id })
)

(define-read-only (get-notification-preferences (user principal))
  (map-get? notification-preferences { user: user })
)

(define-read-only (get-primary-anchor (user principal))
  (let
    (
      (user-data (unwrap! (map-get? user-anchor-data { user: user }) (err err-not-found)))
      (primary-id (get primary-anchor-id user-data))
    )
    (ok (map-get? task-anchors { user: user, anchor-id: primary-id }))
  )
)

(define-read-only (get-total-anchors)
  (ok (var-get total-anchors))
)

(define-read-only (get-success-rate)
  (let
    (
      (total (var-get total-reanchor-attempts))
      (successful (var-get successful-reanchors))
    )
    (if (> total u0)
      (ok (/ (* successful u100) total))
      (ok u0)
    )
  )
)

(define-read-only (is-system-enabled)
  (ok (var-get system-enabled))
)

;; Public functions
(define-public (register-user)
  (let
    (
      (user tx-sender)
      (existing-data (map-get? user-anchor-data { user: user }))
    )
    (asserts! (is-none existing-data) err-already-exists)
    (map-set user-anchor-data
      { user: user }
      {
        total-anchors: u0,
        primary-anchor-id: u0,
        last-notification: u0,
        total-notifications: u0,
        success-rate: u0,
        is-registered: true
      }
    )
    (map-set notification-preferences
      { user: user }
      {
        enabled: true,
        frequency: (var-get notification-cooldown),
        gentle-mode: true,
        auto-summary: true
      }
    )
    (ok true)
  )
)

(define-public (create-task-anchor (task-name (string-ascii 128)) (task-description (string-ascii 256)) (priority uint) (is-primary bool))
  (let
    (
      (user tx-sender)
      (user-data (unwrap! (map-get? user-anchor-data { user: user }) err-not-found))
      (new-anchor-id (+ (get total-anchors user-data) u1))
    )
    (asserts! (var-get system-enabled) err-invalid-input)
    (asserts! (> (len task-name) u0) err-invalid-input)
    (asserts! (<= (len task-description) max-task-description-length) err-invalid-input)
    (asserts! (< (get total-anchors user-data) max-anchors-per-user) err-invalid-input)
    
    (map-set task-anchors
      { user: user, anchor-id: new-anchor-id }
      {
        task-name: task-name,
        task-description: task-description,
        priority: priority,
        created-at: stacks-block-height,
        is-primary: is-primary,
        is-active: true,
        reanchor-count: u0
      }
    )
    
    (map-set user-anchor-data
      { user: user }
      (merge user-data {
        total-anchors: new-anchor-id,
        primary-anchor-id: (if is-primary new-anchor-id (get primary-anchor-id user-data))
      })
    )
    
    (var-set total-anchors (+ (var-get total-anchors) u1))
    (ok new-anchor-id)
  )
)

(define-public (generate-summary (anchor-id uint) (summary-text (string-ascii 512)))
  (let
    (
      (user tx-sender)
      (anchor (unwrap! (map-get? task-anchors { user: user, anchor-id: anchor-id }) err-not-found))
    )
    (asserts! (> (len summary-text) u0) err-invalid-input)
    (asserts! (<= (len summary-text) max-summary-length) err-invalid-input)
    
    (map-set anchor-summaries
      { user: user, anchor-id: anchor-id }
      {
        summary-text: summary-text,
        generated-at: stacks-block-height,
        view-count: u0,
        helpful: false
      }
    )
    (ok true)
  )
)

(define-public (trigger-reanchor (anchor-id uint))
  (let
    (
      (user tx-sender)
      (user-data (unwrap! (map-get? user-anchor-data { user: user }) err-not-found))
      (anchor (unwrap! (map-get? task-anchors { user: user, anchor-id: anchor-id }) err-not-found))
      (prefs (unwrap! (map-get? notification-preferences { user: user }) err-not-found))
      (time-since-last (- stacks-block-height (get last-notification user-data)))
      (attempt-id (var-get total-reanchor-attempts))
    )
    (asserts! (get enabled prefs) err-unauthorized)
    (asserts! (get is-active anchor) err-invalid-input)
    (asserts! (>= time-since-last (get frequency prefs)) err-invalid-input)
    
    ;; Record reanchor attempt
    (map-set reanchor-history
      { user: user, attempt-id: attempt-id }
      {
        anchor-id: anchor-id,
        timestamp: stacks-block-height,
        was-successful: true,
        time-away: time-since-last
      }
    )
    
    ;; Update anchor
    (map-set task-anchors
      { user: user, anchor-id: anchor-id }
      (merge anchor { reanchor-count: (+ (get reanchor-count anchor) u1) })
    )
    
    ;; Update user data
    (map-set user-anchor-data
      { user: user }
      (merge user-data {
        last-notification: stacks-block-height,
        total-notifications: (+ (get total-notifications user-data) u1)
      })
    )
    
    (var-set total-reanchor-attempts (+ attempt-id u1))
    (var-set successful-reanchors (+ (var-get successful-reanchors) u1))
    (ok true)
  )
)

(define-public (mark-anchor-helpful (anchor-id uint) (helpful bool))
  (let
    (
      (user tx-sender)
      (summary (unwrap! (map-get? anchor-summaries { user: user, anchor-id: anchor-id }) err-not-found))
    )
    (map-set anchor-summaries
      { user: user, anchor-id: anchor-id }
      (merge summary { helpful: helpful })
    )
    (ok true)
  )
)

(define-public (view-summary (anchor-id uint))
  (let
    (
      (user tx-sender)
      (summary (unwrap! (map-get? anchor-summaries { user: user, anchor-id: anchor-id }) err-not-found))
    )
    (map-set anchor-summaries
      { user: user, anchor-id: anchor-id }
      (merge summary { view-count: (+ (get view-count summary) u1) })
    )
    (ok summary)
  )
)

(define-public (update-notification-preferences (enabled bool) (frequency uint) (gentle-mode bool) (auto-summary bool))
  (let
    (
      (user tx-sender)
    )
    (map-set notification-preferences
      { user: user }
      {
        enabled: enabled,
        frequency: frequency,
        gentle-mode: gentle-mode,
        auto-summary: auto-summary
      }
    )
    (ok true)
  )
)

(define-public (deactivate-anchor (anchor-id uint))
  (let
    (
      (user tx-sender)
      (anchor (unwrap! (map-get? task-anchors { user: user, anchor-id: anchor-id }) err-not-found))
    )
    (map-set task-anchors
      { user: user, anchor-id: anchor-id }
      (merge anchor { is-active: false })
    )
    (ok true)
  )
)

;; Admin functions
(define-public (set-notification-cooldown (new-cooldown uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (var-set notification-cooldown new-cooldown)
    (ok true)
  )
)

(define-public (toggle-system (enabled bool))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (var-set system-enabled enabled)
    (ok true)
  )
)
