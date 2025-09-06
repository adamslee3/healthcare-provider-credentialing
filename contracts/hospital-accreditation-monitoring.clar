;; Hospital Accreditation Monitoring Contract
;;
;; This contract manages hospital accreditation status, compliance metrics,
;; renewal scheduling, audit trails, and quality assurance reporting.
;;
;; Features:
;; - Hospital registration and profile management
;; - Accreditation status tracking
;; - Compliance metric monitoring
;; - Renewal scheduling and alerts
;; - Quality assurance reporting
;; - Comprehensive audit trail

;; Constants
(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_NOT_AUTHORIZED (err u200))
(define-constant ERR_HOSPITAL_NOT_FOUND (err u201))
(define-constant ERR_INVALID_METRICS (err u202))
(define-constant ERR_ALREADY_REGISTERED (err u203))
(define-constant ERR_INVALID_TYPE (err u204))
(define-constant ERR_INVALID_DATE (err u205))
(define-constant ERR_ACCREDITATION_EXPIRED (err u206))
(define-constant ERR_INVALID_STATUS (err u207))
(define-constant ERR_INSUFFICIENT_COMPLIANCE (err u208))
(define-constant ERR_INVALID_ACCREDITING_BODY (err u209))

;; Data Variables
(define-data-var next-hospital-id uint u0)
(define-data-var next-accreditation-id uint u0)
(define-data-var next-metric-id uint u0)
(define-data-var accreditation-period uint u157680) ;; Approximately 3 years in blocks
(define-data-var min-compliance-score uint u75) ;; Minimum compliance percentage

;; Data Maps

;; Hospital registration data
(define-map hospitals
    { hospital-id: uint }
    {
        principal: principal,
        name: (string-ascii 150),
        hospital-type: (string-ascii 50),
        location: (string-ascii 100),
        capacity: uint,
        license-number: (string-ascii 50),
        registration-date: uint,
        status: (string-ascii 20),
        contact-info: (string-ascii 200),
        last-updated: uint
    }
)

;; Principal to hospital ID mapping
(define-map hospital-principals
    { principal: principal }
    { hospital-id: uint }
)

;; Accreditation records
(define-map accreditations
    { accreditation-id: uint }
    {
        hospital-id: uint,
        accrediting-body: (string-ascii 100),
        accreditation-type: (string-ascii 50),
        status: (string-ascii 20),
        issue-date: uint,
        expiration-date: uint,
        renewal-due: uint,
        score: uint,
        conditions: (string-ascii 300),
        auditor: (string-ascii 100)
    }
)

;; Hospital accreditation mapping
(define-map hospital-accreditations
    { hospital-id: uint, accreditation-type: (string-ascii 50) }
    { accreditation-id: uint }
)

;; Compliance metrics
(define-map compliance-metrics
    { metric-id: uint }
    {
        hospital-id: uint,
        metric-type: (string-ascii 50),
        metric-name: (string-ascii 100),
        value: uint,
        target-value: uint,
        measurement-date: uint,
        measurement-period: (string-ascii 20),
        compliance-percentage: uint,
        status: (string-ascii 20),
        notes: (string-ascii 200)
    }
)

;; Hospital compliance summary
(define-map hospital-compliance
    { hospital-id: uint }
    {
        overall-score: uint,
        last-assessment: uint,
        next-assessment: uint,
        compliance-status: (string-ascii 20),
        metrics-count: uint,
        passing-metrics: uint,
        failing-metrics: uint,
        improvement-areas: (string-ascii 300)
    }
)

;; Audit trail
(define-map audit-trail
    { hospital-id: uint, audit-date: uint }
    {
        auditor: principal,
        audit-type: (string-ascii 30),
        findings: (string-ascii 500),
        recommendations: (string-ascii 500),
        follow-up-required: bool,
        follow-up-date: uint,
        status: (string-ascii 20)
    }
)

;; Renewal notifications
(define-map renewal-notifications
    { hospital-id: uint, notification-type: (string-ascii 20) }
    {
        message: (string-ascii 300),
        priority: (string-ascii 10),
        created-date: uint,
        due-date: uint,
        acknowledged: bool,
        action-required: (string-ascii 200)
    }
)

;; Accrediting body requirements
(define-map accrediting-body-requirements
    { accrediting-body: (string-ascii 100) }
    {
        min-score: uint,
        required-metrics: (list 10 (string-ascii 50)),
        renewal-period: uint,
        grace-period: uint,
        assessment-frequency: uint
    }
)

;; Read-only functions

