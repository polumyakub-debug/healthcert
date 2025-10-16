;; title: health-credential-registry
;; version:
;; summary:
;; description:
;; HealthCert - Health Worker Credential Registry
;; A comprehensive credential management system for health workers

;; Constants for error handling
(define-constant ERR-WORKER-ALREADY-REGISTERED (err u100))
(define-constant ERR-CREDENTIAL-ALREADY-EXISTS (err u101))
(define-constant ERR-UNAUTHORIZED-ISSUER (err u102))
(define-constant ERR-INVALID-CREDENTIAL-ID (err u103))
(define-constant ERR-CREDENTIAL-NOT-FOUND (err u104))
(define-constant ERR-AUTHORITY-NOT-FOUND (err u105))
(define-constant ERR-AUTHORITY-NOT-AUTHORIZED (err u106))
(define-constant ERR-INVALID-EXPIRATION-DATE (err u107))
(define-constant ERR-CREDENTIAL-EXPIRED (err u108))
(define-constant ERR-INVALID-STATUS-TRANSITION (err u109))
(define-constant ERR-INVALID-WORKER (err u110))

;; Status constants
(define-constant STATUS-ACTIVE "active")
(define-constant STATUS-SUSPENDED "suspended")
(define-constant STATUS-REVOKED "revoked")
(define-constant STATUS-EXPIRED "expired")

;; Contract owner and management
(define-data-var contract-owner principal tx-sender)
(define-data-var credential-counter uint u0)
(define-data-var total-registered-workers uint u0)

;; Data structures

;; Health Worker Profile Structure
(define-map health-workers
  { worker: principal }
  {
    name: (string-ascii 100),
    specialty: (string-ascii 50),
    license-number: (string-ascii 50),
    registered-at: uint,
    status: (string-ascii 20),
    total-credentials: uint
  }
)

;; Credential Structure
(define-map credentials
  { credential-id: uint }
  {
    worker: principal,
    name: (string-ascii 100),
    specialty: (string-ascii 50),
    license-number: (string-ascii 50),
    issued-at: uint,
    expires-at: uint,
    status: (string-ascii 20),
    issuing-authority: principal
  }
)

;; Worker to Credentials mapping
(define-map worker-credentials
  { worker: principal, credential-index: uint }
  { credential-id: uint }
)

;; Authorized authorities for issuing credentials
(define-map authorized-authorities
  { authority: principal }
  {
    name: (string-ascii 100),
    country: (string-ascii 50),
    authorized: bool,
    registered-at: uint,
    credentials-issued: uint
  }
)

;; Helper Functions

;; Check if caller is contract owner
(define-private (is-contract-owner)
  (is-eq tx-sender (var-get contract-owner))
)

;; Check if authority is authorized
(define-private (is-authorized-authority (authority principal))
  (match (map-get? authorized-authorities { authority: authority })
    auth-info (get authorized auth-info)
    false
  )
)

;; Check if credential is valid (active and not expired)
(define-private (is-credential-currently-valid (credential-id uint))
  (match (map-get? credentials { credential-id: credential-id })
    credential-info
      (and
        (is-eq (get status credential-info) STATUS-ACTIVE)
        (> (get expires-at credential-info) burn-block-height)
      )
    false
  )
)

;; Get next credential ID
(define-private (get-next-credential-id)
  (begin
    (var-set credential-counter (+ (var-get credential-counter) u1))
    (var-get credential-counter)
  )
)

;; Public Functions

;; Register a health worker
(define-public (register-health-worker
    (name (string-ascii 100))
    (specialty (string-ascii 50))
    (license-number (string-ascii 50))
  )
  (let
    (
      (worker tx-sender)
    )
    ;; Check if worker is already registered
    (asserts! (is-none (map-get? health-workers { worker: worker }))
              ERR-WORKER-ALREADY-REGISTERED)
    
    ;; Register the worker
    (map-set health-workers
      { worker: worker }
      {
        name: name,
        specialty: specialty,
        license-number: license-number,
        registered-at: burn-block-height,
        status: STATUS-ACTIVE,
        total-credentials: u0
      }
    )
    
    ;; Update total registered workers
    (var-set total-registered-workers (+ (var-get total-registered-workers) u1))
    
    (ok worker)
  )
)

;; Register an authority (only contract owner)
(define-public (register-authority
    (authority principal)
    (name (string-ascii 100))
    (country (string-ascii 50))
  )
  (begin
    ;; Only contract owner can register authorities
    (asserts! (is-contract-owner) ERR-UNAUTHORIZED-ISSUER)
    
    ;; Register the authority
    (map-set authorized-authorities
      { authority: authority }
      {
        name: name,
        country: country,
        authorized: true,
        registered-at: burn-block-height,
        credentials-issued: u0
      }
    )
    
    (ok authority)
  )
)

