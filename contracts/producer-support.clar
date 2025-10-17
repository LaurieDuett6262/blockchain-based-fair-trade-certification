;; producer-support
;; A comprehensive smart contract for coordinating producer development programs and community investment initiatives
;; with cooperative formation, market access facilitation, and sustainable development funding

;; constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-OWNER-ONLY (err u200))
(define-constant ERR-NOT-FOUND (err u201))
(define-constant ERR-ALREADY-EXISTS (err u202))
(define-constant ERR-INVALID-AMOUNT (err u203))
(define-constant ERR-INSUFFICIENT-FUNDS (err u204))
(define-constant ERR-UNAUTHORIZED (err u205))
(define-constant ERR-INVALID-STATUS (err u206))
(define-constant ERR-FUNDING-EXHAUSTED (err u207))
(define-constant ERR-DEADLINE-PASSED (err u208))
(define-constant MIN-FUNDING-AMOUNT u100000000) ;; 100 STX in microSTX
(define-constant MAX-FUNDING-PER-PROJECT u10000000000) ;; 10,000 STX in microSTX
(define-constant COOPERATIVE-FORMATION-REWARD u5000000000) ;; 5,000 STX

;; data vars
(define-data-var total-development-programs uint u0)
(define-data-var total-cooperatives uint u0)
(define-data-var total-funding-distributed uint u0)
(define-data-var total-market-connections uint u0)
(define-data-var community-development-fund uint u50000000000) ;; 50,000 STX initial fund

;; data maps
(define-map development-programs uint {
  program-id: uint,
  program-name: (string-utf8 100),
  description: (string-utf8 500),
  target-producers: uint,
  funding-required: uint,
  funding-allocated: uint,
  start-date: uint,
  end-date: uint,
  status: (string-ascii 20), ;; "planning", "active", "completed", "suspended"
  impact-metrics: uint, ;; producers benefited
  created-by: principal
})

(define-map cooperatives principal {
  cooperative-id: uint,
  name: (string-utf8 100),
  location: (string-utf8 100),
  formation-date: uint,
  member-count: uint,
  total-production: uint,
  collective-bargaining-power: uint, ;; 0-100 scale
  shared-resources: uint,
  democratic-governance: bool,
  certified-members: uint
})

(define-map producer-memberships principal {
  cooperative-id: principal,
  join-date: uint,
  membership-fee-paid: uint,
  voting-rights: bool,
  leadership-role: (string-ascii 50),
  contribution-score: uint, ;; 0-100
  benefits-received: uint
})

(define-map market-access-connections uint {
  connection-id: uint,
  producer: principal,
  buyer: principal,
  product-category: (string-utf8 50),
  connection-date: uint,
  contract-value: uint,
  fair-trade-premium: uint,
  delivery-terms: (string-utf8 200),
  status: (string-ascii 20), ;; "negotiating", "active", "completed", "cancelled"
  impact-score: uint
})

(define-map funding-requests uint {
  request-id: uint,
  requester: principal,
  project-title: (string-utf8 100),
  project-description: (string-utf8 500),
  funding-amount: uint,
  requested-date: uint,
  approval-deadline: uint,
  status: (string-ascii 20), ;; "pending", "approved", "rejected", "funded"
  community-impact: uint, ;; expected beneficiaries
  sustainability-score: uint, ;; 0-100
  reviewer: (optional principal)
})

(define-map capacity-building uint {
  program-id: uint,
  program-type: (string-ascii 50), ;; "training", "education", "technical", "business"
  target-skills: (string-utf8 200),
  participants: uint,
  duration-weeks: uint,
  completion-rate: uint, ;; percentage
  impact-assessment: uint, ;; 0-100
  cost-per-participant: uint,
  facilitator: principal
})

(define-map community-investments principal {
  community-id: principal,
  total-investment: uint,
  infrastructure-projects: uint,
  education-initiatives: uint,
  healthcare-programs: uint,
  environmental-projects: uint,
  job-creation: uint,
  impact-score: uint, ;; 0-100
  last-assessment: uint
})

;; public functions

;; Create a new development program
(define-public (create-development-program (program-name (string-utf8 100))
                                          (description (string-utf8 500))
                                          (target-producers uint)
                                          (funding-required uint)
                                          (duration-blocks uint))
  (let (
    (program-id (+ (var-get total-development-programs) u1))
  )
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-OWNER-ONLY)
    (asserts! (>= funding-required MIN-FUNDING-AMOUNT) ERR-INVALID-AMOUNT)
    (asserts! (<= funding-required MAX-FUNDING-PER-PROJECT) ERR-INVALID-AMOUNT)
    (asserts! (> target-producers u0) ERR-INVALID-AMOUNT)
    
    (map-set development-programs program-id {
      program-id: program-id,
      program-name: program-name,
      description: description,
      target-producers: target-producers,
      funding-required: funding-required,
      funding-allocated: u0,
      start-date: stacks-block-height,
      end-date: (+ stacks-block-height duration-blocks),
      status: "planning",
      impact-metrics: u0,
      created-by: tx-sender
    })
    
    (var-set total-development-programs program-id)
    (ok program-id)
  )
)