;; Get hospital information by ID
(define-read-only (get-hospital (hospital-id uint))
    (map-get? hospitals { hospital-id: hospital-id })
)

;; Get hospital ID by principal
(define-read-only (get-hospital-id (hospital-principal principal))
    (get hospital-id (map-get? hospital-principals { principal: hospital-principal }))
)

;; Get hospital accreditation status
(define-read-only (get-accreditation-status (hospital-id uint) (accreditation-type (string-ascii 50)))
    (match (map-get? hospital-accreditations { hospital-id: hospital-id, accreditation-type: accreditation-type })
        accred-mapping
            (map-get? accreditations { accreditation-id: (get accreditation-id accred-mapping) })
        none
    )
)

;; Get hospital compliance summary
(define-read-only (get-compliance-summary (hospital-id uint))
    (map-get? hospital-compliance { hospital-id: hospital-id })
)

;; Check if accreditation is expired
(define-read-only (is-accreditation-expired (accreditation-id uint))
    (match (map-get? accreditations { accreditation-id: accreditation-id })
        accreditation-data
            (let ((expiration-date (get expiration-date accreditation-data)))
                (>= block-height expiration-date)
            )
        false
    )
)

;; Get compliance metrics for hospital
(define-read-only (get-hospital-metrics (hospital-id uint))
    ;; Simplified - in full implementation, would return all metrics for hospital
    (ok "Hospital metrics would be retrieved here")
)

;; Get renewal notifications
(define-read-only (get-renewal-notifications (hospital-id uint))
    ;; Simplified - would return all notifications for hospital
    (map-get? renewal-notifications { hospital-id: hospital-id, notification-type: "renewal" })
)

;; Get audit history
(define-read-only (get-audit-history (hospital-id uint))
    ;; Simplified - would return audit trail for hospital
    (ok "Audit history would be retrieved here")
)

;; Calculate overall compliance score
(define-read-only (calculate-compliance-score (hospital-id uint))
    (match (map-get? hospital-compliance { hospital-id: hospital-id })
        compliance-data
            (let (
                (total-metrics (get metrics-count compliance-data))
                (passing-metrics (get passing-metrics compliance-data))
            )
                (if (> total-metrics u0)
                    (ok (/ (* passing-metrics u100) total-metrics))
                    (ok u0)
                )
            )
        (err u404)
    )
)

;; Public functions

;; Register a new hospital
(define-public (register-hospital
    (name (string-ascii 150))
    (hospital-type (string-ascii 50))
    (location (string-ascii 100))
    (capacity uint)
    (license-number (string-ascii 50))
    (contact-info (string-ascii 200))
)
    (let (
        (hospital-id (var-get next-hospital-id))
        (caller tx-sender)
    )
        ;; Check if hospital already registered
        (asserts! (is-none (map-get? hospital-principals { principal: caller })) ERR_ALREADY_REGISTERED)
        
        ;; Validate hospital type
        (asserts! (> (len hospital-type) u0) ERR_INVALID_TYPE)
        
        ;; Validate capacity
        (asserts! (> capacity u0) ERR_INVALID_METRICS)
        
        (let ((current-height block-height))
            ;; Register hospital
            (map-set hospitals
                { hospital-id: hospital-id }
                {
                    principal: caller,
                    name: name,
                    hospital-type: hospital-type,
                    location: location,
                    capacity: capacity,
                    license-number: license-number,
                    registration-date: current-height,
                    status: "active",
                    contact-info: contact-info,
                    last-updated: current-height
                }
            )
            
            ;; Map principal to hospital ID
            (map-set hospital-principals
                { principal: caller }
                { hospital-id: hospital-id }
            )
            
            ;; Initialize compliance summary
            (map-set hospital-compliance
                { hospital-id: hospital-id }
                {
                    overall-score: u0,
                    last-assessment: current-height,
                    next-assessment: (+ current-height u5040), ;; About 1 month
                    compliance-status: "pending",
                    metrics-count: u0,
                    passing-metrics: u0,
                    failing-metrics: u0,
                    improvement-areas: "Initial assessment required"
                }
            )
            
            ;; Increment hospital ID counter
            (var-set next-hospital-id (+ hospital-id u1))
            
            (ok hospital-id)
        )
    )
)

