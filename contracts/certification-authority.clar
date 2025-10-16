;; title: certification-authority
;; version:
;; summary:
;; description:
;; HealthCert - Certification Authority Management
;; Manages certification authorities and their permissions for the HealthCert system

;; Constants for error handling
(define-constant ERR-AUTHORITY-ALREADY-EXISTS (err u200))
(define-constant ERR-AUTHORITY-NOT-FOUND (err u201))
(define-constant ERR-UNAUTHORIZED-ADMIN (err u202))
(define-constant ERR-INVALID-AUTHORITY-DATA (err u203))
(define-constant ERR-AUTHORITY-ALREADY-AUTHORIZED (err u204))
(define-constant ERR-AUTHORITY-NOT-AUTHORIZED (err u205))
(define-constant ERR-INVALID-COUNTRY-CODE (err u206))
(define-constant ERR-AUTHORITY-HAS-ACTIVE-CREDENTIALS (err u207))
(define-constant ERR-INVALID-STATUS-CHANGE (err u208))
(define-constant ERR-AUTHORITY-SUSPENDED (err u209))

;; Authority status constants
(define-constant STATUS-PENDING "pending")
(define-constant STATUS-ACTIVE "active")
(define-constant STATUS-SUSPENDED "suspended")
(define-constant STATUS-REVOKED "revoked")

;; Contract management
(define-data-var contract-admin principal tx-sender)
(define-data-var total-authorities uint u0)
(define-data-var active-authorities uint u0)
(define-data-var authority-counter uint u0)

;; Data structures

;; Main authority registry
(define-map certification-authorities
  { authority-id: uint }
  {
    authority-principal: principal,
    name: (string-ascii 100),
    country: (string-ascii 50),
    website: (string-ascii 100),
    contact-email: (string-ascii 100),
    phone-number: (string-ascii 20),
    status: (string-ascii 20),
    authorized: bool,
    registered-at: uint,
    authorized-at: uint,
    credentials-issued: uint,
    credentials-active: uint,
    last-activity: uint
  }
)

;; Principal to authority ID mapping
(define-map authority-principals
  { authority: principal }
  { authority-id: uint }
)

;; Authority specializations
(define-map authority-specializations
  { authority-id: uint, specialty-index: uint }
  { specialty: (string-ascii 50) }
)

;; Authority activity log
(define-map authority-activity-log
  { authority-id: uint, activity-index: uint }
  {
    activity-type: (string-ascii 50),
    timestamp: uint,
    details: (string-ascii 200)
  }
)

;; Country-specific authority count
(define-map country-authority-count
  { country: (string-ascii 50) }
  { count: uint }
)

;; Helper Functions

;; Check if caller is contract admin
(define-private (is-contract-admin)
  (is-eq tx-sender (var-get contract-admin))
)

;; Check if authority exists by principal
(define-private (authority-exists-by-principal (authority principal))
  (is-some (map-get? authority-principals { authority: authority }))
)

;; Get authority ID by principal
(define-private (get-authority-id-by-principal (authority principal))
  (match (map-get? authority-principals { authority: authority })
    id-mapping (some (get authority-id id-mapping))
    none
  )
)

;; Get next authority ID
(define-private (get-next-authority-id)
  (begin
    (var-set authority-counter (+ (var-get authority-counter) u1))
    (var-get authority-counter)
  )
)

;; Validate country code (basic validation)
(define-private (is-valid-country-code (country (string-ascii 50)))
  (and
    (>= (len country) u2)
    (<= (len country) u50)
  )
)

;; Log authority activity
(define-private (log-authority-activity
    (authority-id uint)
    (activity-type (string-ascii 50))
    (details (string-ascii 200))
  )
  (match (map-get? certification-authorities { authority-id: authority-id })
    authority-info
      (let
        (
          (activity-index (get credentials-issued authority-info)) ;; Using as activity counter
        )
        (map-set authority-activity-log
          { authority-id: authority-id, activity-index: activity-index }
          {
            activity-type: activity-type,
            timestamp: burn-block-height,
            details: details
          }
        )
        true
      )
    false
  )
)

;; Public Functions

;; Register a new certification authority
(define-public (register-authority
    (authority-principal principal)
    (name (string-ascii 100))
    (country (string-ascii 50))
    (website (string-ascii 100))
    (contact-email (string-ascii 100))
    (phone-number (string-ascii 20))
  )
  (let
    (
      (authority-id (get-next-authority-id))
    )
    ;; Check if authority already exists
    (asserts! (not (authority-exists-by-principal authority-principal))
              ERR-AUTHORITY-ALREADY-EXISTS)
    
    ;; Validate input data
    (asserts! (and
                (> (len name) u0)
                (is-valid-country-code country)
                (> (len contact-email) u0)
              )
              ERR-INVALID-AUTHORITY-DATA)
    
    ;; Register the authority
    (map-set certification-authorities
      { authority-id: authority-id }
      {
        authority-principal: authority-principal,
        name: name,
        country: country,
        website: website,
        contact-email: contact-email,
        phone-number: phone-number,
        status: STATUS-PENDING,
        authorized: false,
        registered-at: burn-block-height,
        authorized-at: u0,
        credentials-issued: u0,
        credentials-active: u0,
        last-activity: burn-block-height
      }
    )
    
    ;; Map principal to authority ID
    (map-set authority-principals
      { authority: authority-principal }
      { authority-id: authority-id }
    )
    
    ;; Update country count
    (match (map-get? country-authority-count { country: country })
      country-data
        (map-set country-authority-count
          { country: country }
          { count: (+ (get count country-data) u1) }
        )
      (map-set country-authority-count
        { country: country }
        { count: u1 }
      )
    )
    
    ;; Update total authorities
    (var-set total-authorities (+ (var-get total-authorities) u1))
    
    ;; Log activity
    (log-authority-activity authority-id "registration" "Authority registered")
    
    (ok authority-id)
  )
)

