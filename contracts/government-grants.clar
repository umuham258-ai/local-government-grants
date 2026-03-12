;; Local Government Grants Management System
;; A transparent system for managing state and municipal grant programs

;; Constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-NOT-AUTHORIZED (err u100))
(define-constant ERR-INVALID-PROGRAM (err u101))
(define-constant ERR-INVALID-APPLICATION (err u102))
(define-constant ERR-INSUFFICIENT-FUNDS (err u103))
(define-constant ERR-PROGRAM-CLOSED (err u104))
(define-constant ERR-ALREADY-EXISTS (err u105))
(define-constant ERR-NOT-FOUND (err u106))
(define-constant ERR-ALREADY-PROCESSED (err u107))
(define-constant ERR-INVALID-AMOUNT (err u108))
(define-constant ERR-APPLICATION-NOT-APPROVED (err u109))
(define-constant ERR-ALREADY-DISBURSED (err u110))
(define-constant ERR-RECIPIENT-NOT-VERIFIED (err u111))

;; Data Variables
(define-data-var program-counter uint u0)
(define-data-var application-counter uint u0)
(define-data-var disbursement-counter uint u0)

;; Data Maps

;; Grant Programs
(define-map grant-programs
  uint
  {
    name: (string-ascii 100),
    description: (string-ascii 500),
    total-budget: uint,
    remaining-budget: uint,
    max-award-amount: uint,
    min-award-amount: uint,
    start-block: uint,
    end-block: uint,
    is-active: bool,
    created-by: principal,
    created-at: uint
  }
)

;; Grant Applications
(define-map grant-applications
  uint
  {
    program-id: uint,
    applicant: principal,
    requested-amount: uint,
    justification: (string-ascii 500),
    status: (string-ascii 20),
    submitted-at: uint,
    reviewed-at: uint,
    reviewed-by: (optional principal),
    rejection-reason: (optional (string-ascii 200))
  }
)

;; Disbursements
(define-map disbursements
  uint
  {
    application-id: uint,
    program-id: uint,
    recipient: principal,
    amount: uint,
    disbursed-at: uint,
    disbursed-by: principal,
    transaction-memo: (string-ascii 200)
  }
)

;; Verified Recipients
(define-map verified-recipients
  principal
  {
    is-verified: bool,
    verified-at: uint,
    verified-by: principal,
    recipient-type: (string-ascii 50)
  }
)

;; Program Managers (authorized personnel)
(define-map program-managers
  principal
  bool
)

;; Application tracking per recipient per program
(define-map recipient-applications
  { program-id: uint, applicant: principal }
  uint
)

;; Disbursement tracking per application
(define-map application-disbursements
  uint
  bool
)

;; Private Functions

(define-private (is-contract-owner)
  (is-eq tx-sender CONTRACT-OWNER)
)

(define-private (is-program-manager)
  (default-to false (map-get? program-managers tx-sender))
)

(define-private (is-authorized)
  (or (is-contract-owner) (is-program-manager))
)

;; Public Functions

;; Administrative Functions

(define-public (add-program-manager (manager principal))
  (begin
    (asserts! (is-contract-owner) ERR-NOT-AUTHORIZED)
    (ok (map-set program-managers manager true))
  )
)

(define-public (remove-program-manager (manager principal))
  (begin
    (asserts! (is-contract-owner) ERR-NOT-AUTHORIZED)
    (ok (map-delete program-managers manager))
  )
)

(define-public (verify-recipient (recipient principal) (recipient-type (string-ascii 50)))
  (begin
    (asserts! (is-authorized) ERR-NOT-AUTHORIZED)
    (ok (map-set verified-recipients
      recipient
      {
        is-verified: true,
        verified-at: stacks-block-height,
        verified-by: tx-sender,
        recipient-type: recipient-type
      }
    ))
  )
)

(define-public (revoke-recipient-verification (recipient principal))
  (begin
    (asserts! (is-authorized) ERR-NOT-AUTHORIZED)
    (ok (map-delete verified-recipients recipient))
  )
)

;; Grant Program Management