;; Update accreditation status
(define-public (update-accreditation-status
    (accrediting-body (string-ascii 100))
    (accreditation-type (string-ascii 50))
    (status (string-ascii 20))
    (score uint)
    (conditions (string-ascii 300))
    (auditor (string-ascii 100))
)
    (let (
        (caller tx-sender)
        (hospital-id-result (get-hospital-id caller))
        (accreditation-id (var-get next-accreditation-id))
    )
        ;; Validate hospital exists
        (asserts! (is-some hospital-id-result) ERR_HOSPITAL_NOT_FOUND)
        
        (let (
            (hospital-id (unwrap-panic hospital-id-result))
            (current-height block-height)
            (expiration-date (+ current-height (var-get accreditation-period)))
            (renewal-due (+ current-height (* (var-get accreditation-period) u9 u10))) ;; 90% of period
        )
            ;; Validate score
            (asserts! (<= score u100) ERR_INVALID_METRICS)
            
            ;; Validate status
            (asserts! (or (is-eq status "active") 
                         (is-eq status "conditional") 
                         (is-eq status "suspended") 
                         (is-eq status "expired")) ERR_INVALID_STATUS)
            
            ;; Record the accreditation
            (map-set accreditations
                { accreditation-id: accreditation-id }
                {
                    hospital-id: hospital-id,
                    accrediting-body: accrediting-body,
                    accreditation-type: accreditation-type,
                    status: status,
                    issue-date: current-height,
                    expiration-date: expiration-date,
                    renewal-due: renewal-due,
                    score: score,
                    conditions: conditions,
                    auditor: auditor
                }
            )
            
            ;; Map hospital to accreditation
            (map-set hospital-accreditations
                { hospital-id: hospital-id, accreditation-type: accreditation-type }
                { accreditation-id: accreditation-id }
            )
            
            ;; Update compliance status
            (update-hospital-compliance hospital-id)
            
            ;; Generate renewal notification if needed
            (if (is-eq status "active")
                (generate-renewal-notification hospital-id renewal-due)
                true
            )
            
            ;; Increment accreditation ID
            (var-set next-accreditation-id (+ accreditation-id u1))
            
            (ok accreditation-id)
        )
    )
)

;; Record compliance metric
(define-public (record-compliance-metric
    (metric-type (string-ascii 50))
    (metric-name (string-ascii 100))
    (value uint)
    (target-value uint)
    (measurement-period (string-ascii 20))
    (notes (string-ascii 200))
)
    (let (
        (caller tx-sender)
        (hospital-id-result (get-hospital-id caller))
        (metric-id (var-get next-metric-id))
    )
        ;; Validate hospital exists
        (asserts! (is-some hospital-id-result) ERR_HOSPITAL_NOT_FOUND)
        
        (let (
            (hospital-id (unwrap-panic hospital-id-result))
            (compliance-percentage (if (> target-value u0)
                                     (let ((calculated (/ (* value u100) target-value)))
                                         (if (> calculated u100) u100 calculated)
                                     )
                                     u0))
            (status (if (>= compliance-percentage (var-get min-compliance-score)) "passing" "failing"))
        )
            ;; Record the metric
            (map-set compliance-metrics
                { metric-id: metric-id }
                {
                    hospital-id: hospital-id,
                    metric-type: metric-type,
                    metric-name: metric-name,
                    value: value,
                    target-value: target-value,
                    measurement-date: block-height,
                    measurement-period: measurement-period,
                    compliance-percentage: compliance-percentage,
                    status: status,
                    notes: notes
                }
            )
            
            ;; Update hospital compliance summary
            (update-hospital-compliance hospital-id)
            
            ;; Increment metric ID
            (var-set next-metric-id (+ metric-id u1))
            
            (ok metric-id)
        )
    )
)

;; Update hospital compliance summary
(define-private (update-hospital-compliance (hospital-id uint))
    (match (map-get? hospital-compliance { hospital-id: hospital-id })
        existing-compliance
            (let (
                ;; In a full implementation, we would calculate these from all metrics
                (metrics-count (+ (get metrics-count existing-compliance) u1))
                (passing-metrics (get passing-metrics existing-compliance))
                (failing-metrics (get failing-metrics existing-compliance))
                (overall-score (if (> metrics-count u0)
                                 (/ (* passing-metrics u100) metrics-count)
                                 u0))
                (compliance-status (if (>= overall-score (var-get min-compliance-score))
                                    "compliant"
                                    "non-compliant"))
            )
                (map-set hospital-compliance
                    { hospital-id: hospital-id }
                    (merge existing-compliance {
                        overall-score: overall-score,
                        last-assessment: block-height,
                        compliance-status: compliance-status,
                        metrics-count: metrics-count
                    })
                )
                true
            )
        ;; If no existing compliance record, this shouldn't happen
        false
    )
)