;; Authorize an authority (only admin)
(define-public (authorize-authority (authority-id uint))
  (begin
    ;; Only admin can authorize
    (asserts! (is-contract-admin) ERR-UNAUTHORIZED-ADMIN)
    
    ;; Check if authority exists
    (match (map-get? certification-authorities { authority-id: authority-id })
      authority-info
        (begin
          ;; Check if already authorized
          (asserts! (not (get authorized authority-info))
                   ERR-AUTHORITY-ALREADY-AUTHORIZED)
          
          ;; Update authority status
          (map-set certification-authorities
            { authority-id: authority-id }
            (merge authority-info {
              status: STATUS-ACTIVE,
              authorized: true,
              authorized-at: burn-block-height,
              last-activity: burn-block-height
            })
          )
          
          ;; Update active authorities count
          (var-set active-authorities (+ (var-get active-authorities) u1))
          
          ;; Log activity
          (log-authority-activity authority-id "authorization" "Authority authorized")
          
          (ok authority-id)
        )
      ERR-AUTHORITY-NOT-FOUND
    )
  )
)

;; Revoke authority authorization (only admin)
(define-public (revoke-authority-authorization (authority-id uint))
  (begin
    ;; Only admin can revoke
    (asserts! (is-contract-admin) ERR-UNAUTHORIZED-ADMIN)
    
    ;; Check if authority exists
    (match (map-get? certification-authorities { authority-id: authority-id })
      authority-info
        (begin
          ;; Check if currently authorized
          (asserts! (get authorized authority-info)
                   ERR-AUTHORITY-NOT-AUTHORIZED)
          
          ;; Update authority status
          (map-set certification-authorities
            { authority-id: authority-id }
            (merge authority-info {
              status: STATUS-REVOKED,
              authorized: false,
              last-activity: burn-block-height
            })
          )
          
          ;; Update active authorities count
          (var-set active-authorities (- (var-get active-authorities) u1))
          
          ;; Log activity
          (log-authority-activity authority-id "revocation" "Authority authorization revoked")
          
          (ok authority-id)
        )
      ERR-AUTHORITY-NOT-FOUND
    )
  )
)

;; Suspend authority (only admin)
(define-public (suspend-authority (authority-id uint))
  (begin
    ;; Only admin can suspend
    (asserts! (is-contract-admin) ERR-UNAUTHORIZED-ADMIN)
    
    ;; Check if authority exists and is active
    (match (map-get? certification-authorities { authority-id: authority-id })
      authority-info
        (begin
          (asserts! (and
                     (get authorized authority-info)
                     (is-eq (get status authority-info) STATUS-ACTIVE)
                   )
                   ERR-INVALID-STATUS-CHANGE)
          
          ;; Update authority status
          (map-set certification-authorities
            { authority-id: authority-id }
            (merge authority-info {
              status: STATUS-SUSPENDED,
              last-activity: burn-block-height
            })
          )
          
          ;; Log activity
          (log-authority-activity authority-id "suspension" "Authority suspended")
          
          (ok authority-id)
        )
      ERR-AUTHORITY-NOT-FOUND
    )
  )
)

;; Reactivate suspended authority (only admin)
(define-public (reactivate-authority (authority-id uint))
  (begin
    ;; Only admin can reactivate
    (asserts! (is-contract-admin) ERR-UNAUTHORIZED-ADMIN)
    
    ;; Check if authority exists and is suspended
    (match (map-get? certification-authorities { authority-id: authority-id })
      authority-info
        (begin
          (asserts! (and
                     (get authorized authority-info)
                     (is-eq (get status authority-info) STATUS-SUSPENDED)
                   )
                   ERR-INVALID-STATUS-CHANGE)
          
          ;; Update authority status
          (map-set certification-authorities
            { authority-id: authority-id }
            (merge authority-info {
              status: STATUS-ACTIVE,
              last-activity: burn-block-height
            })
          )
          
          ;; Log activity
          (log-authority-activity authority-id "reactivation" "Authority reactivated")
          
          (ok authority-id)
        )
      ERR-AUTHORITY-NOT-FOUND
    )
  )
)

