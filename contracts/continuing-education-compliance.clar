;; Healthcare Provider Continuing Education Compliance Contract
;; 
;; This contract manages healthcare provider continuing education requirements,
;; tracks credit hours, monitors compliance status, and provides automated alerts.
;;
;; Features:
;; - Provider registration and credential management
;; - Credit hour tracking and verification
;; - Automated compliance monitoring
;; - Expiration alerts and renewal notifications
;; - Comprehensive audit trail

;; Constants
(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_NOT_AUTHORIZED (err u100))
(define-constant ERR_PROVIDER_NOT_FOUND (err u101))
(define-constant ERR_INVALID_CREDITS (err u102))
(define-constant ERR_ALREADY_REGISTERED (err u103))
(define-constant ERR_INVALID_SPECIALTY (err u104))
(define-constant ERR_INVALID_DATE (err u105))
(define-constant ERR_INSUFFICIENT_CREDITS (err u106))
(define-constant ERR_INVALID_COURSE (err u107))
(define-constant ERR_DUPLICATE_COURSE (err u108))

;; Data Variables
(define-data-var next-provider-id uint u0)
(define-data-var next-course-id uint u0)
(define-data-var current-block-height uint u0)
(define-data-var compliance-period uint u52560) ;; Approximately 1 year in blocks

;; Data Maps

;; Provider registration data
(define-map providers
    { provider-id: uint }
    {
        principal: principal,
        name: (string-ascii 100),
        license-number: (string-ascii 50),
        specialty: (string-ascii 50),
        registration-date: uint,
        status: (string-ascii 20),
        required-credits: uint,
        earned-credits: uint,
        last-renewal: uint,
        next-renewal: uint
    }
)

;; Principal to provider ID mapping
(define-map provider-principals
    { principal: principal }
    { provider-id: uint }
)

;; Education course records
(define-map education-courses
    { course-id: uint }
    {
        provider-id: uint,
        course-name: (string-ascii 100),
        accreditation-body: (string-ascii 100),
        credit-hours: uint,
        completion-date: uint,
        expiration-date: uint,
        status: (string-ascii 20),
        verification-hash: (string-ascii 64)
    }
)

;; Provider credit history
(define-map provider-credits
    { provider-id: uint, course-id: uint }
    {
        credits: uint,
        earned-date: uint,
        valid-until: uint,
        category: (string-ascii 30)
    }
)

;; Compliance status tracking
(define-map compliance-status
    { provider-id: uint }
    {
        current-period-start: uint,
        current-period-end: uint,
        credits-required: uint,
        credits-earned: uint,
        compliance-percentage: uint,
        status: (string-ascii 20),
        last-updated: uint
    }
)

;; Alert notifications
(define-map alerts
    { provider-id: uint, alert-type: (string-ascii 20) }
    {
        message: (string-ascii 200),
        severity: (string-ascii 10),
        created: uint,
        acknowledged: bool
    }
)

;; Specialty requirements
(define-map specialty-requirements
    { specialty: (string-ascii 50) }
    {
        annual-credits: uint,
        mandatory-categories: (list 5 (string-ascii 30)),
        grace-period: uint
    }
)

;; Read-only functions

;; Get provider information by ID
(define-read-only (get-provider (provider-id uint))
    (map-get? providers { provider-id: provider-id })
)

;; Get provider ID by principal
(define-read-only (get-provider-id (provider principal))
    (get provider-id (map-get? provider-principals { principal: provider }))
)

;; Get provider's current credit count
(define-read-only (get-provider-credits (provider-id uint))
    (get earned-credits (map-get? providers { provider-id: provider-id }))
)

;; Check compliance status
(define-read-only (check-compliance-status (provider-id uint))
    (let (
        (provider-data (unwrap! (map-get? providers { provider-id: provider-id }) (err u404)))
        (compliance-data (map-get? compliance-status { provider-id: provider-id }))
    )
        (if (is-some compliance-data)
            (ok compliance-data)
            (err u404)
        )
    )
)

;; Get course information
(define-read-only (get-course (course-id uint))
    (map-get? education-courses { course-id: course-id })
)

;; Get provider's course history
(define-read-only (get-provider-course-history (provider-id uint))
    ;; This is a simplified version - in a full implementation,
    ;; you'd iterate through all courses for the provider
    (ok "Course history would be retrieved here")
)

;; Check if provider needs renewal
(define-read-only (needs-renewal (provider-id uint))
    (match (map-get? providers { provider-id: provider-id })
        provider-data
            (let ((next-renewal (get next-renewal provider-data)))
                (< next-renewal block-height)
            )
        false
    )
)