(define-public (create-grant-program
    (name (string-ascii 100))
    (description (string-ascii 500))
    (total-budget uint)
    (max-award-amount uint)
    (min-award-amount uint)
    (start-block uint)
    (end-block uint)
  )
  (let
    (
      (program-id (+ (var-get program-counter) u1))
    )
    (asserts! (is-authorized) ERR-NOT-AUTHORIZED)
    (asserts! (> total-budget u0) ERR-INVALID-AMOUNT)
    (asserts! (<= max-award-amount total-budget) ERR-INVALID-AMOUNT)
    (asserts! (<= min-award-amount max-award-amount) ERR-INVALID-AMOUNT)
    (asserts! (< start-block end-block) ERR-INVALID-PROGRAM)
    
    (map-set grant-programs
      program-id
      {
        name: name,
        description: description,
        total-budget: total-budget,
        remaining-budget: total-budget,
        max-award-amount: max-award-amount,
        min-award-amount: min-award-amount,
        start-block: start-block,
        end-block: end-block,
        is-active: true,
        created-by: tx-sender,
        created-at: stacks-block-height
      }
    )
    
    (var-set program-counter program-id)
    (ok program-id)
  )
)

(define-public (update-program-status (program-id uint) (is-active bool))
  (let
    (
      (program (unwrap! (map-get? grant-programs program-id) ERR-INVALID-PROGRAM))
    )
    (asserts! (is-authorized) ERR-NOT-AUTHORIZED)
    
    (ok (map-set grant-programs
      program-id
      (merge program { is-active: is-active })
    ))
  )
)

(define-public (increase-program-budget (program-id uint) (additional-funds uint))
  (let
    (
      (program (unwrap! (map-get? grant-programs program-id) ERR-INVALID-PROGRAM))
    )
    (asserts! (is-authorized) ERR-NOT-AUTHORIZED)
    (asserts! (> additional-funds u0) ERR-INVALID-AMOUNT)
    
    (ok (map-set grant-programs
      program-id
      (merge program {
        total-budget: (+ (get total-budget program) additional-funds),
        remaining-budget: (+ (get remaining-budget program) additional-funds)
      })
    ))
  )
)

;; Application Management

(define-public (submit-application
    (program-id uint)
    (requested-amount uint)
    (justification (string-ascii 500))
  )
  (let
    (
      (program (unwrap! (map-get? grant-programs program-id) ERR-INVALID-PROGRAM))
      (application-id (+ (var-get application-counter) u1))
      (recipient-info (map-get? verified-recipients tx-sender))
      (existing-application (map-get? recipient-applications { program-id: program-id, applicant: tx-sender }))
    )
    ;; Verify recipient is authorized
    (asserts! (is-some recipient-info) ERR-RECIPIENT-NOT-VERIFIED)
    (asserts! (get is-verified (unwrap-panic recipient-info)) ERR-RECIPIENT-NOT-VERIFIED)
    
    ;; Verify program is valid and active
    (asserts! (get is-active program) ERR-PROGRAM-CLOSED)
    (asserts! (>= stacks-block-height (get start-block program)) ERR-PROGRAM-CLOSED)
    (asserts! (<= stacks-block-height (get end-block program)) ERR-PROGRAM-CLOSED)
    
    ;; Verify amount is within bounds
    (asserts! (>= requested-amount (get min-award-amount program)) ERR-INVALID-AMOUNT)
    (asserts! (<= requested-amount (get max-award-amount program)) ERR-INVALID-AMOUNT)
    (asserts! (<= requested-amount (get remaining-budget program)) ERR-INSUFFICIENT-FUNDS)
    
    ;; Check if already applied
    (asserts! (is-none existing-application) ERR-ALREADY-EXISTS)
    
    ;; Create application
    (map-set grant-applications
      application-id
      {
        program-id: program-id,
        applicant: tx-sender,
        requested-amount: requested-amount,
        justification: justification,
        status: "pending",
        submitted-at: stacks-block-height,
        reviewed-at: u0,
        reviewed-by: none,
        rejection-reason: none
      }
    )
    
    ;; Track application for this recipient-program pair
    (map-set recipient-applications
      { program-id: program-id, applicant: tx-sender }
      application-id
    )
    
    (var-set application-counter application-id)
    (ok application-id)
  )
)

