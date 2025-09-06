;; Reminder Service Contract
;; A comprehensive service for creating, managing, and executing reminders

;; Constants
(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_UNAUTHORIZED (err u100))
(define-constant ERR_REMINDER_NOT_FOUND (err u101))
(define-constant ERR_INVALID_TIME (err u102))
(define-constant ERR_INSUFFICIENT_PAYMENT (err u103))
(define-constant ERR_REMINDER_ALREADY_EXECUTED (err u104))
(define-constant ERR_INVALID_INPUT (err u105))
(define-constant ERR_PAYMENT_FAILED (err u106))
(define-constant MIN_REMINDER_TIME u1)
(define-constant MAX_REMINDER_TIME u1000000)
(define-constant MAX_FEE u100000000) ;; 100 STX max fee
(define-constant MIN_FEE u100000) ;; 0.1 STX min fee

;; Data Variables
(define-data-var next-reminder-id uint u1)
(define-data-var service-fee uint u1000000) ;; 1 STX in microSTX
(define-data-var contract-balance uint u0)

;; Data Maps
(define-map reminders
  { reminder-id: uint }
  {
    creator: principal,
    title: (string-ascii 100),
    description: (string-ascii 500),
    reminder-time: uint,
    created-at: uint,
    is-executed: bool,
    is-cancelled: bool,
    fee-paid: uint,
    notification-count: uint
  }
)

(define-map user-reminders
  { user: principal }
  { reminder-ids: (list 100 uint), total-reminders: uint }
)

(define-map reminder-notifications
  { reminder-id: uint, notification-id: uint }
  { sent-at: uint, status: (string-ascii 20) }
)

;; Input validation functions
(define-private (is-valid-title (title (string-ascii 100)))
  (and 
    (>= (len title) u1)
    (<= (len title) u100)
  )
)

(define-private (is-valid-description (description (string-ascii 500)))
  (and 
    (>= (len description) u1)
    (<= (len description) u500)
  )
)

(define-private (is-valid-time (reminder-time uint))
  (and 
    (> reminder-time block-height)
    (>= reminder-time MIN_REMINDER_TIME)
    (<= reminder-time (+ block-height MAX_REMINDER_TIME))
  )
)

(define-private (is-valid-fee (fee uint))
  (and 
    (>= fee MIN_FEE)
    (<= fee MAX_FEE)
  )
)

;; Read-only functions
(define-read-only (get-reminder (reminder-id uint))
  (map-get? reminders { reminder-id: reminder-id })
)

(define-read-only (get-user-reminders (user principal))
  (default-to 
    { reminder-ids: (list), total-reminders: u0 }
    (map-get? user-reminders { user: user })
  )
)

(define-read-only (get-service-fee)
  (var-get service-fee)
)

(define-read-only (get-contract-balance)
  (var-get contract-balance)
)

(define-read-only (get-next-reminder-id)
  (var-get next-reminder-id)
)

(define-read-only (is-reminder-due (reminder-id uint))
  (match (get-reminder reminder-id)
    reminder-data
    (and 
      (<= (get reminder-time reminder-data) block-height)
      (not (get is-executed reminder-data))
      (not (get is-cancelled reminder-data))
    )
    false
  )
)

(define-read-only (get-active-reminders (user principal))
  (let ((user-data (get-user-reminders user)))
    (filter is-reminder-active (get reminder-ids user-data))
  )
)

(define-read-only (is-reminder-active (reminder-id uint))
  (match (get-reminder reminder-id)
    reminder-data
    (and 
      (not (get is-executed reminder-data))
      (not (get is-cancelled reminder-data))
    )
    false
  )
)

;; Private functions
(define-private (add-to-user-reminders (user principal) (reminder-id uint))
  (let (
    (current-data (get-user-reminders user))
    (current-ids (get reminder-ids current-data))
    (current-count (get total-reminders current-data))
    (new-ids (unwrap! (as-max-len? (append current-ids reminder-id) u100) ERR_INVALID_INPUT))
  )
    (begin
      (map-set user-reminders 
        { user: user }
        {
          reminder-ids: new-ids,
          total-reminders: (+ current-count u1)
        }
      )
      (ok true)
    )
  )
)

(define-private (validate-and-sanitize-inputs 
  (title (string-ascii 100)) 
  (description (string-ascii 500)) 
  (reminder-time uint)
)
  (begin
    (asserts! (is-valid-title title) ERR_INVALID_INPUT)
    (asserts! (is-valid-description description) ERR_INVALID_INPUT)
    (asserts! (is-valid-time reminder-time) ERR_INVALID_TIME)
    (ok true)
  )
)