;; Get alerts for provider
(define-read-only (get-provider-alerts (provider-id uint))
    ;; Simplified - would return all alerts for provider
    (map-get? alerts { provider-id: provider-id, alert-type: "renewal" })
)

;; Public functions

;; Register a new healthcare provider
(define-public (register-provider 
    (name (string-ascii 100))
    (license-number (string-ascii 50))
    (specialty (string-ascii 50))
)
    (let (
        (provider-id (var-get next-provider-id))
        (caller tx-sender)
    )
        ;; Check if provider already registered
        (asserts! (is-none (map-get? provider-principals { principal: caller })) ERR_ALREADY_REGISTERED)
        
        ;; Validate specialty
        (asserts! (> (len specialty) u0) ERR_INVALID_SPECIALTY)
        
        ;; Get specialty requirements
        (let (
            (specialty-reqs (default-to 
                { annual-credits: u40, mandatory-categories: (list), grace-period: u2160 }
                (map-get? specialty-requirements { specialty: specialty })
            ))
            (required-credits (get annual-credits specialty-reqs))
            (current-height block-height)
        )
            ;; Register provider
            (map-set providers
                { provider-id: provider-id }
                {
                    principal: caller,
                    name: name,
                    license-number: license-number,
                    specialty: specialty,
                    registration-date: current-height,
                    status: "active",
                    required-credits: required-credits,
                    earned-credits: u0,
                    last-renewal: current-height,
                    next-renewal: (+ current-height (var-get compliance-period))
                }
            )
            
            ;; Map principal to provider ID
            (map-set provider-principals
                { principal: caller }
                { provider-id: provider-id }
            )
            
            ;; Initialize compliance status
            (map-set compliance-status
                { provider-id: provider-id }
                {
                    current-period-start: current-height,
                    current-period-end: (+ current-height (var-get compliance-period)),
                    credits-required: required-credits,
                    credits-earned: u0,
                    compliance-percentage: u0,
                    status: "active",
                    last-updated: current-height
                }
            )
            
            ;; Increment provider ID counter
            (var-set next-provider-id (+ provider-id u1))
            
            (ok provider-id)
        )
    )
)

;; Add continuing education credits
(define-public (add-education-credits
    (course-name (string-ascii 100))
    (accreditation-body (string-ascii 100))
    (credit-hours uint)
    (completion-date uint)
    (category (string-ascii 30))
    (verification-hash (string-ascii 64))
)
    (let (
        (caller tx-sender)
        (provider-id-result (get-provider-id caller))
        (course-id (var-get next-course-id))
    )
        ;; Validate provider exists
        (asserts! (is-some provider-id-result) ERR_PROVIDER_NOT_FOUND)
        
        (let ((provider-id (unwrap-panic provider-id-result)))
            ;; Validate credit hours
            (asserts! (and (> credit-hours u0) (<= credit-hours u50)) ERR_INVALID_CREDITS)
            
            ;; Validate completion date
            (asserts! (<= completion-date block-height) ERR_INVALID_DATE)
            
            ;; Record the course
            (map-set education-courses
                { course-id: course-id }
                {
                    provider-id: provider-id,
                    course-name: course-name,
                    accreditation-body: accreditation-body,
                    credit-hours: credit-hours,
                    completion-date: completion-date,
                    expiration-date: (+ completion-date (* u2 (var-get compliance-period))),
                    status: "approved",
                    verification-hash: verification-hash
                }
            )
            
            ;; Record provider credits
            (map-set provider-credits
                { provider-id: provider-id, course-id: course-id }
                {
                    credits: credit-hours,
                    earned-date: completion-date,
                    valid-until: (+ completion-date (* u2 (var-get compliance-period))),
                    category: category
                }
            )
            
            ;; Update provider's total credits
            (let (
                (current-provider (unwrap! (map-get? providers { provider-id: provider-id }) ERR_PROVIDER_NOT_FOUND))
                (new-total-credits (+ (get earned-credits current-provider) credit-hours))
            )
                (map-set providers
                    { provider-id: provider-id }
                    (merge current-provider { earned-credits: new-total-credits })
                )
                
                ;; Update compliance status
                (update-compliance-status provider-id)
                
                ;; Increment course ID
                (var-set next-course-id (+ course-id u1))
                
                (ok course-id)
            )
        )
    )
)