;; Generate renewal notification
(define-private (generate-renewal-notification (hospital-id uint) (due-date uint))
    (map-set renewal-notifications
        { hospital-id: hospital-id, notification-type: "renewal" }
        {
            message: "Accreditation renewal required",
            priority: "high",
            created-date: block-height,
            due-date: due-date,
            acknowledged: false,
            action-required: "Submit renewal application and documentation"
        }
    )
)

;; Schedule renewal
(define-public (schedule-renewal 
    (accreditation-type (string-ascii 50))
    (renewal-date uint)
)
    (let (
        (caller tx-sender)
        (hospital-id-result (get-hospital-id caller))
    )
        ;; Validate hospital exists
        (asserts! (is-some hospital-id-result) ERR_HOSPITAL_NOT_FOUND)
        
        ;; Validate renewal date is in future
        (asserts! (> renewal-date block-height) ERR_INVALID_DATE)
        
        (let ((hospital-id (unwrap-panic hospital-id-result)))
            ;; Generate renewal notification
            (map-set renewal-notifications
                { hospital-id: hospital-id, notification-type: "scheduled" }
                {
                    message: "Renewal scheduled",
                    priority: "medium",
                    created-date: block-height,
                    due-date: renewal-date,
                    acknowledged: false,
                    action-required: "Prepare renewal documentation"
                }
            )
            
            (ok true)
        )
    )
)

;; Generate compliance report
(define-public (generate-compliance-report)
    (let (
        (caller tx-sender)
        (hospital-id-result (get-hospital-id caller))
    )
        ;; Validate hospital exists
        (asserts! (is-some hospital-id-result) ERR_HOSPITAL_NOT_FOUND)
        
        (let ((hospital-id (unwrap-panic hospital-id-result)))
            ;; Record audit trail entry
            (map-set audit-trail
                { hospital-id: hospital-id, audit-date: block-height }
                {
                    auditor: caller,
                    audit-type: "compliance-report",
                    findings: "Compliance report generated",
                    recommendations: "Continue monitoring metrics",
                    follow-up-required: false,
                    follow-up-date: u0,
                    status: "completed"
                }
            )
            
            (ok "Compliance report generated successfully")
        )
    )
)

;; Set accrediting body requirements (admin only)
(define-public (set-accrediting-body-requirements
    (accrediting-body (string-ascii 100))
    (min-score uint)
    (required-metrics (list 10 (string-ascii 50)))
    (renewal-period uint)
    (grace-period uint)
    (assessment-frequency uint)
)
    (begin
        ;; Only contract owner can set requirements
        (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_NOT_AUTHORIZED)
        
        ;; Validate min-score
        (asserts! (<= min-score u100) ERR_INVALID_METRICS)
        
        (map-set accrediting-body-requirements
            { accrediting-body: accrediting-body }
            {
                min-score: min-score,
                required-metrics: required-metrics,
                renewal-period: renewal-period,
                grace-period: grace-period,
                assessment-frequency: assessment-frequency
            }
        )
        
        (ok true)
    )
)

;; Acknowledge notification
(define-public (acknowledge-notification (notification-type (string-ascii 20)))
    (let (
        (caller tx-sender)
        (hospital-id-result (get-hospital-id caller))
    )
        (asserts! (is-some hospital-id-result) ERR_HOSPITAL_NOT_FOUND)
        
        (let ((hospital-id (unwrap-panic hospital-id-result)))
            (match (map-get? renewal-notifications { hospital-id: hospital-id, notification-type: notification-type })
                existing-notification
                    (begin
                        (map-set renewal-notifications
                            { hospital-id: hospital-id, notification-type: notification-type }
                            (merge existing-notification { acknowledged: true })
                        )
                        (ok true)
                    )
                (err u404)
            )
        )
    )
)

;; Update hospital information
(define-public (update-hospital-info
    (name (string-ascii 150))
    (location (string-ascii 100))
    (capacity uint)
    (contact-info (string-ascii 200))
)
    (let (
        (caller tx-sender)
        (hospital-id-result (get-hospital-id caller))
    )
        (asserts! (is-some hospital-id-result) ERR_HOSPITAL_NOT_FOUND)
        
        (let ((hospital-id (unwrap-panic hospital-id-result)))
            (match (map-get? hospitals { hospital-id: hospital-id })
                existing-hospital
                    (begin
                        (map-set hospitals
                            { hospital-id: hospital-id }
                            (merge existing-hospital {
                                name: name,
                                location: location,
                                capacity: capacity,
                                contact-info: contact-info,
                                last-updated: block-height
                            })
                        )
                        (ok true)
                    )
                ERR_HOSPITAL_NOT_FOUND
            )
        )
    )
)


;; title: hospital-accreditation-monitoring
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