;; Form a new cooperative
(define-public (form-cooperative (cooperative-address principal)
                                (name (string-utf8 100))
                                (location (string-utf8 100))
                                (founding-members uint))
  (let (
    (cooperative-id (+ (var-get total-cooperatives) u1))
  )
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-OWNER-ONLY)
    (asserts! (> founding-members u2) ERR-INVALID-AMOUNT) ;; Minimum 3 founding members
    (asserts! (is-none (map-get? cooperatives cooperative-address)) ERR-ALREADY-EXISTS)
    
    (map-set cooperatives cooperative-address {
      cooperative-id: cooperative-id,
      name: name,
      location: location,
      formation-date: stacks-block-height,
      member-count: founding-members,
      total-production: u0,
      collective-bargaining-power: u25, ;; Starting power
      shared-resources: u0,
      democratic-governance: true,
      certified-members: u0
    })
    
    ;; Initialize community investment tracking
    (map-set community-investments cooperative-address {
      community-id: cooperative-address,
      total-investment: u0,
      infrastructure-projects: u0,
      education-initiatives: u0,
      healthcare-programs: u0,
      environmental-projects: u0,
      job-creation: u0,
      impact-score: u0,
      last-assessment: stacks-block-height
    })
    
    (var-set total-cooperatives cooperative-id)
    (ok cooperative-id)
  )
)

;; Join an existing cooperative
(define-public (join-cooperative (producer-address principal)
                                (cooperative-address principal)
                                (membership-fee uint))
  (let (
    (cooperative (unwrap! (map-get? cooperatives cooperative-address) ERR-NOT-FOUND))
  )
    (asserts! (is-none (map-get? producer-memberships producer-address)) ERR-ALREADY-EXISTS)
    (asserts! (> membership-fee u0) ERR-INVALID-AMOUNT)
    
    ;; Create membership record
    (map-set producer-memberships producer-address {
      cooperative-id: cooperative-address,
      join-date: stacks-block-height,
      membership-fee-paid: membership-fee,
      voting-rights: true,
      leadership-role: "member",
      contribution-score: u50,
      benefits-received: u0
    })
    
    ;; Update cooperative member count
    (map-set cooperatives cooperative-address
      (merge cooperative { 
        member-count: (+ (get member-count cooperative) u1),
        collective-bargaining-power: (+ (get collective-bargaining-power cooperative) u5)
      })
    )
    
    (ok true)
  )
)

;; Facilitate market access connection
(define-public (create-market-connection (producer-address principal)
                                        (buyer-address principal)
                                        (product-category (string-utf8 50))
                                        (contract-value uint)
                                        (fair-trade-premium uint)
                                        (delivery-terms (string-utf8 200)))
  (let (
    (connection-id (+ (var-get total-market-connections) u1))
  )
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-OWNER-ONLY)
    (asserts! (> contract-value u0) ERR-INVALID-AMOUNT)
    (asserts! (>= fair-trade-premium u0) ERR-INVALID-AMOUNT)
    
    (map-set market-access-connections connection-id {
      connection-id: connection-id,
      producer: producer-address,
      buyer: buyer-address,
      product-category: product-category,
      connection-date: stacks-block-height,
      contract-value: contract-value,
      fair-trade-premium: fair-trade-premium,
      delivery-terms: delivery-terms,
      status: "negotiating",
      impact-score: u0
    })
    
    (var-set total-market-connections connection-id)
    (ok connection-id)
  )
)

;; Submit funding request
(define-public (submit-funding-request (project-title (string-utf8 100))
                                      (project-description (string-utf8 500))
                                      (funding-amount uint)
                                      (community-impact uint)
                                      (sustainability-score uint))
  (let (
    (request-id (+ (var-get total-development-programs) (var-get total-market-connections) u1))
  )
    (asserts! (>= funding-amount MIN-FUNDING-AMOUNT) ERR-INVALID-AMOUNT)
    (asserts! (<= funding-amount MAX-FUNDING-PER-PROJECT) ERR-INVALID-AMOUNT)
    (asserts! (> community-impact u0) ERR-INVALID-AMOUNT)
    (asserts! (<= sustainability-score u100) ERR-INVALID-AMOUNT)
    
    (map-set funding-requests request-id {
      request-id: request-id,
      requester: tx-sender,
      project-title: project-title,
      project-description: project-description,
      funding-amount: funding-amount,
      requested-date: stacks-block-height,
      approval-deadline: (+ stacks-block-height u1440), ;; ~10 days
      status: "pending",
      community-impact: community-impact,
      sustainability-score: sustainability-score,
      reviewer: none
    })
    
    (ok request-id)
  )
)