;; Update compliance status for a provider
(define-private (update-compliance-status (provider-id uint))
    (match (map-get? providers { provider-id: provider-id })
        provider-data
            (let (
                (current-compliance (map-get? compliance-status { provider-id: provider-id }))
                (earned-credits (get earned-credits provider-data))
                (required-credits (get required-credits provider-data))
                (compliance-percentage (if (> required-credits u0)
                                         (/ (* earned-credits u100) required-credits)
                                         u0))
                (status (if (>= compliance-percentage u100) "compliant" "non-compliant"))
            )
                (begin
                    (match current-compliance
                        existing-compliance
                            (map-set compliance-status
                                { provider-id: provider-id }
                                (merge existing-compliance {
                                    credits-earned: earned-credits,
                                    compliance-percentage: compliance-percentage,
                                    status: status,
                                    last-updated: block-height
                                })
                            )
                        ;; If no existing compliance record, create one
                        (map-set compliance-status
                            { provider-id: provider-id }
                            {
                                current-period-start: block-height,
                                current-period-end: (+ block-height (var-get compliance-period)),
                                credits-required: required-credits,
                                credits-earned: earned-credits,
                                compliance-percentage: compliance-percentage,
                                status: status,
                                last-updated: block-height
                            }
                        )
                    )
                    
                    ;; Generate alerts if necessary  
                    (begin
                        (if (< compliance-percentage u75)
                            (generate-alert provider-id "warning" "Low compliance - additional credits needed")
                            (if (< compliance-percentage u100)
                                (generate-alert provider-id "info" "Approaching compliance requirement")
                                true
                            )
                        )
                        true
                    )
                )
            )
        ;; Provider not found - return false
        false
    )
)

;; Generate alert for provider
(define-private (generate-alert 
    (provider-id uint) 
    (severity (string-ascii 10)) 
    (message (string-ascii 200))
)
    (map-set alerts
        { provider-id: provider-id, alert-type: "compliance" }
        {
            message: message,
            severity: severity,
            created: block-height,
            acknowledged: false
        }
    )
)

;; Set specialty requirements (admin only)
(define-public (set-specialty-requirements
    (specialty (string-ascii 50))
    (annual-credits uint)
    (mandatory-categories (list 5 (string-ascii 30)))
    (grace-period uint)
)
    (begin
        ;; Only contract owner can set requirements
        (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_NOT_AUTHORIZED)
        
        (map-set specialty-requirements
            { specialty: specialty }
            {
                annual-credits: annual-credits,
                mandatory-categories: mandatory-categories,
                grace-period: grace-period
            }
        )
        
        (ok true)
    )
)

;; Acknowledge alert
(define-public (acknowledge-alert (alert-type (string-ascii 20)))
    (let (
        (caller tx-sender)
        (provider-id-result (get-provider-id caller))
    )
        (asserts! (is-some provider-id-result) ERR_PROVIDER_NOT_FOUND)
        
        (let ((provider-id (unwrap-panic provider-id-result)))
            (match (map-get? alerts { provider-id: provider-id, alert-type: alert-type })
                existing-alert
                    (begin
                        (map-set alerts
                            { provider-id: provider-id, alert-type: alert-type }
                            (merge existing-alert { acknowledged: true })
                        )
                        (ok true)
                    )
                (err u404)
            )
        )
    )
)

;; Renew provider certification
(define-public (renew-certification)
    (let (
        (caller tx-sender)
        (provider-id-result (get-provider-id caller))
    )
        (asserts! (is-some provider-id-result) ERR_PROVIDER_NOT_FOUND)
        
        (let (
            (provider-id (unwrap-panic provider-id-result))
            (provider-data (unwrap! (map-get? providers { provider-id: provider-id }) ERR_PROVIDER_NOT_FOUND))
            (compliance-data (unwrap! (map-get? compliance-status { provider-id: provider-id }) ERR_PROVIDER_NOT_FOUND))
        )
            ;; Check if provider has enough credits
            (asserts! (>= (get credits-earned compliance-data) (get credits-required compliance-data)) ERR_INSUFFICIENT_CREDITS)
            
            ;; Update renewal dates
            (map-set providers
                { provider-id: provider-id }
                (merge provider-data {
                    last-renewal: block-height,
                    next-renewal: (+ block-height (var-get compliance-period)),
                    earned-credits: u0  ;; Reset credits for new period
                })
            )
            
            ;; Reset compliance status for new period
            (map-set compliance-status
                { provider-id: provider-id }
                {
                    current-period-start: block-height,
                    current-period-end: (+ block-height (var-get compliance-period)),
                    credits-required: (get required-credits provider-data),
                    credits-earned: u0,
                    compliance-percentage: u0,
                    status: "active",
                    last-updated: block-height
                }
            )
            
            (ok true)
        )
    )
)


;; title: continuing-education-compliance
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