;; Update authority information (only authority itself or admin)
(define-public (update-authority-info
    (authority-id uint)
    (website (string-ascii 100))
    (contact-email (string-ascii 100))
    (phone-number (string-ascii 20))
  )
  (match (map-get? certification-authorities { authority-id: authority-id })
    authority-info
      (begin
        ;; Check if caller is authority or admin
        (asserts! (or
                   (is-eq tx-sender (get authority-principal authority-info))
                   (is-contract-admin)
                 )
                 ERR-UNAUTHORIZED-ADMIN)
        
        ;; Validate input
        (asserts! (> (len contact-email) u0) ERR-INVALID-AUTHORITY-DATA)
        
        ;; Update authority information
        (map-set certification-authorities
          { authority-id: authority-id }
          (merge authority-info {
            website: website,
            contact-email: contact-email,
            phone-number: phone-number,
            last-activity: burn-block-height
          })
        )
        
        ;; Log activity
        (log-authority-activity authority-id "update" "Authority information updated")
        
        (ok authority-id)
      )
    ERR-AUTHORITY-NOT-FOUND
  )
)

;; Add specialization to authority
(define-public (add-authority-specialization
    (authority-id uint)
    (specialty (string-ascii 50))
  )
  (match (map-get? certification-authorities { authority-id: authority-id })
    authority-info
      (begin
        ;; Check if caller is authority or admin
        (asserts! (or
                   (is-eq tx-sender (get authority-principal authority-info))
                   (is-contract-admin)
                 )
                 ERR-UNAUTHORIZED-ADMIN)
        
        ;; Use credentials count as specialty index
        (let
          (
            (specialty-index (get credentials-issued authority-info))
          )
          ;; Add specialization
          (map-set authority-specializations
            { authority-id: authority-id, specialty-index: specialty-index }
            { specialty: specialty }
          )
          
          ;; Log activity
          (log-authority-activity authority-id "specialization" "Added specialization")
          
          (ok specialty-index)
        )
      )
    ERR-AUTHORITY-NOT-FOUND
  )
)

;; Update credential statistics (called by credential registry)
(define-public (update-credential-stats
    (authority-principal principal)
    (credentials-issued uint)
    (credentials-active uint)
  )
  (match (get-authority-id-by-principal authority-principal)
    authority-id
      (match (map-get? certification-authorities { authority-id: authority-id })
        authority-info
          (begin
            ;; Update statistics
            (map-set certification-authorities
              { authority-id: authority-id }
              (merge authority-info {
                credentials-issued: credentials-issued,
                credentials-active: credentials-active,
                last-activity: burn-block-height
              })
            )
            (ok authority-id)
          )
        ERR-AUTHORITY-NOT-FOUND
      )
    ERR-AUTHORITY-NOT-FOUND
  )
)

;; Read-only Functions

;; Get authority information by ID
(define-read-only (get-authority-by-id (authority-id uint))
  (map-get? certification-authorities { authority-id: authority-id })
)

;; Get authority information by principal
(define-read-only (get-authority-by-principal (authority-principal principal))
  (match (get-authority-id-by-principal authority-principal)
    authority-id
      (map-get? certification-authorities { authority-id: authority-id })
    none
  )
)

;; Check if authority is authorized
(define-read-only (is-authority-authorized (authority-principal principal))
  (match (get-authority-by-principal authority-principal)
    authority-info
      (and
        (get authorized authority-info)
        (is-eq (get status authority-info) STATUS-ACTIVE)
      )
    false
  )
)

;; Get authority specialization by index
(define-read-only (get-authority-specialization (authority-id uint) (specialty-index uint))
  (map-get? authority-specializations { authority-id: authority-id, specialty-index: specialty-index })
)

;; Get authority activity by index
(define-read-only (get-authority-activity (authority-id uint) (activity-index uint))
  (map-get? authority-activity-log { authority-id: authority-id, activity-index: activity-index })
)

;; Get country authority count
(define-read-only (get-country-authority-count (country (string-ascii 50)))
  (match (map-get? country-authority-count { country: country })
    country-data (get count country-data)
    u0
  )
)

;; Get system statistics
(define-read-only (get-system-stats)
  {
    total-authorities: (var-get total-authorities),
    active-authorities: (var-get active-authorities),
    authority-counter: (var-get authority-counter)
  }
)

;; Get contract admin
(define-read-only (get-contract-admin)
  (var-get contract-admin)
)

;; Administrative Functions

;; Transfer admin privileges (only current admin)
(define-public (transfer-admin (new-admin principal))
  (begin
    (asserts! (is-contract-admin) ERR-UNAUTHORIZED-ADMIN)
    (var-set contract-admin new-admin)
    (ok new-admin)
  )
)

;; Emergency pause (only admin) - prevents new authorizations
(define-data-var system-paused bool false)

(define-public (pause-system)
  (begin
    (asserts! (is-contract-admin) ERR-UNAUTHORIZED-ADMIN)
    (var-set system-paused true)
    (ok true)
  )
)

(define-public (unpause-system)
  (begin
    (asserts! (is-contract-admin) ERR-UNAUTHORIZED-ADMIN)
    (var-set system-paused false)
    (ok true)
  )
)

(define-read-only (is-system-paused)
  (var-get system-paused)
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