;; Issue a credential to a health worker
(define-public (issue-credential
    (worker principal)
    (specialty (string-ascii 50))
    (validity-period uint)
  )
  (let
    (
      (issuer tx-sender)
      (credential-id (get-next-credential-id))
    (expires-at (+ burn-block-height validity-period))
    )
    ;; Check if issuer is authorized
    (asserts! (is-authorized-authority issuer) ERR-UNAUTHORIZED-ISSUER)
    
    ;; Check if worker is registered
    (asserts! (is-some (map-get? health-workers { worker: worker }))
              ERR-INVALID-WORKER)
    
    ;; Check validity period is reasonable (not zero, not too long)
    (asserts! (and (> validity-period u0) (< validity-period u525600)) ;; Max ~1 year in blocks
              ERR-INVALID-EXPIRATION-DATE)
    
    ;; Get worker info
    (match (map-get? health-workers { worker: worker })
      worker-info
        (begin
          ;; Create the credential
          (map-set credentials
            { credential-id: credential-id }
            {
              worker: worker,
              name: (get name worker-info),
              specialty: specialty,
              license-number: (get license-number worker-info),
              issued-at: burn-block-height,
              expires-at: expires-at,
              status: STATUS-ACTIVE,
              issuing-authority: issuer
            }
          )
          
          ;; Update worker's credential count
          (map-set health-workers
            { worker: worker }
            (merge worker-info { total-credentials: (+ (get total-credentials worker-info) u1) })
          )
          
          ;; Map credential to worker
          (map-set worker-credentials
            { worker: worker, credential-index: (get total-credentials worker-info) }
            { credential-id: credential-id }
          )
          
          ;; Update authority's issued count
          (match (map-get? authorized-authorities { authority: issuer })
            auth-info
              (map-set authorized-authorities
                { authority: issuer }
                (merge auth-info { credentials-issued: (+ (get credentials-issued auth-info) u1) })
              )
            false
          )
          
          (ok credential-id)
        )
      ERR-INVALID-WORKER
    )
  )
)

;; Update credential status (only issuing authority or contract owner)
(define-public (update-credential-status
    (credential-id uint)
    (new-status (string-ascii 20))
  )
  (let
    (
      (caller tx-sender)
    )
    ;; Verify credential exists
    (match (map-get? credentials { credential-id: credential-id })
      credential-info
        (begin
          ;; Check if caller is authorized (issuer or contract owner)
          (asserts! (or
                     (is-eq caller (get issuing-authority credential-info))
                     (is-contract-owner)
                   )
                   ERR-UNAUTHORIZED-ISSUER)
          
          ;; Validate status transition
          (asserts! (or
                     (is-eq new-status STATUS-ACTIVE)
                     (is-eq new-status STATUS-SUSPENDED)
                     (is-eq new-status STATUS-REVOKED)
                     (is-eq new-status STATUS-EXPIRED)
                   )
                   ERR-INVALID-STATUS-TRANSITION)
          
          ;; Update credential status
          (map-set credentials
            { credential-id: credential-id }
            (merge credential-info { status: new-status })
          )
          
          (ok credential-id)
        )
      ERR-CREDENTIAL-NOT-FOUND
    )
  )
)

;; Renew a credential (extend expiration)
(define-public (renew-credential
    (credential-id uint)
    (additional-validity uint)
  )
  (let
    (
      (caller tx-sender)
    )
    ;; Verify credential exists
    (match (map-get? credentials { credential-id: credential-id })
      credential-info
        (begin
          ;; Check if caller is authorized (issuer or contract owner)
          (asserts! (or
                     (is-eq caller (get issuing-authority credential-info))
                     (is-contract-owner)
                   )
                   ERR-UNAUTHORIZED-ISSUER)
          
          ;; Check validity period is reasonable
          (asserts! (and (> additional-validity u0) (< additional-validity u525600))
                   ERR-INVALID-EXPIRATION-DATE)
          
          ;; Update expiration date
          (map-set credentials
            { credential-id: credential-id }
            (merge credential-info {
              expires-at: (+ (get expires-at credential-info) additional-validity),
              status: STATUS-ACTIVE
            })
          )
          
          (ok credential-id)
        )
      ERR-CREDENTIAL-NOT-FOUND
    )
  )
)

;; Verify a worker's current credential status
(define-public (verify-credential (worker principal))
  (match (map-get? health-workers { worker: worker })
    worker-info
      (ok {
        worker: worker,
        name: (get name worker-info),
        specialty: (get specialty worker-info),
        status: (get status worker-info),
        total-credentials: (get total-credentials worker-info)
      })
    ERR-INVALID-WORKER
  )
)

;; Read-only Functions

;; Get credential details by ID
(define-read-only (get-credential (credential-id uint))
  (map-get? credentials { credential-id: credential-id })
)

;; Check if credential is currently valid
(define-read-only (is-credential-valid (credential-id uint))
  (is-credential-currently-valid credential-id)
)

;; Get health worker profile
(define-read-only (get-worker-profile (worker principal))
  (map-get? health-workers { worker: worker })
)

;; Get worker's credential by index
(define-read-only (get-worker-credential-by-index (worker principal) (index uint))
  (match (map-get? worker-credentials { worker: worker, credential-index: index })
    cred-mapping
      (map-get? credentials { credential-id: (get credential-id cred-mapping) })
    none
  )
)

;; Count active credentials in the system
(define-read-only (count-active-credentials)
  (var-get credential-counter)
)

;; Get total registered workers
(define-read-only (get-total-registered-workers)
  (var-get total-registered-workers)
)

;; Get authority information
(define-read-only (get-authority-info (authority principal))
  (map-get? authorized-authorities { authority: authority })
)

;; Check if authority is authorized
(define-read-only (is-authority-authorized (authority principal))
  (is-authorized-authority authority)
)

;; Get contract owner
(define-read-only (get-contract-owner)
  (var-get contract-owner)
)

;; Administrative Functions

;; Transfer contract ownership (only current owner)
(define-public (transfer-ownership (new-owner principal))
  (begin
    (asserts! (is-contract-owner) ERR-UNAUTHORIZED-ISSUER)
    (var-set contract-owner new-owner)
    (ok new-owner)
  )
)

;; Revoke authority authorization (only contract owner)
(define-public (revoke-authority (authority principal))
  (begin
    (asserts! (is-contract-owner) ERR-UNAUTHORIZED-ISSUER)
    
    (match (map-get? authorized-authorities { authority: authority })
      auth-info
        (begin
          (map-set authorized-authorities
            { authority: authority }
            (merge auth-info { authorized: false })
          )
          (ok authority)
        )
      ERR-AUTHORITY-NOT-FOUND
    )
  )
)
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