;; Approve and fund a development project
(define-public (approve-funding (request-id uint))
  (let (
    (request (unwrap! (map-get? funding-requests request-id) ERR-NOT-FOUND))
    (funding-amount (get funding-amount request))
    (current-fund (var-get community-development-fund))
  )
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-OWNER-ONLY)
    (asserts! (is-eq (get status request) "pending") ERR-INVALID-STATUS)
    (asserts! (< stacks-block-height (get approval-deadline request)) ERR-DEADLINE-PASSED)
    (asserts! (>= current-fund funding-amount) ERR-FUNDING-EXHAUSTED)
    
    ;; Update request status
    (map-set funding-requests request-id
      (merge request { 
        status: "approved",
        reviewer: (some tx-sender)
      })
    )
    
    ;; Deduct from community fund
    (var-set community-development-fund (- current-fund funding-amount))
    (var-set total-funding-distributed (+ (var-get total-funding-distributed) funding-amount))
    
    (ok funding-amount)
  )
)

;; Create capacity building program
(define-public (create-capacity-building (program-type (string-ascii 50))
                                        (target-skills (string-utf8 200))
                                        (duration-weeks uint)
                                        (cost-per-participant uint)
                                        (facilitator-address principal))
  (let (
    (program-id (+ (var-get total-development-programs) u100))
  )
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-OWNER-ONLY)
    (asserts! (> duration-weeks u0) ERR-INVALID-AMOUNT)
    (asserts! (> cost-per-participant u0) ERR-INVALID-AMOUNT)
    
    (map-set capacity-building program-id {
      program-id: program-id,
      program-type: program-type,
      target-skills: target-skills,
      participants: u0,
      duration-weeks: duration-weeks,
      completion-rate: u0,
      impact-assessment: u0,
      cost-per-participant: cost-per-participant,
      facilitator: facilitator-address
    })
    
    (ok program-id)
  )
)

;; Update community investment tracking
(define-public (update-community-investment (community-address principal)
                                           (infrastructure-investment uint)
                                           (education-investment uint)
                                           (healthcare-investment uint)
                                           (environmental-investment uint)
                                           (jobs-created uint))
  (let (
    (current-investment (default-to {
      community-id: community-address,
      total-investment: u0,
      infrastructure-projects: u0,
      education-initiatives: u0,
      healthcare-programs: u0,
      environmental-projects: u0,
      job-creation: u0,
      impact-score: u0,
      last-assessment: u0
    } (map-get? community-investments community-address)))
    (total-new-investment (+ infrastructure-investment education-investment healthcare-investment environmental-investment))
  )
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-OWNER-ONLY)
    
    (map-set community-investments community-address {
      community-id: community-address,
      total-investment: (+ (get total-investment current-investment) total-new-investment),
      infrastructure-projects: (+ (get infrastructure-projects current-investment) infrastructure-investment),
      education-initiatives: (+ (get education-initiatives current-investment) education-investment),
      healthcare-programs: (+ (get healthcare-programs current-investment) healthcare-investment),
      environmental-projects: (+ (get environmental-projects current-investment) environmental-investment),
      job-creation: (+ (get job-creation current-investment) jobs-created),
      impact-score: (calculate-community-impact-score total-new-investment jobs-created),
      last-assessment: stacks-block-height
    })
    
    (ok true)
  )
)

;; read only functions

;; Get development program details
(define-read-only (get-development-program (program-id uint))
  (map-get? development-programs program-id)
)

;; Get cooperative information
(define-read-only (get-cooperative (cooperative-address principal))
  (map-get? cooperatives cooperative-address)
)

;; Get producer membership details
(define-read-only (get-producer-membership (producer-address principal))
  (map-get? producer-memberships producer-address)
)

;; Get market connection details
(define-read-only (get-market-connection (connection-id uint))
  (map-get? market-access-connections connection-id)
)

;; Get funding request details
(define-read-only (get-funding-request (request-id uint))
  (map-get? funding-requests request-id)
)

;; Get capacity building program
(define-read-only (get-capacity-building-program (program-id uint))
  (map-get? capacity-building program-id)
)

;; Get community investment details
(define-read-only (get-community-investment (community-address principal))
  (map-get? community-investments community-address)
)

;; Get platform statistics
(define-read-only (get-support-platform-stats)
  {
    total-development-programs: (var-get total-development-programs),
    total-cooperatives: (var-get total-cooperatives),
    total-funding-distributed: (var-get total-funding-distributed),
    total-market-connections: (var-get total-market-connections),
    community-development-fund: (var-get community-development-fund)
  }
)

;; Check if producer is cooperative member
(define-read-only (is-cooperative-member (producer-address principal))
  (is-some (map-get? producer-memberships producer-address))
)

;; private functions

;; Calculate community impact score based on investment and job creation
(define-private (calculate-community-impact-score (investment uint) (jobs uint))
  (let (
    (investment-score (/ investment u1000000)) ;; 1 point per STX invested
    (job-score (* jobs u10)) ;; 10 points per job created
    (total-score (+ investment-score job-score))
  )
    (if (> total-score u100) u100 total-score) ;; Cap at 100
  )
)