(define-public (approve-application (application-id uint))
  (let
    (
      (application (unwrap! (map-get? grant-applications application-id) ERR-INVALID-APPLICATION))
      (program (unwrap! (map-get? grant-programs (get program-id application)) ERR-INVALID-PROGRAM))
    )
    (asserts! (is-authorized) ERR-NOT-AUTHORIZED)
    (asserts! (is-eq (get status application) "pending") ERR-ALREADY-PROCESSED)
    (asserts! (<= (get requested-amount application) (get remaining-budget program)) ERR-INSUFFICIENT-FUNDS)
    
    ;; Update application status
    (map-set grant-applications
      application-id
      (merge application {
        status: "approved",
        reviewed-at: stacks-block-height,
        reviewed-by: (some tx-sender)
      })
    )
    
    (ok true)
  )
)

(define-public (reject-application (application-id uint) (reason (string-ascii 200)))
  (let
    (
      (application (unwrap! (map-get? grant-applications application-id) ERR-INVALID-APPLICATION))
    )
    (asserts! (is-authorized) ERR-NOT-AUTHORIZED)
    (asserts! (is-eq (get status application) "pending") ERR-ALREADY-PROCESSED)
    
    ;; Update application status
    (map-set grant-applications
      application-id
      (merge application {
        status: "rejected",
        reviewed-at: stacks-block-height,
        reviewed-by: (some tx-sender),
        rejection-reason: (some reason)
      })
    )
    
    (ok true)
  )
)

;; Disbursement Management

(define-public (disburse-grant (application-id uint) (memo (string-ascii 200)))
  (let
    (
      (application (unwrap! (map-get? grant-applications application-id) ERR-INVALID-APPLICATION))
      (program (unwrap! (map-get? grant-programs (get program-id application)) ERR-INVALID-PROGRAM))
      (disbursement-id (+ (var-get disbursement-counter) u1))
      (already-disbursed (default-to false (map-get? application-disbursements application-id)))
    )
    (asserts! (is-authorized) ERR-NOT-AUTHORIZED)
    (asserts! (is-eq (get status application) "approved") ERR-APPLICATION-NOT-APPROVED)
    (asserts! (not already-disbursed) ERR-ALREADY-DISBURSED)
    (asserts! (<= (get requested-amount application) (get remaining-budget program)) ERR-INSUFFICIENT-FUNDS)
    
    ;; Record disbursement
    (map-set disbursements
      disbursement-id
      {
        application-id: application-id,
        program-id: (get program-id application),
        recipient: (get applicant application),
        amount: (get requested-amount application),
        disbursed-at: stacks-block-height,
        disbursed-by: tx-sender,
        transaction-memo: memo
      }
    )
    
    ;; Update program budget
    (map-set grant-programs
      (get program-id application)
      (merge program {
        remaining-budget: (- (get remaining-budget program) (get requested-amount application))
      })
    )
    
    ;; Mark application as disbursed
    (map-set application-disbursements application-id true)
    
    ;; Update application status
    (map-set grant-applications
      application-id
      (merge application { status: "disbursed" })
    )
    
    (var-set disbursement-counter disbursement-id)
    (ok disbursement-id)
  )
)

;; Read-only Functions

(define-read-only (get-program (program-id uint))
  (map-get? grant-programs program-id)
)

(define-read-only (get-application (application-id uint))
  (map-get? grant-applications application-id)
)

(define-read-only (get-disbursement (disbursement-id uint))
  (map-get? disbursements disbursement-id)
)

(define-read-only (get-recipient-verification (recipient principal))
  (map-get? verified-recipients recipient)
)

(define-read-only (is-manager (address principal))
  (default-to false (map-get? program-managers address))
)

(define-read-only (get-program-count)
  (var-get program-counter)
)

(define-read-only (get-application-count)
  (var-get application-counter)
)

(define-read-only (get-disbursement-count)
  (var-get disbursement-counter)
)

(define-read-only (get-recipient-application (program-id uint) (applicant principal))
  (map-get? recipient-applications { program-id: program-id, applicant: applicant })
)

(define-read-only (is-application-disbursed (application-id uint))
  (default-to false (map-get? application-disbursements application-id))
)

(define-read-only (get-contract-owner)
  CONTRACT-OWNER
)

;; title: government-grants
;; version:
;; summary:
;; description:

;; traits
;;

;; token definitions
;;

;; constants
;;

;; data vars
;;

;; data maps
;;

;; public functions
;;

;; read only functions
;;

;; private functions
;;