;; Public functions
(define-public (create-reminder 
  (title (string-ascii 100)) 
  (description (string-ascii 500)) 
  (reminder-time uint)
)
  (let (
    (reminder-id (var-get next-reminder-id))
    (current-fee (var-get service-fee))
  )
    ;; Validate all inputs first
    (try! (validate-and-sanitize-inputs title description reminder-time))
    
    ;; Transfer fee to contract
    (try! (stx-transfer? current-fee tx-sender (as-contract tx-sender)))
    
    ;; Create reminder
    (map-set reminders
      { reminder-id: reminder-id }
      {
        creator: tx-sender,
        title: title,
        description: description,
        reminder-time: reminder-time,
        created-at: block-height,
        is-executed: false,
        is-cancelled: false,
        fee-paid: current-fee,
        notification-count: u0
      }
    )
    
    ;; Add to user reminders
    (try! (add-to-user-reminders tx-sender reminder-id))
    
    ;; Update contract state
    (var-set next-reminder-id (+ reminder-id u1))
    (var-set contract-balance (+ (var-get contract-balance) current-fee))
    
    (ok reminder-id)
  )
)

(define-public (execute-reminder (reminder-id uint))
  (let (
    (reminder-data (unwrap! (get-reminder reminder-id) ERR_REMINDER_NOT_FOUND))
  )
    (asserts! (is-reminder-due reminder-id) ERR_INVALID_TIME)
    (asserts! (not (get is-executed reminder-data)) ERR_REMINDER_ALREADY_EXECUTED)
    
    ;; Mark as executed
    (map-set reminders
      { reminder-id: reminder-id }
      (merge reminder-data { 
        is-executed: true,
        notification-count: (+ (get notification-count reminder-data) u1)
      })
    )
    
    ;; Log notification
    (map-set reminder-notifications
      { reminder-id: reminder-id, notification-id: (get notification-count reminder-data) }
      { sent-at: block-height, status: "executed" }
    )
    
    (ok true)
  )
)

(define-public (cancel-reminder (reminder-id uint))
  (let (
    (reminder-data (unwrap! (get-reminder reminder-id) ERR_REMINDER_NOT_FOUND))
    (refund-amount (/ (get fee-paid reminder-data) u2))
  )
    (asserts! (is-eq tx-sender (get creator reminder-data)) ERR_UNAUTHORIZED)
    (asserts! (not (get is-executed reminder-data)) ERR_REMINDER_ALREADY_EXECUTED)
    (asserts! (not (get is-cancelled reminder-data)) ERR_REMINDER_ALREADY_EXECUTED)
    
    ;; Mark as cancelled
    (map-set reminders
      { reminder-id: reminder-id }
      (merge reminder-data { is-cancelled: true })
    )
    
    ;; Process refund
    (try! (as-contract (stx-transfer? refund-amount tx-sender (get creator reminder-data))))
    (var-set contract-balance (- (var-get contract-balance) refund-amount))
    
    (ok true)
  )
)

(define-public (update-service-fee (new-fee uint))
  (begin
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
    (asserts! (is-valid-fee new-fee) ERR_INVALID_INPUT)
    (var-set service-fee new-fee)
    (ok true)
  )
)

(define-public (withdraw-funds (amount uint))
  (begin
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
    (asserts! (<= amount (var-get contract-balance)) ERR_INSUFFICIENT_PAYMENT)
    (asserts! (> amount u0) ERR_INVALID_INPUT)
    
    (try! (as-contract (stx-transfer? amount tx-sender CONTRACT_OWNER)))
    (var-set contract-balance (- (var-get contract-balance) amount))
    
    (ok true)
  )
)

(define-public (snooze-reminder (reminder-id uint) (additional-blocks uint))
  (let (
    (reminder-data (unwrap! (get-reminder reminder-id) ERR_REMINDER_NOT_FOUND))
    (new-time (+ (get reminder-time reminder-data) additional-blocks))
  )
    (asserts! (is-eq tx-sender (get creator reminder-data)) ERR_UNAUTHORIZED)
    (asserts! (not (get is-executed reminder-data)) ERR_REMINDER_ALREADY_EXECUTED)
    (asserts! (not (get is-cancelled reminder-data)) ERR_REMINDER_ALREADY_EXECUTED)
    (asserts! (> additional-blocks u0) ERR_INVALID_INPUT)
    (asserts! (<= new-time (+ block-height MAX_REMINDER_TIME)) ERR_INVALID_TIME)
    
    ;; Update reminder time
    (map-set reminders
      { reminder-id: reminder-id }
      (merge reminder-data { reminder-time: new-time })
    )
    
    (ok true)
  )
)

;; Emergency functions
(define-public (emergency-pause)
  (begin
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
    (ok true)
  )
)